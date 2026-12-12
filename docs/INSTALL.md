# Detailed install guide

The legacy installer detects several tools and may select more than one. Use explicit tools and project scope. For native Codex discovery, use the separate project-only option below. This doc is for teammates who want to understand what it's doing, or who use a tool the installer doesn't cover (Claude Projects, ChatGPT Custom GPTs, Gemini Gems).

This repo keeps canonical skills organized by source under `sources/<source-folder>/skills/`. The installer uses the generated safe-default flat export at `dist/skills/`, because IDEs expect `<skills-root>/<skill-name>/SKILL.md`.

## Discovery-first installs

The [generated index](../dist/skills-index.json) tracks current inventory, not approval for global activation. The installer can list, search, preview, and install curated starter packs.

Skills removed by the safety policy are preserved under `quarantine/` and documented in [`SKILLS-SAFETY.md`](SKILLS-SAFETY.md); they are not installed by the one-line installer.

```bash
# List curated starter packs
curl -fsSL https://raw.githubusercontent.com/newmindsgroup/ai-agent-skills-library/main/install.sh | bash -s -- --bundles

# Search before installing
curl -fsSL https://raw.githubusercontent.com/newmindsgroup/ai-agent-skills-library/main/install.sh | bash -s -- --search "business model"

# See why a removed skill is blocked
curl -fsSL https://raw.githubusercontent.com/newmindsgroup/ai-agent-skills-library/main/install.sh | bash -s -- --quarantine-search "stripe"

# Preview a starter pack
curl -fsSL https://raw.githubusercontent.com/newmindsgroup/ai-agent-skills-library/main/install.sh | bash -s -- --bundle codex-essentials --dry-run

# Install a starter pack
curl -fsSL https://raw.githubusercontent.com/newmindsgroup/ai-agent-skills-library/main/install.sh | bash -s -- --bundle codex-essentials

# Refresh a selected skill
curl -fsSL https://raw.githubusercontent.com/newmindsgroup/ai-agent-skills-library/main/install.sh | bash -s -- --update newsletter-drafter
```

Useful flags: `--list`, `--search`, `--quarantine`, `--quarantine-search`, `--bundles`, `--categories`, `--bundle`, `--category`, `--dry-run`, `--force`, `--update`, and `--all`.

Starter-pack details live in [`STARTER-PACKS.md`](STARTER-PACKS.md). Machine-readable safe-default indexes live in `dist/skills-index.json`, `dist/skills-index.tsv`, `dist/bundles.json`, and `dist/bundles/`. Blocked/gated skill indexes live in `dist/quarantine-index.json` and `dist/quarantine-index.tsv`.

If you request a quarantined skill by name, the installer refuses it and prints the safety status and reason instead of silently failing.

## Local Codex safety audit

The public installer only installs the safe-default export, but older local Codex installs may still contain skills that are now quarantined. Use the local audit script to scan and clean already-installed user skill roots:

```bash
# Preview only
ruby scripts/audit-local-codex-skills.rb

# Move policy-matched local skills out of active Codex discovery
ruby scripts/audit-local-codex-skills.rb --apply --fail-on-policy-matches
```

The script scans `~/.codex/skills`, `~/.agents/skills`, and Codex runtime/plugin roots. It only moves policy-matched user-installed skills; system and plugin-managed roots are reported but left in place. Moved skills are preserved under `~/.codex/skill-quarantine/<timestamp>/`.

## Native Agent Skills support

Verify the active project and profile first. Review the skill body and references before use. Installation is not permission to send messages, publish, spend money or change access.

### Claude Code

