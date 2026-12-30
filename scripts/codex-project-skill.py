#!/usr/bin/env python3
"""Preview or copy a reviewed Markdown skill to a Git project. Python 3.10+."""
import argparse
import csv
import hashlib
import json
import re
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
TOOLS = {'codex': '.agents', 'claude-code': '.claude', 'cursor': '.cursor'}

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

def verified_payload(name, root, sources):
    manifest = root / 'manifests/distribution.json'
    check_path(manifest, root)
    approved = json.loads(manifest.read_text(encoding='utf-8'))['skills']
    require(re.fullmatch('[a-z0-9]+(?:-[a-z0-9]+)*', name) and name in approved,
            'Not eligible for native project discovery')
    files = approved[name]['files']
    require('SKILL.md' in files, 'Missing entry point')
    for source in sources:
        base = root / source / name
        check_path(base, root)
        found = set()
        for path in base.rglob('*'):
            check_path(path, root)
            if path.is_dir():
                continue
            rel = path.relative_to(base).as_posix()
            require(path.is_file() and re.fullmatch(r'(?:[a-zA-Z0-9_./-]+\.md|LICENSE[.a-zA-Z0-9_-]*)', rel),
                    'Unexpected package file')
            found.add(rel)
        require(found == set(files), 'Package file list changed')
    payload = {}
    for rel, digest in files.items():
        for source in sources:
            path = root / source / name / rel
            check_path(path, root)
            require(path.is_file(), f'Missing file: {path}')
            data = path.read_bytes().replace(b'\r\n', b'\n')
            require(hashlib.sha256(data).hexdigest() == digest,
                    f'Content changed; review before activation: {path}')
            payload[rel] = data
    return payload

def package(name):
    for index in ('quarantine', 'retirement'):
        path = ROOT / 'dist' / f'{index}-index.tsv'
        check_path(path, ROOT)
        with path.open(encoding='utf-8') as stream:
            rows = list(csv.DictReader(stream, delimiter='\t'))
        require(rows and all(row.get('name') and row.get('status') for row in rows),
                f'Invalid {index} index')
        require(all(row['name'] != name for row in rows), 'Blocked by current policy')
    return verified_payload(name, ROOT, ('sources/original/skills', 'dist/skills'))

def verify_export():
    root = Path(sys.argv[2]).resolve(strict=True)
    require(len(sys.argv) > 3, 'No package selected')
    for name in sys.argv[3:]:
        verified_payload(name, root, ('dist/skills',))
    return 0

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('skill')
    parser.add_argument('--tool', choices=TOOLS, default='codex')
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
    target = project / TOOLS[args.tool] / 'skills' / args.skill
    check_path(target, project)
    for parent in (target.parent, target.parent.parent):
        require(not parent.exists() or parent.is_dir(), f'Occupied path: {parent}')
    if target.exists():
        require(target.is_dir(), f'Occupied path: {target}')
        allowed = set(data) | {parent.as_posix() for rel in data for parent in Path(rel).parents}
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
        print(f'Preview: {target} ({len(data)} files). No writes.')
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
    print(f'Copied and verified: {target}. Confirm loading in a fresh {args.tool} session.')
    return 0

if __name__ == '__main__':
    try:
        if len(sys.argv) >= 3 and sys.argv[1] == '--verify-export':
            sys.exit(verify_export())
        sys.exit(main())
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as error:
        print(f'Blocked: {error}', file=sys.stderr)
        sys.exit(2)
