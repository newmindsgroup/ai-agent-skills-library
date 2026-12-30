# Skill Trust and Provenance

Generated trust overview for the installable skill library.

Each published package has a file inventory and content hashes. Keyword flags indicate topics for review. They do not establish safety or misconduct.

## Trust Levels

| Trust level | Count | Meaning |
|---|---:|---|
| `curated` | 32 | Maintained locally, including licensed adaptations with upstream notices. |

## Risk Flags

| Risk flag | Count |
|---|---:|
| `secrets-sensitive` | 13 |
| `security-sensitive` | 11 |

## Source Groups

| Source | Type | Trust posture | Skills |
|---|---|---|---:|
| Maintained library | `original` | Curated in this repo | 32 |

## Safety Quarantine

208 skill(s) are preserved under `../quarantine/` but removed from the default install/export path. See [`SKILLS-SAFETY.md`](SKILLS-SAFETY.md) for the policy, reasons, and reinstatement rules.

Machine-readable trust fields are included in [`../dist/skills-index.json`](../dist/skills-index.json) and [`../manifests/skills-manifest.json`](../manifests/skills-manifest.json).