- **Project**: `.claude/skills/<name>/SKILL.md`
- **Global**: `~/.claude/skills/<name>/SKILL.md`
- Confirm [Claude Code skills](https://code.claude.com/docs/en/skills) in a new session. Do not assume plugin installation merely because a marketplace lists the skill.

### Cursor

- **Project**: `.cursor/skills/<name>/SKILL.md`
- Fallback: copy the body of `SKILL.md` into `.cursor/rules/<name>.md` (drop the YAML frontmatter) for Cursor Rules.

### Codex CLI (OpenAI)

[OpenAI documents](https://learn.chatgpt.com/docs/build-skills) project discovery at `.agents/skills/<name>/SKILL.md` and user discovery at `~/.agents/skills/`. The legacy installers instead copy to project `skills/` (and may create an `AGENTS.md` pointer) or user `~/.codex/skills/`. Those copies do not prove native discovery. Do not bulk-migrate them.

**Project-only option** (Python 3.10+, run from a reviewed library checkout): choose `design-methodology` for a design process or `brand-ssot-precedence` for reconciling a project’s brand files. Review the original Markdown under `sources/original/skills/`. Ignore embedded installer examples. Neither skill needs another install for this check.

```bash
python3 scripts/codex-project-skill.py design-methodology --project /path/to/project
# After reviewing the preview and the destination:
python3 scripts/codex-project-skill.py design-methodology --project /path/to/project --apply
python3 scripts/codex-project-skill.py design-methodology --project /path/to/project --check
```

Use a separate Git project root with a direct, non-linked path. The adapter accepts only the two pinned Markdown file sets, checks source and export bytes after line-ending normalization, and rejects blocked names, links or conflicting files. It does not download, invoke a skill, change `AGENTS.md`, or install globally. A changed source needs review and new pins. Inspect the project diff before committing or sharing it: other agents may discover the same files.

In a fresh Codex session rooted in that project, confirm the skill and its path appear once. Request a read-only explanation of the relevant design steps, not execution. If absent, check the session directory and skill settings before trying another copy. To undo, remove only a folder this run created, after checking for local changes. Never delete unrelated skills or the whole discovery root.

### Orca

[Orca launches the selected agent](https://orca.dev/docs/agents/supported). Verify the actual Codex, Claude Code or OpenCode profile and worktree, not a separate Orca skill folder. Choose Manual under Settings → Agents → Agent Permissions before a new launch and check custom arguments separately. Verify discovery inside the actual worktree. Do not copy secrets or global configuration.

### Windsurf (Codeium)

- **Project**: `.windsurf/skills/<name>/SKILL.md`
- Alternative: paste the SKILL.md body into a Cascade Rule via Windsurf settings.

### OpenCode

- **Project**: `.opencode/skills/<name>/SKILL.md`
- **Global**: `~/.config/opencode/skills/<name>/SKILL.md`
- Check [OpenCode discovery](https://opencode.ai/docs/skills/) before copying. The same project may expose shared skills already. Confirm the selected skill in a fresh session.

### Google Antigravity

- **Workspace**: `<workspace-root>/.agent/skills/<name>/SKILL.md`
- **Global**: `~/.gemini/antigravity/skills/<name>/SKILL.md`
- Workspace skills take priority over global skills with the same name.

## Non-IDE tools (manual setup)

These platforms don't have a filesystem-based skill discovery mechanism. You need to attach files and paste instructions manually.

### Claude Projects (claude.ai)

1. Create a new Project.
2. Upload these files to the Project's knowledge base:
   - `dist/skills/<name>/SKILL.md`
   - Every file under `dist/skills/<name>/references/`
3. In the **Custom Instructions** field, paste:
   > Follow the operating principles in `SKILL.md` on every response. Consult the reference files when a task matches the skill's description.

### ChatGPT Custom GPT

1. Create a new GPT.
2. In **Instructions**, paste the body of `SKILL.md` (drop the YAML frontmatter).
3. In **Knowledge**, upload every file under `references/`.

### ChatGPT Projects

Same as Claude Projects — attach files, paste SKILL.md body into Project Instructions.

### Gemini Gems

1. Create a new Gem.
2. Paste the SKILL.md body into the Instructions field.
3. Attach the reference files to the Gem's knowledge.

### Generic chat (no file support)

Paste the body of `SKILL.md` at the top of your conversation. End with: "Confirm by responding with: 'Ready.' Then await my first task."

## Validation

After install, verify at least one skill loaded:

```bash
# Claude Code
ls ~/.claude/skills/ || ls .claude/skills/

# OpenCode
ls ~/.config/opencode/skills/ || ls .opencode/skills/

# Antigravity
ls ~/.gemini/antigravity/skills/ || ls .agent/skills/
```

Then open your IDE and ask the AI a question that should trigger a skill (e.g., "What operating principles should you follow on this project?"). If the skill is loaded, the AI should reference it.

## Troubleshooting

**Nothing installed — "No supported IDE detected".**
Run from inside a folder that already has one of `.claude/`, `.cursor/`, `.windsurf/`, `.opencode/`, `.agent/`, or `AGENTS.md`. Or force it: `--tool claude-code --scope global`.

**The AI isn't following the skill's rules.**
Skill metadata loads at session start (Level 1), but the body only loads when the skill is *triggered* (Level 2). Ask a question that clearly matches the skill's description, or explicitly reference it by name.

**"Skill already exists, skipping."**
The installer does not overwrite by default. Use `--force` or `--update` to refresh selected existing skills.

**Permission denied on install.sh.**
Use `bash install.sh` explicitly, or `chmod +x install.sh` if you've cloned the repo.
