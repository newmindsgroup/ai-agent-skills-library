#!/usr/bin/env bash
# Smoke test the installer against the current checkout.
set -euo pipefail

cd "$(dirname "$0")/.."

unset TARBALL_URL
project="$(mktemp -d)"
installer="$(pwd)/install.sh"

cleanup() {
  rm -rf "$project"
}
trap cleanup EXIT



(
  cd "$project"
  bash "$installer" --list >"$project"/ai-agent-skills-install-list.log
  bash "$installer" --bundles >"$project"/ai-agent-skills-install-bundles.log
  bash "$installer" --quarantine >"$project"/ai-agent-skills-install-quarantine.log
  bash "$installer" --quarantine-search stripe >"$project"/ai-agent-skills-install-quarantine-search.log
  bash "$installer" --search newsletter >"$project"/ai-agent-skills-install-search.log
  bash "$installer" --tool codex --scope project --bundle agent-foundation --dry-run >"$project"/ai-agent-skills-install-dry-run.log
  if bash "$installer" --tool codex --scope project stripe-automation >"$project"/ai-agent-skills-install-blocked.log 2>&1; then
    echo "Expected quarantined skill install to fail." >&2
    exit 1
  fi
  grep -q "Skill blocked by safety policy: stripe-automation" "$project"/ai-agent-skills-install-blocked.log
  bash "$installer" --tool codex --scope project newsletter-drafter >"$project"/ai-agent-skills-install-single.log
  test -f skills/newsletter-drafter/SKILL.md
  test -f AGENTS.md
)

echo "Installer smoke test passed."
