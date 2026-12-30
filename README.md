# AI Agent Skills Library

**32 Markdown skills in 8 optional packs** for business, design, marketing and software delivery.

Choose one workflow for a project or install one pack in a clean profile. Each skill belongs to one pack.
The two marketplaces use the same packages. No pack includes executables, hooks, agents, credentials or external service configuration.

[Installation](docs/INSTALL.md) · [All 32 skills](docs/SKILLS-CATALOG.md) · [Pack contents](docs/STARTER-PACKS.md) · [Archive](archive/README.md) · [Safety policy](docs/SKILLS-SAFETY.md)

## Updating another computer

Choose one source for each skill. Check installed plugins and individual skills before adding a pack.
Use the [installation guide](docs/INSTALL.md) to preview a project copy. Preserve local edits before changing an existing installation.

The 2.0.1 packs narrow AI evaluation, data reconciliation and prompt triggers. They also clarify partial brand briefs and approval boundaries for sales work.
Earlier standalone plugin snapshots remain outside both marketplaces. Avoid installing them alongside a pack that supplies the same skill.

## Pick a workflow

| Goal | Pack | Skills | Try first |
|---|---|---:|---|
| Resolve identity, visual design and UX decisions | `agent-foundation` | 4 | [Product experience review](dist/skills/product-experience-review/SKILL.md) |
| Edit copy, newsletters and social drafts | `content-engine` | 5 | [Copy editing](dist/skills/copy-editing/SKILL.md) |
| Research customers and plan campaigns | `marketing-growth` | 4 | [Campaign brief](dist/skills/campaign-brief/SKILL.md) |
| Prepare outreach, sales conversations and follow-up | `ops-pipeline` | 5 | [Sales discovery brief](dist/skills/sales-discovery-brief/SKILL.md) |
| Evaluate a startup, financial results or vendor terms | `business-strategy` | 4 | [Business model](dist/skills/business-model-designer/SKILL.md) |
| Plan web and app work and verify releases | `builder-stack` | 4 | [Implementation plan](dist/skills/implementation-plan/SKILL.md) |
| Review deployment, privacy and reliability risks | `release-safety` | 5 | [Data governance](dist/skills/data-operations-governance/SKILL.md) |
| Improve reusable prompts and evaluations | `prompt-engineering-expert` | 1 | [Prompt engineering](dist/skills/prompt-engineering-expert/SKILL.md) |

## Start with a preview

Use a reviewed checkout and Python 3.10 or newer. Set the target to a separate Git project.

```bash
project=/absolute/path/to/your-project
python3 scripts/codex-project-skill.py campaign-brief --tool codex --project "$project"
```

Choose `codex`, `claude-code` or `cursor`. Add `--apply` to copy one skill. Run again with `--check` to verify the installed files.
This route checks the file list, hashes and exclusion policies. It leaves existing instructions and global settings alone.

**Use one installation route per skill.** Check personal, project and plugin copies first.
Avoid pointing a discovery tool at the repository root. It contains historical versions, unreviewed material and generated copies.

## How publication works

| Stage | What it contains | Can it install? |
|---|---|---|
| [Distribution](manifests/distribution.json) | 32 selected workflows with hashes, tags and provenance | Yes, by explicit selection |
| [Archive index](archive/inventory.tsv) | 1,283 other source variants, including 17 in eight identical instruction groups | No |
| [Quarantine](docs/SKILLS-SAFETY.md) | 208 separately gated skills | No |
| [Retirement rules](docs/SKILL-RETIREMENT.md) | Source and app restrictions, including absent historical names | Restrictions overlap other records |

The generator builds [individual skills](dist/skills/) and [plugins](dist/plugins/) from the same reviewed files.
An upstream change never promotes itself. [Contributors](CONTRIBUTING.md) must review changes and update file pins explicitly.

The clean-profile checks cover Codex discovery and Claude Code plugin installation. Cursor checks cover file placement.
Validate your own session and permissions before using client data. A successful install does not certify output quality, licensing or regulatory compliance.

[Security reporting](SECURITY.md) · [Licenses and upstream notices](NOTICE.md) · [Change log](CHANGELOG.md)

Version-Timestamp: 2026-12-30 16:47:40 AST
