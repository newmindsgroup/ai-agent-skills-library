# Review archive

Version-Timestamp: 2026-12-30 15:21:14 AST

**Keep this folder outside every skill and plugin discovery root.** Historical instructions may be unsafe or obsolete.

The [inventory](inventory.tsv) lists each excluded source path once. Canonical folders remain in place for attribution and reproducible comparisons.
The generator only selects explicitly pinned files from `sources/original/skills/`. It never exports a directory because someone added it to the repository.

| Disposition | Meaning |
|---|---|
| `retirement-policy` | A source-specific restriction applies. Consult the [rules](../docs/SKILL-RETIREMENT.md). |
| `superseded` | A maintained variant exists or this older first-party workflow left distribution. |
| `duplicate-body` | Another source has the same trimmed instruction body after frontmatter removal. Match on duplicate_group. |
| `runtime-managed` | Use the copy supplied with the host application. |
| `needs-review` | A code file or sensitive keyword warrants inspection. A flag alone does not establish malicious behavior. |
| `reference-only` | No current distribution approval. This includes specialized project workflows. |

The [quarantine](../docs/SKILLS-SAFETY.md) is separate. The [retirement register](../retired/README.md) also records historical names.
The prior agents, shortcuts, installation stack and workflow versions are preserved here. Stack scripts have a text suffix and no executable bit.
Treat historical setup guides as evidence only. The `curation/` directory contains evaluation snapshots and provenance, outside both marketplaces.

## Reconsider a workflow

1. Identify the missing task and compare its closest current equivalent.
2. Verify publisher, license, source revision, necessary permissions and data flows.
3. Test representative inputs, conflicting instructions and failure cases with synthetic data.
4. Adapt the minimum useful instructions in a new review branch. Preserve notices.
5. Follow [the publication checklist](../CONTRIBUTING.md). Never restore a whole archive into a live profile.
