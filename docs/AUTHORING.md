# Author a workflow

Version-Timestamp: 2026-12-30 15:21:14 AST

Create a candidate with `bash scripts/new-skill.sh drafting-proposals`. Edit its `SKILL.md` in `sources/original/skills/`.
Use a unique lowercase hyphenated name matching the directory. Write a concrete trigger and intended output in the description.
Declare the correct license. Preserve upstream notices. Use local Markdown references for detail. Keep the entry point below 500 lines.

Define the minimum inputs, output format, limits, evidence requirements and an example.
Separate analysis and drafting from external actions. Respect project rules and user approval.
Avoid hidden dependencies, broad triggers, automatic installs, sensitive data collection and hardcoded user paths.

A scaffold starts outside distribution. Follow the [publication checklist](../CONTRIBUTING.md) before adding it to any pack.
