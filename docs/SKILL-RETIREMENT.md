# Skill retirement enforcement

Version-Timestamp: 2026-12-08 09:37:08 AST

The library preserves source evidence while excluding retired variants from installation.
Rules identify both the skill name and source folder. A similarly named plugin from another publisher is a separate artifact.

## Current decisions

| Source variant | Distribution decision | Reason |
|---|---|---|
| Community graphify | Quarantined | Broad triggering and unpinned global installation |
| Community frontend-design | Quarantined | Overrides project design systems and platform conventions |
| Imported ai-product | Retired | Truncated routing description and replacement workflows |
| Imported lint-and-validate | Retired | Replaced by project-specific quality checks |
| code-review-excellence, bug-hunter, architecture, backend-architect | Retired for Claude standalone installation | Duplicate Claude workflows; eligible Codex variants remain available |

All table rows refer to `sickn33-antigravity-awesome-skills` source variants.
Three absent Claude standalone names also remain blocked: `grill-me`, `security-audit`, and `business-model-canvas`.
These historical destination rules apply to standalone exports, not similarly named plugins.
Reintroducing an absent source requires policy review before generation succeeds.
The [retirement manifest](../manifests/skill-retirement-policy.json) supplies the authoritative rules.
The [historical register](../retired/README.md) separately records retired agents and other absent standalone copies.

## Installer behavior

Select explicit skills, a bundle, or a category. Installation without a selection stops.
Use `--all` or PowerShell `-All` only when bulk installation is intentional.

Explicit requests for retired variants fail before destination writes.
Bundles, categories, and bulk selections skip ineligible variants with reasons.
Every detected app receives its own installation plan.
Dry runs and updates use those same rules.
An empty category or missing bundle fails instead of selecting everything.

Existing local copies remain untouched unless explicitly selected for an eligible update.
These rules do not remove local files, uninstall plugins, or inspect other computers.
Project-specific tools remain eligible for separate vetting outside this global distribution policy.

## Source preservation and recovery

The four excluded source variants remain unchanged under `sources/` for review.
Generated export removal is not source deletion.
The former Graphify setup script exits without installing or registering anything.
The team setup script no longer invokes it.

Review the source before proposing reinstatement. Update the retirement manifest only after resolving the recorded concerns.
Run `ruby scripts/sync-skill-library.rb` after approved policy changes.
Run the configured validation and installer tests before publishing.

For local cleanup, preserve a backup outside all skill discovery roots.
Record original paths and hashes. Preserve symlinks and shared sources used by other apps.
Restore only the required artifact after reviewing its retirement reason.
Never restore an entire configuration backup over newer user changes.

## Verification

Unix and Windows CI run the same isolated installer scenarios.
Tests cover explicit requests, bundles, categories, bulk installation, updates, force, mixed destinations, missing policy, and source identity.
No test installs into a real user skill directory.
