#!/usr/bin/env python3
"""Preview or copy a narrow, reviewed Markdown skill to a Codex project. Python 3.10+."""
import argparse
import csv
import hashlib
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
# Pin the entire file set, not only SKILL.md. Re-review before changing these.
APPROVED = {
    "brand-ssot-precedence": {
        "SKILL.md": "4b4fe3f2af764ab4fbd3ecbc7cdea88ec05faf5ce9e47ea8a0d24318e0147ccf"
    },
    "design-methodology": {
        "SKILL.md": "28ddbefa0131e9ba05a5d549782d850ead072b5518906ffbffa3308683cfc1a3",
        "references/golden-ratio.md": "c5e5ae0f726694a5bf775effd674287dea5b5fc24be6df440b95e4d6e34defcc",
        "references/honesty-protocol.md": "38b34d9d8c45c1af780d6940b76d3c58aa7ba61ac96ce0e11cf77f6e149607a4",
        "references/iteration-playbook.md": "30697e4abb1422e006e34439ddb5077d696fe4a4b57f8dcf76a22a740b8fbf51"
    }
}

def require(condition, message):
    if not condition:
        raise ValueError(message)

def linked(path):
    return path.is_symlink() or (os.name == 'nt' and path.exists()
                                and path.stat(follow_symlinks=False).st_file_attributes & 0x400)

def check_path(path, root):
    while path != root:
        require(not linked(path), f"Linked path needs manual review: {path}")
        path = path.parent

def package(name):
    require(name in APPROVED, 'Not eligible for native project discovery')
    for index in ('quarantine', 'retirement'):
        path = ROOT / 'dist' / f'{index}-index.tsv'
        check_path(path, ROOT)
        with path.open(encoding='utf-8') as stream:
            rows = list(csv.DictReader(stream, delimiter='\t'))
        require(rows and all(row.get('name') and row.get('status') for row in rows),
                f'Invalid {index} index')
        require(all(row['name'] != name for row in rows), 'Blocked by current policy')
    payload = {}
    for rel, digest in APPROVED[name].items():
        for source in ('sources/original/skills', 'dist/skills'):
            path = ROOT / source / name / rel
            check_path(path, ROOT)
            require(path.is_file(), f'Missing file: {path}')
            data = path.read_bytes().replace(b'\r\n', b'\n')
            require(hashlib.sha256(data).hexdigest() == digest,
                    f'Content changed; review before activation: {path}')
            payload[rel] = data
    return payload

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('skill', choices=sorted(APPROVED))
    parser.add_argument('--project', required=True, type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--apply', action='store_true')
    mode.add_argument('--check', action='store_true')
    args = parser.parse_args()
    project = args.project.expanduser().absolute()
    require('..' not in project.parts, 'Use a direct project path')
    check_path(project, Path(project.anchor))
    require(project.is_dir() and project.resolve() not in
            (ROOT, Path.home().resolve(), Path(project.anchor)), 'Choose a separate project directory')
    require((project / '.git').exists(), 'Choose a Git project root')
    data = package(args.skill)
    target = project / '.agents' / 'skills' / args.skill
    check_path(target, project)
    for parent in (target.parent, target.parent.parent):
        require(not parent.exists() or parent.is_dir(), f'Occupied path: {parent}')
    if target.exists():
        require(target.is_dir(), f'Occupied path: {target}')
        allowed = set(data) | {str(Path(rel).parent) for rel in data}
        for item in target.rglob('*'):
            check_path(item, project)
            require(item.relative_to(target).as_posix() in allowed, f'Unmanaged file: {item}')
        for rel, expected in data.items():
            path = target / rel
            require(path.is_file() and path.read_bytes() == expected, f'Local content differs: {path}')
        print(f'Files match: {target}')
        return 0
    if args.check:
        print(f'Not present: {target}')
        return 1
    if not args.apply:
        print(f'Preview: {target} ({len(data)} Markdown files). No writes.')
        return 0
    target.mkdir(parents=True, exist_ok=False)
    # Publish the entry point last. An interrupted copy should not become discoverable.
    for rel in sorted(data, key=lambda r: r == 'SKILL.md'):
        path = target / rel
        path.parent.mkdir(exist_ok=True)
        check_path(path, project)
        with path.open('xb') as handle:
            handle.write(data[rel])
        require(path.read_bytes() == data[rel], f'Readback failed: {path}')
    print(f'Copied and verified: {target}. Confirm loading in a fresh Codex session.')
    return 0

if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, csv.Error) as error:
        print(f'Blocked: {error}', file=sys.stderr)
        sys.exit(2)
