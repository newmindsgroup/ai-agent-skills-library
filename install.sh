#!/usr/bin/env bash
#
# AI Agent Skills Library - universal installer
# Version-Timestamp: 2026-12-30 15:19:32 AST
#
# Compatibility mode. Use the local checkout by default.
# bash install.sh --tool codex --scope project --bundle agent-foundation --dry-run

set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/newmindsgroup/ai-agent-skills-library}"
TARBALL_URL="${TARBALL_URL:-}"

SCOPE=""
FORCED_TOOL=""
BUNDLE_FILTER=""
CATEGORY_FILTER=""
SEARCH_QUERY=""
LIST_MODE=0
LIST_BUNDLES=0
LIST_CATEGORIES=0
LIST_QUARANTINE=0
QUARANTINE_SEARCH=""
DRY_RUN=0
FORCE=0
UPDATE=0
INSTALL_ALL=0
REQUESTED_SKILLS=()
TOOLS_DETECTED=()

usage() {
  cat <<'USAGE'
AI Agent Skills Library - universal installer

Usage:
  install.sh [skill-name ...]
  install.sh --bundle agent-foundation
  install.sh --category "Brand and design"
  install.sh --list
  install.sh --search "business model"
  install.sh --bundles
  install.sh --categories
  install.sh --dry-run --bundle agent-foundation
  install.sh --force --tool codex --scope project newsletter-drafter

Common options:
  --tool <name>              claude-code, cursor, codex, windsurf, opencode, antigravity
  --scope <project|global>   force project or global install target
  --bundle <name>            install a curated starter pack
  --category <name>          install all skills in a generated category
  --list                     list all skills and exit
  --search <query>           search names, categories, sources, bundles, and descriptions
  --quarantine               list skills removed from the pinned export
  --quarantine-search <q>    search blocked/gated skills and reasons
  --bundles                  list starter packs and exit
  --categories               list categories and exit
  --dry-run                  show what would install without copying files
  --force                    preserve existing copies (compatibility flag)
  --update                   install missing copies only
  --all                      explicitly install the full pinned export
USAGE
}

# ---------- argument parsing ----------
while [[ $# -gt 0 ]]; do
  case "$1" in
    --scope)
      [[ $# -ge 2 ]] || { echo "--scope requires project or global" >&2; exit 64; }
      SCOPE="$2"; shift 2 ;;
    --tool)
      [[ $# -ge 2 ]] || { echo "--tool requires a tool name" >&2; exit 64; }
      FORCED_TOOL="$2"; shift 2 ;;
    --bundle)
      [[ $# -ge 2 ]] || { echo "--bundle requires a bundle name" >&2; exit 64; }
      BUNDLE_FILTER="$2"; shift 2 ;;
    --category)
      [[ $# -ge 2 ]] || { echo "--category requires a category name" >&2; exit 64; }
      CATEGORY_FILTER="$2"; shift 2 ;;
    --search)
      [[ $# -ge 2 ]] || { echo "--search requires a query" >&2; exit 64; }
      SEARCH_QUERY="$2"; shift 2 ;;
    --quarantine) LIST_QUARANTINE=1; shift ;;
    --quarantine-search)
      [[ $# -ge 2 ]] || { echo "--quarantine-search requires a query" >&2; exit 64; }
      QUARANTINE_SEARCH="$2"; shift 2 ;;
    --list) LIST_MODE=1; shift ;;
    --bundles) LIST_BUNDLES=1; shift ;;
    --categories) LIST_CATEGORIES=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --force) FORCE=1; shift ;;
    --update) UPDATE=1; FORCE=1; shift ;;
    --all) INSTALL_ALL=1; shift ;;
    --help|-h)
      usage
      exit 0
      ;;
    --)
      shift
      while [[ $# -gt 0 ]]; do REQUESTED_SKILLS+=("$1"); shift; done
      ;;
    -*)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 64
      ;;
    *)
      REQUESTED_SKILLS+=("$1"); shift ;;
  esac
done

