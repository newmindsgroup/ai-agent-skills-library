# Flat Skills Export

This directory is generated from `../sources/<source>/skills/`.
It contains only the safe default install set. Skills removed by the safety
policy are preserved under `../quarantine/` and documented in
`../docs/SKILLS-SAFETY.md`. Retired source variants remain in `sources/`
for review, excluded by `../manifests/skill-retirement-policy.json`.
Destination-specific restrictions are enforced by both installers.

Agent Skills-compatible tools generally expect a flat layout:

```text
<skills-root>/<skill-name>/SKILL.md
```

Do not edit `dist/skills/` directly. Edit the canonical source skill under `sources/`, then run:

```bash
ruby scripts/sync-skill-library.rb
```

Search and discovery artifacts are generated beside this directory:

- `skills-index.json` - machine-readable search index
- `skills-index.tsv` - shell-friendly search index
- `retirement-index.tsv` - source-scoped distribution and app retirement rules
- `quarantine-index.json` and `quarantine-index.tsv` - blocked/gated skill index
- `bundles.json` and `bundles/*.txt` - starter-pack definitions for installers
