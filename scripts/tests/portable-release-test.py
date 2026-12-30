"""Check scoped activation and the two optional compatibility packages."""
# Version-Timestamp: 2026-12-30 16:41:34 AST
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parents[2]
skills = root / "dist/skills"
for name, rule in {
    "ai-reliability-evaluation": "cross-account disclosure",
    "data-operations-governance": "Equal totals",
    "inbound-triage": "payment changes",
    "prompt-engineering-expert": "instruction-caused failure",
}.items():
    text = (skills / name / "SKILL.md").read_text(encoding="utf-8")
    assert "\ncategory:" not in text.split("---", 2)[1], name
    assert rule in text, name


def inventory(folder):
    result = {}
    for path in folder.rglob("*"):
        assert not path.is_symlink()
        if path.is_file():
            data = path.read_bytes().replace(b"\r\n", b"\n")
            result[path.relative_to(folder).as_posix()] = hashlib.sha256(data).hexdigest()
    return result


seen = set()
for name in ("business-strategy-curated", "marketing-growth-curated"):
    folder = root / "curation/plugins" / name
    manifest = json.loads((folder / "RELEASE-HASHES.json").read_text(encoding="utf-8"))
    files = inventory(folder)
    del files["RELEASE-HASHES.json"]
    assert files == manifest["files"]
    for path in (folder / "skills").iterdir():
        assert path.name not in seen
        assert inventory(path) == inventory(skills / path.name)
        seen.add(path.name)
assert len(seen) == 6