# ---------- pretty printing ----------
c_reset=$'\033[0m'; c_bold=$'\033[1m'
c_green=$'\033[32m'; c_yellow=$'\033[33m'; c_cyan=$'\033[36m'; c_red=$'\033[31m'

info()  { printf '%s[info]%s %s\n' "$c_cyan" "$c_reset" "$1"; }
ok()    { printf '%s[ ok ]%s %s\n' "$c_green" "$c_reset" "$1"; }
warn()  { printf '%s[warn]%s %s\n' "$c_yellow" "$c_reset" "$1"; }
err()   { printf '%s[err ]%s %s\n' "$c_red" "$c_reset" "$1" >&2; }
head1() { printf '\n%s%s%s\n' "$c_bold" "$1" "$c_reset"; }

dedupe() {
  awk 'NF && !seen[$0]++'
}

has_skill() {
  [[ -f "$SRC_DIR/$1/SKILL.md" ]]
}

find_archive_root() {
  local found
  found="$(find "$TMPDIR" -maxdepth 3 -type d -path '*/dist/skills' | head -1)"
  if [[ -n "$found" ]]; then
    dirname "$(dirname "$found")"
    return
  fi

  found="$(find "$TMPDIR" -maxdepth 2 -type d -name 'skills' | head -1)"
  if [[ -n "$found" ]]; then
    dirname "$found"
    return
  fi

  return 1
}

list_skills() {
  if [[ -f "$INDEX_TSV" ]]; then
    awk -F '\t' 'NR > 1 { printf "%-36s %-38s %s\n", $1, $2, $9 }' "$INDEX_TSV"
  else
    find "$SRC_DIR" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; | sort
  fi
}

list_categories() {
  if [[ -f "$INDEX_TSV" ]]; then
    awk -F '\t' 'NR > 1 { count[$2]++ } END { for (category in count) printf "%5d  %s\n", count[category], category }' "$INDEX_TSV" | sort -rn
  else
    warn "Category index not available in this archive."
  fi
}

