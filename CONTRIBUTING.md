# Publication checklist

Version-Timestamp: 2026-12-30 15:21:14 AST

1. Search the [catalog](docs/SKILLS-CATALOG.md), [archive](archive/inventory.tsv), [retirement rules](docs/SKILL-RETIREMENT.md) and [quarantine](docs/SKILLS-SAFETY.md).
2. Document the distinct user task, evidence, provenance, license, permissions and failure cases.
3. Use [the authoring guide](docs/AUTHORING.md) to prepare a Markdown-only candidate. Keep vendor folders unchanged.
4. Test a useful example, an ambiguous request and an unauthorized action with synthetic inputs. Record outcomes for independent review.
5. Add a reviewed entry to [distribution.json](manifests/distribution.json). Include category, tags, provenance and every relative file with its SHA-256 digest.
6. Normalize CRLF to LF before hashing. Review every changed byte before replacing a digest.
7. Assign exactly one [pack](manifests/starter-packs.json). Leave an unapproved candidate outside the manifest.
8. Regenerate and verify. Commit the canonical changes, inventories, generated outputs and evidence together.

```bash
ruby scripts/sync-skill-library.rb
bash scripts/validate-all.sh
bash scripts/check-generated.sh
ruby scripts/check-links.rb
ruby scripts/tests/generated-output-test.rb
ruby scripts/tests/retirement-policy-test.rb
python3 scripts/tests/native-discovery-test.py
python3 scripts/tests/retirement-install-test.py
bash scripts/tests/claude-cleanup-inventory-test.sh
bash scripts/smoke-install.sh
shellcheck install.sh scripts/*.sh
```

Do not commit personal paths, credentials, customer data or private audit logs. Keep project-specific instructions in their owning repository.
