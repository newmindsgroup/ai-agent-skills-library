# Install and verify

Version-Timestamp: 2026-12-30 15:21:14 AST

Start with a reviewed commit in a separate checkout. Avoid remote shell pipelines. Run these commands from the library root.

## One project skill

Use Python 3.10 or newer. Replace the example path with your Git project.

```bash
project=/absolute/path/to/project
python3 scripts/codex-project-skill.py campaign-brief --project "$project" --tool codex
python3 scripts/codex-project-skill.py campaign-brief --project "$project" --tool codex --apply
python3 scripts/codex-project-skill.py campaign-brief --project "$project" --tool codex --check
```

On Windows use `py -3` or `python` and a quoted absolute project path.

| Tool | Project folder | Evidence |
|---|---|---|
| `codex` | `.agents/skills/` | Project copy and readback. Plugin discovery checked separately. |
| `claude-code` | `.claude/skills/` | Project copy and readback. Plugin installation checked separately. |
| `cursor` | `.cursor/skills/` | Project copy and readback. Confirm discovery in your version. |

The adapter verifies source and export hashes after normalizing Windows line endings. It rejects unexpected files and linked paths.
An identical installation succeeds without rewriting it. A different copy stops installation. Check mode returns 1 for absence and 2 for a blocked request.

## One plugin

Use a clean profile for the first test. Registering a marketplace changes the selected profile.
Choose one of these command pairs. Each pack has the same name in both marketplaces.

**Codex CLI**

```bash
codex plugin marketplace add "$PWD"
codex plugin add business-strategy@ai-agent-skills-library
```

**Claude Code**

```bash
claude plugin marketplace add "$PWD"
claude plugin install business-strategy@ai-agent-skills-library
```

Keep the reviewed checkout available. Open a new session and confirm each expected skill appears once.
Try a synthetic task, such as explaining an actual cost of 120 against a budget of 100.
Expect a cost overrun of 20 and no invented cause. Never supply credentials or customer records for a smoke test.

## Existing setups and rollback

Compare [pack contents](STARTER-PACKS.md) with personal skills, project skills and installed plugins.
If a name overlaps, keep one provider. Prefer individual project skills for gaps.
Changing this library leaves earlier installations on other computers unchanged.

Before replacing a local skill, preserve its whole folder outside discovery roots. Record the original path and compare edits.
To undo a project install, move only the verified new folder outside discovery. Restore the prior copy if needed.
For plugins, disable the chosen pack through the host and confirm discovery again. Preserve unrelated marketplace settings.

## Compatibility installers

The Bash and PowerShell scripts read the checkout by default. Both use Python 3.10 or newer to check exported files. Run them from the target project with an absolute script path.
Select a tool and project scope explicitly. Otherwise matching project markers can select multiple destinations.
Global installation requires an explicit tool. Existing copies are skipped, including with force or update flags.

```bash
bash /path/to/library/install.sh --search negotiation
bash /path/to/library/install.sh --tool claude-code --scope project --bundle ops-pipeline --dry-run
```

```powershell
& 'C:\path\to\library\install.ps1' -Tool claude-code -Scope project -Bundle ops-pipeline -DryRun
```

Legacy Codex project mode uses `skills/` and creates a missing `AGENTS.md`. Prefer the Python adapter for native discovery and additional source checks.
Legacy paths for Windsurf, OpenCode and Antigravity are compatibility mappings only. Check host support and discovery separately.
For other tools, inspect the selected [Markdown workflow](../dist/skills/) and follow the host's supported import procedure.