list_bundles() {
  if [[ -d "$BUNDLES_DIR" ]]; then
    for bundle_file in "$BUNDLES_DIR"/*.txt; do
      [[ -f "$bundle_file" ]] || continue
      bundle_name="$(basename "$bundle_file" .txt)"
      printf "%-28s %s skills\n" "$bundle_name" "$(grep -cve '^[[:space:]]*$' "$bundle_file")"
    done | sort
  else
    warn "Bundle index not available in this archive."
  fi
}

search_skills() {
  local query
  query="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
  if [[ -f "$INDEX_TSV" ]]; then
    awk -F '\t' -v q="$query" '
      NR > 1 {
        haystack = tolower($1 " " $2 " " $3 " " $4 " " $5 " " $8 " " $9 " " $10)
        if (index(haystack, q) > 0) {
          printf "%-36s %-38s %s\n", $1, $2, $9
        }
      }
    ' "$INDEX_TSV"
  else
    find "$SRC_DIR" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; | grep -i -- "$query" || true
  fi
}

list_quarantine() {
  if [[ -f "$QUARANTINE_TSV" ]]; then
    awk -F '\t' 'NR > 1 { printf "%-36s %-30s %s\n", $1, $2, $6 }' "$QUARANTINE_TSV"
  else
    warn "Quarantine index not available in this archive."
  fi
}

search_quarantine() {
  local query
  query="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
  if [[ -f "$QUARANTINE_TSV" ]]; then
    awk -F '\t' -v q="$query" '
      NR > 1 {
        haystack = tolower($1 " " $2 " " $3 " " $4 " " $5 " " $6)
        if (index(haystack, q) > 0) {
          printf "%-36s %-30s %s\n", $1, $2, $6
        }
      }
    ' "$QUARANTINE_TSV"
  else
    warn "Quarantine index not available in this archive."
  fi
}

quarantine_record() {
  local skill="$1"
  [[ -f "$QUARANTINE_TSV" ]] || return 1
  awk -F '\t' -v skill="$skill" 'NR > 1 && $1 == skill { print $2 "\t" $6; found=1; exit } END { if (!found) exit 1 }' "$QUARANTINE_TSV"
}

skills_for_category() {
  local category="$1"
  [[ -f "$INDEX_TSV" ]] || { err "Category filtering requires dist/skills-index.tsv."; exit 1; }
  awk -F '\t' -v category="$category" 'NR > 1 && $2 == category { print $1 }' "$INDEX_TSV" | sort
}

skills_for_bundle() {
  local bundle="$1"
  [[ "$bundle" =~ ^[a-z0-9][a-z0-9-]*$ ]] || { err "Invalid bundle name."; return 1; }
  local bundle_file="$BUNDLES_DIR/$bundle.txt"
  [[ -f "$bundle_file" ]] || {
    err "Unknown bundle: $bundle"
    info "Available bundles:"
    list_bundles
    exit 1
  }
  grep -vE '^[[:space:]]*$' "$bundle_file"
}

# ---------- download skills ----------
TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

head1 "AI Agent Skills Library installer"
if [[ -n "$TARBALL_URL" ]]; then
  [[ "$TARBALL_URL" =~ ^(https://github.com/newmindsgroup/ai-agent-skills-library/archive/[a-f0-9]{40}\.tar\.gz|http://127\.0\.0\.1:[0-9]+/fixture\.tar\.gz)$ ]] || { err "Use a pinned repository archive."; exit 1; }
  curl -fsSL "$TARBALL_URL" | tar -xz -C "$TMPDIR"
  ARCHIVE_ROOT="$(find_archive_root)" || { err "Missing distribution."; exit 1; }
else
  ARCHIVE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
fi
SRC_DIR="$ARCHIVE_ROOT/dist/skills"
if [[ ! -d "$SRC_DIR" ]]; then
  SRC_DIR="$ARCHIVE_ROOT/skills"
fi
INDEX_TSV="$ARCHIVE_ROOT/dist/skills-index.tsv"
QUARANTINE_TSV="$ARCHIVE_ROOT/dist/quarantine-index.tsv"
RETIREMENT_TSV="$ARCHIVE_ROOT/dist/retirement-index.tsv"
[[ -s "$QUARANTINE_TSV" && -s "$INDEX_TSV" ]] || { err "Missing policy or index."; exit 1; }
[[ -f "$RETIREMENT_TSV" ]] || { err "Archive lacks retirement policy. Use a current release."; exit 1; }
awk -F '\t' '
  NR == 1 { if ($0 != "name\tsource_slug\ttools\tstatus\treason") exit 1; next }
  NF != 5 || $1 !~ /^[a-z0-9][a-z0-9-]*$/ || $2 !~ /^(\*|[a-z0-9][a-z0-9-]*)$/ || $3 == "" || $5 == "" { exit 1 }
  $2 == "*" && $3 != "claude-code" { exit 1 }
  $4 != "retired" && $4 != "quarantine" { exit 1 }
  { if (seen[$1]++) exit 1; n=split($3, t, ","); for(i=1;i<=n;i++) if(t[i] !~ /^(\*|claude-code|codex|cursor|windsurf|opencode|antigravity)$/) exit 1 }
  END { if (NR < 2) exit 1 }
' "$RETIREMENT_TSV" || { err "Invalid retirement policy."; exit 1; }
retirement_reason() {
  local name="$1" selected_tool="$2"
  awk -F '\t' -v name="$name" -v tool="$selected_tool" '
    FILENAME == ARGV[1] { if (FNR > 1 && $1 == name) source=$3; next }
    FNR > 1 && $1 == name && (source == "" || source == $2 || $2 == "*") {
      n=split($3, tools, ","); for(i=1;i<=n;i++) if(tools[i]=="*" || tools[i]==tool) {print $5; exit}
    }
  ' "$INDEX_TSV" "$RETIREMENT_TSV"
}

BUNDLES_DIR="$ARCHIVE_ROOT/dist/bundles"
[[ -d "$SRC_DIR" ]] || { err "Could not locate installable skills in archive."; exit 1; }

# ---------- discovery modes ----------
if [[ "$LIST_CATEGORIES" -eq 1 ]]; then
  head1 "Categories"
  list_categories
  exit 0
fi

if [[ "$LIST_BUNDLES" -eq 1 ]]; then
  head1 "Starter packs"
  list_bundles
  exit 0
fi

if [[ "$LIST_MODE" -eq 1 ]]; then
  head1 "Skills"
  list_skills
  exit 0
fi

if [[ "$LIST_QUARANTINE" -eq 1 ]]; then
  head1 "Quarantined and gated skills"
  list_quarantine
  exit 0
fi

if [[ -n "$QUARANTINE_SEARCH" ]]; then
  head1 "Quarantine results for \"$QUARANTINE_SEARCH\""
  search_quarantine "$QUARANTINE_SEARCH"
  exit 0
fi

if [[ -n "$SEARCH_QUERY" && ${#REQUESTED_SKILLS[@]} -eq 0 && -z "$BUNDLE_FILTER" && -z "$CATEGORY_FILTER" ]]; then
  head1 "Search results for \"$SEARCH_QUERY\""
  search_skills "$SEARCH_QUERY"
  exit 0
fi

# ---------- determine skills to install ----------
SKILLS=()
if [[ -n "$BUNDLE_FILTER" ]]; then
  bundle_selection="$(skills_for_bundle "$BUNDLE_FILTER")" || exit 1
  [[ -n "$bundle_selection" ]] || { err "Bundle selects no skills."; exit 1; }
  while IFS= read -r skill; do SKILLS+=("$skill"); done <<< "$bundle_selection"
fi
if [[ -n "$CATEGORY_FILTER" ]]; then
  category_selection="$(skills_for_category "$CATEGORY_FILTER")" || exit 1
  [[ -n "$category_selection" ]] || { err "Category selects no skills."; exit 1; }
  while IFS= read -r skill; do SKILLS+=("$skill"); done <<< "$category_selection"
fi
if [[ ${#REQUESTED_SKILLS[@]} -gt 0 ]]; then
  SKILLS+=("${REQUESTED_SKILLS[@]}")
fi
if [[ ${#SKILLS[@]} -eq 0 ]]; then
  if [[ "$INSTALL_ALL" -eq 0 ]]; then
    err "Select skills, --bundle, or --category. Bulk installation requires --all."
    exit 64
  fi
  while IFS= read -r d; do SKILLS+=("$(basename "$d")"); done < <(find "$SRC_DIR" -mindepth 1 -maxdepth 1 -type d | sort)
fi

DEDUPED_SKILLS=()
while IFS= read -r skill; do
  DEDUPED_SKILLS+=("$skill")
done < <(printf '%s\n' "${SKILLS[@]}" | dedupe)
SKILLS=("${DEDUPED_SKILLS[@]}")
for skill in "${SKILLS[@]}"; do
  [[ "$skill" =~ ^[a-z0-9][a-z0-9-]*$ ]] || { err "Invalid skill name: $skill"; exit 64; }
  global_reason="$(retirement_reason "$skill" "*")"
  if [[ -n "$global_reason" ]]; then
    for requested in "${REQUESTED_SKILLS[@]+${REQUESTED_SKILLS[@]}}"; do
      [[ "$requested" != "$skill" ]] || { err "Retired skill: $skill. $global_reason"; exit 1; }
    done
    continue
  fi
  if ! has_skill "$skill"; then
    if record="$(quarantine_record "$skill")"; then
      status="${record%%$'\t'*}"
      reason="${record#*$'\t'}"
      err "Skill blocked by safety policy: $skill"
      info "Status: $status"
      info "Reason: $reason"
      info "Use --quarantine-search \"$skill\" or read docs/SKILLS-SAFETY.md for review and reinstatement rules."
      exit 1
    fi
    err "Skill not found: $skill"
    info "Try --search \"$skill\" or --list."
    exit 1
  fi
done

info "Skills selected: ${#SKILLS[@]}"
if [[ ${#SKILLS[@]} -le 30 ]]; then
  printf '%s\n' "${SKILLS[@]}" | sed 's/^/  - /'
fi

# ---------- detect tools ----------
detect_tools() {
  local found=()
  [[ -d ".claude"        ]] && found+=("claude-code:project")
  [[ -d ".cursor"        ]] && found+=("cursor:project")
  [[ -f "AGENTS.md" || -d ".codex" ]] && found+=("codex:project")
  [[ -d ".windsurf"      ]] && found+=("windsurf:project")
  [[ -d ".opencode"      ]] && found+=("opencode:project")
  [[ -d ".agent"         ]] && found+=("antigravity:project")

  [[ ${#found[@]} -gt 0 ]] || return 0
  printf '%s\n' "${found[@]}" | dedupe
}

[[ "$SCOPE" != global || -n "$FORCED_TOOL" ]] || { err "Choose one global tool."; exit 64; }
if [[ -n "$FORCED_TOOL" ]]; then
  effective_scope="${SCOPE:-project}"
  TOOLS_DETECTED=("${FORCED_TOOL}:${effective_scope}")
else
  while IFS= read -r line; do
    [[ -n "$line" ]] && TOOLS_DETECTED+=("$line")
  done < <(detect_tools)
fi

if [[ ${#TOOLS_DETECTED[@]} -eq 0 ]]; then
  warn "No supported IDE detected in this directory or on your PATH."
  warn "Supported tools: claude-code, cursor, codex, windsurf, opencode, antigravity"
  warn "Run from inside a configured project, or re-run with --tool <name> --scope <project|global>."
  exit 2
fi

head1 "Detected tools"
for t in "${TOOLS_DETECTED[@]}"; do info "  - $t"; done

target_dir() {
  local tool="$1" scope="$2"
  case "$tool:$scope" in
    claude-code:project)  echo ".claude/skills" ;;
    claude-code:global)   echo "$HOME/.claude/skills" ;;
    cursor:project)       echo ".cursor/skills" ;;
    cursor:global)        echo "$HOME/.cursor/skills" ;;
    codex:project)        echo "skills" ;;
    codex:global)         echo "$HOME/.codex/skills" ;;
    windsurf:project)     echo ".windsurf/skills" ;;
    windsurf:global)      echo "$HOME/.windsurf/skills" ;;
    opencode:project)     echo ".opencode/skills" ;;
    opencode:global)      echo "$HOME/.config/opencode/skills" ;;
    antigravity:project)  echo ".agent/skills" ;;
    antigravity:global)   echo "$HOME/.gemini/antigravity/skills" ;;
    *) return 1 ;;
  esac
}

# Build all destination plans before any writes. Explicit requests fail; groups skip.
plan_skills() {
  local selected_tool="$1" skill reason requested
  for skill in "${SKILLS[@]}"; do
    reason="$(retirement_reason "$skill" "$selected_tool")"
    if [[ -n "$reason" ]]; then
      for requested in "${REQUESTED_SKILLS[@]+${REQUESTED_SKILLS[@]}}"; do
        [[ "$requested" != "$skill" ]] || { err "Retired for $selected_tool: $skill. $reason"; return 1; }
      done
      warn "Skipping $skill for $selected_tool: $reason" >&2
    else
      awk -F '\t' -v name="$skill" 'NR>1 && $1==name && $3!="" {n++} END{exit(n!=1)}' "$INDEX_TSV" || { err "Unindexed skill: $skill"; return 1; }
      if quarantine_record "$skill" >/dev/null; then err "Quarantined: $skill"; return 1; fi
      [[ -z "$(find "$SRC_DIR/$skill" -type l -print -quit)" ]] || { err "Linked source."; return 1; }
      printf '%s\n' "$skill"
    fi
  done
}
for t in "${TOOLS_DETECTED[@]}"; do
  dest="$(target_dir "${t%%:*}" "${SCOPE:-${t##*:}}")" || { err "Invalid tool or scope."; exit 64; }
  parent="$dest"
  while [[ "$parent" != / && "$parent" != . ]]; do
    [[ ! -L "$parent" && ( ! -e "$parent" || -d "$parent" ) ]] || { err "Unsafe destination."; exit 1; }
    parent="$(dirname "$parent")"
  done
  [[ ! -L AGENTS.md ]] || { err "Linked project instructions."; exit 1; }
  plan_skills "${t%%:*}" > "$TMPDIR/plan-${t%%:*}.txt" || exit 1
done
load_plan() {
  SKILLS_FOR_TOOL=()
  while IFS= read -r skill; do
    [[ -z "$skill" ]] || SKILLS_FOR_TOOL+=("$skill")
  done < "$TMPDIR/plan-$1.txt"
}

for t in "${TOOLS_DETECTED[@]}"; do
  load_plan "${t%%:*}"
  if [[ ${#SKILLS_FOR_TOOL[@]} -gt 0 ]]; then
    python3 -I "$(dirname "${BASH_SOURCE[0]}")/scripts/codex-project-skill.py" --verify-export "$ARCHIVE_ROOT" "${SKILLS_FOR_TOOL[@]}"
  fi
done

if [[ "$DRY_RUN" -eq 1 ]]; then
  head1 "Dry run"
  for t in "${TOOLS_DETECTED[@]}"; do
    tool="${t%%:*}"
    scope="${t##*:}"
    [[ -n "$SCOPE" ]] && scope="$SCOPE"
    dest="$(target_dir "$tool" "$scope")" || { warn "Unknown tool:$tool"; continue; }
    load_plan "$tool"
    info "Would install ${#SKILLS_FOR_TOOL[@]} skill(s) into $tool ($scope) at $dest"
  done
  exit 0
fi

# ---------- install per tool ----------
install_count=0
for t in "${TOOLS_DETECTED[@]}"; do
  tool="${t%%:*}"
  scope="${t##*:}"
  [[ -n "$SCOPE" ]] && scope="$SCOPE"

  dest="$(target_dir "$tool" "$scope")" || { warn "Unknown tool:$tool"; continue; }

  load_plan "$tool"
  [[ ${#SKILLS_FOR_TOOL[@]} -gt 0 ]] || { info "No eligible skills for $tool."; continue; }
  head1 "Installing into $tool ($scope) -> $dest"
  mkdir -p "$dest"

  for skill in "${SKILLS_FOR_TOOL[@]}"; do
    if [[ -e "$dest/$skill" || -L "$dest/$skill" ]]; then
      warn "Preserving existing $dest/$skill. Compare locally before replacement."
      continue
    fi
    cp -R "$SRC_DIR/$skill" "$dest/"
    ok "  Installed $skill"
    install_count=$((install_count+1))
  done

  if [[ "$tool" == "codex" && "$scope" == "project" && ! -f "AGENTS.md" ]]; then
    {
      echo "# AGENTS.md"
      echo ""
      echo "This project uses the AI Agent Skills Library ($REPO_URL)."
      echo ""
      echo "Skills live in \`skills/\`. Each skill is a folder with a \`SKILL.md\` file and optional \`references/\`, \`scripts/\`, and \`assets/\` directories. Apply the skill's instructions when the user's request matches the skill's description."
      echo ""
      echo "## Installed skills"
      echo ""
      for s in "${SKILLS_FOR_TOOL[@]}"; do echo "- [\`$s\`](skills/$s/SKILL.md)"; done
      echo ""
      echo "Read each skill's \`SKILL.md\` frontmatter to know when to trigger it."
    } > AGENTS.md
    ok "  Wrote AGENTS.md"
  fi
done

head1 "Done"
ok "$install_count skill(s) installed across ${#TOOLS_DETECTED[@]} tool(s)."
[[ "$UPDATE" -eq 1 || "$FORCE" -eq 1 ]] && info "Existing copies were preserved."
info "Restart your IDE or start a new session for skills to load."
info "See $REPO_URL for updates and new skills."
