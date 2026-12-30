#!/usr/bin/env python3
"""Check export boundaries and native selection, without invoking any skill."""
import csv
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
ENTRY = ROOT / 'scripts/codex-project-skill.py'
DESIGN = 'design-methodology'
BRAND = 'brand-ssot-precedence'

class Discovery(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name).resolve()
        self.project = self.home / 'project with spaces'
        (self.project / '.git').mkdir(parents=True)
        self.target = self.project / '.agents/skills'

    def invoke(self, *args, code=0):
        result = subprocess.run([sys.executable, str(ENTRY), '--project', str(self.project), *args],
                                env=dict(os.environ, HOME=str(self.home), USERPROFILE=str(self.home)),
                                cwd=self.home, text=True, capture_output=True)
        self.assertEqual(code, result.returncode, result.stdout + result.stderr)
        self.assertFalse((self.home / '.agents').exists())

    def test_changed_or_blocked_payload_fails_before_any_writes(self):
        library = self.home / 'library'
        entry = library / 'scripts' / ENTRY.name
        entry.parent.mkdir(parents=True)
        shutil.copyfile(ENTRY, entry)
        (library / 'manifests').mkdir()
        shutil.copyfile(ROOT / 'manifests/distribution.json', library / 'manifests/distribution.json')
        for root in ('dist/skills', 'sources/original/skills'):
            shutil.copytree(ROOT / root / BRAND, library / root / BRAND)
        for name in ('quarantine', 'retirement'):
            index = f'dist/{name}-index.tsv'
            shutil.copyfile(ROOT / index, library / index)
        def blocked():
            result = subprocess.run([sys.executable, str(entry), BRAND, '--project',
                                     str(self.project), '--apply'], capture_output=True)
            self.assertEqual(2, result.returncode, result.stderr)
            self.assertFalse(self.target.parent.exists())
        with (library / 'dist/skills' / BRAND / 'SKILL.md').open('ab') as f:
            f.write(b'changed')
        blocked()
        shutil.copyfile(ROOT / 'dist/skills' / BRAND / 'SKILL.md',
                        library / 'dist/skills' / BRAND / 'SKILL.md')
        with (library / 'dist/quarantine-index.tsv').open('a', encoding='utf-8') as f:
            f.write(f'{BRAND}\tquarantine\toriginal\t-\t-\treview\n')
        blocked()

    def test_preview_and_check_do_not_write(self):
        self.invoke(DESIGN)
        self.invoke(DESIGN, '--check', code=1)
        self.assertFalse(self.target.parent.exists())

    def test_native_readback_existing_rules_and_references(self):
        rules = self.project / 'AGENTS.md'
        rules.write_bytes(b'local instructions')
        for name in (DESIGN, BRAND, 'prompt-engineering-expert'):
            self.invoke(name, '--apply')
            self.invoke(name, '--check')
            self.invoke(name, '--apply')
            self.assertTrue((self.target / name / 'SKILL.md').is_file())
        self.assertTrue((self.target / DESIGN / 'references/iteration-playbook.md').is_file())
        self.assertTrue((self.target / 'prompt-engineering-expert/references/templates/README.md').is_file())
        self.assertEqual(rules.read_bytes(), b'local instructions')

    def test_portable_install_and_check(self):
        for tool, folder in [('claude-code', '.claude'), ('cursor', '.cursor')]:
            self.invoke('financial-reporting', '--tool', tool, '--apply')
            self.invoke('financial-reporting', '--tool', tool, '--check')
            self.assertTrue((self.project / folder / 'skills/financial-reporting/SKILL.md').is_file())
        self.assertFalse((self.project / 'AGENTS.md').exists())

    def test_all_published_skills_in_each_layout(self):
        policy = json.loads((ROOT / 'manifests/distribution.json').read_text(encoding='utf-8'))
        for tool, folder in [('codex', '.agents'), ('claude-code', '.claude'), ('cursor', '.cursor')]:
            for name, spec in policy['skills'].items():
                self.invoke(name, '--tool', tool, '--apply')
                self.invoke(name, '--tool', tool, '--check')
                self.invoke(name, '--tool', tool, '--apply')
                path = self.project / folder / 'skills' / name
                self.assertEqual({p.relative_to(path).as_posix() for p in path.rglob('*') if p.is_file()}, set(spec['files']))

    def test_local_edit_is_not_replaced(self):
        self.invoke(BRAND, '--apply')
        file = self.target / BRAND / 'SKILL.md'
        file.write_bytes(b'local changes')
        self.invoke(BRAND, '--apply', code=2)
        self.assertEqual(file.read_bytes(), b'local changes')

    def test_unknown_and_bulk_requests_do_not_write(self):
        for name in ('--all', 'skill-router', '../unexpected'):
            self.invoke(name, '--apply', code=2)
        self.assertFalse(self.target.parent.exists())

    @unittest.skipIf(os.name == 'nt', 'Windows may require elevated symlink permissions')
    def test_linked_root_is_refused(self):
        (self.project / '.agents').symlink_to(self.home, target_is_directory=True)
        self.invoke(DESIGN, '--apply', code=2)
        self.assertFalse((self.home / 'skills').exists())

    def test_export_index_matches_disk_and_excludes_quarantine(self):
        index = json.loads((ROOT / 'dist/skills-index.json').read_text(encoding='utf-8'))
        names = {row['name'] for row in index['skills']}
        self.assertEqual(len(names), len(index['skills']))
        self.assertEqual(len(names), index['total_skills'])
        self.assertEqual(names, {p.parent.name for p in (ROOT / 'dist/skills').glob('*/SKILL.md')})
        with (ROOT / 'dist/quarantine-index.tsv').open(encoding='utf-8') as file:
            blocked = {row['name'] for row in csv.DictReader(file, delimiter='\t')}
        self.assertEqual(index['quarantined_skills'], len(blocked))
        self.assertFalse(names & blocked)
        for row in index['skills']:
            name = row['name']
            self.assertEqual(row['path'], f'dist/skills/{name}/')
            source = ROOT / 'sources' / row['source_slug'] / 'skills' / name / 'SKILL.md'
            export = ROOT / 'dist/skills' / name / 'SKILL.md'
            self.assertEqual(source.read_bytes(), export.read_bytes(), name)

if __name__ == '__main__':
    unittest.main()
