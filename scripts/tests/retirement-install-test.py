#!/usr/bin/env python3
# Version-Timestamp: 2026-12-30 15:19:32 AST
"""Exercise real installers against an isolated, deliberately stale archive."""
import functools
import hashlib
import json
import http.server
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile
import threading
import unittest
import zipfile

ROOT = Path(__file__).resolve().parents[2]
POWERSHELL = os.environ.get('INSTALLER_RUNTIME') == 'powershell'

class QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

class RetirementInstallTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.base = Path(self.tmp.name)
        self.archive = self.base / 'fixture'
        dist = self.archive / 'dist'
        for name in ['safe-skill', 'graphify', 'architecture']:
            folder = dist / 'skills' / name
            folder.mkdir(parents=True)
            (folder / 'SKILL.md').write_text('fixture ' + name)
        manifest = self.archive / 'manifests/distribution.json'
        manifest.parent.mkdir()
        manifest.write_text(json.dumps({'skills': {name: {'files': {
            'SKILL.md': hashlib.sha256(('fixture ' + name).encode()).hexdigest()}}
            for name in ['safe-skill', 'graphify', 'architecture']}}))
        (dist / 'bundles').mkdir()
        (dist / 'bundles/mixed.txt').write_text('safe-skill\ngraphify\narchitecture\n')
        (dist / 'skills-index.tsv').write_text(
            'name\tcategory\tsource_slug\tsource_label\ttrust_level\treview_status\trisk_flags\tbundles\tdescription\n' +
            ''.join(f'{n}\tExample\tfixture-source\tFixture\timported\treviewed\tnone\tmixed\tFixture\n'
                    for n in ['safe-skill', 'graphify', 'architecture']))
        (dist / 'quarantine-index.tsv').write_text('name\tstatus\tsource_slug\toriginal_path\tquarantine_path\treason\n')
        (dist / 'retirement-index.tsv').write_text(
            'name\tsource_slug\ttools\tstatus\treason\n'
            'graphify\tfixture-source\t*\tquarantine\tRejected global installer\n'
            'architecture\tfixture-source\tclaude-code\tretired\tClaude replacement\n')
        self.project = self.base / 'project'
        self.project.mkdir()
        self.server = http.server.ThreadingHTTPServer(('127.0.0.1', 0),
            functools.partial(QuietHandler, directory=str(self.base)))
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)

    def run_install(self, *args, tool='codex'):
        if POWERSHELL:
            package = self.base / 'fixture.zip'
            with zipfile.ZipFile(package, 'w') as z:
                for f in self.archive.rglob('*'):
                    if f.is_file(): z.write(f, f.relative_to(self.base))
            mapping = {'--all':'-All', '--bundle':'-Bundle', '--category':'-Category',
                       '--update':'-Update', '--force':'-Force', '--dry-run':'-DryRun'}
            converted = []
            for arg in args:
                if arg in mapping: converted.append(mapping[arg])
                elif arg.startswith('--'): raise ValueError(arg)
                else: converted.append(arg)
            if args and not args[0].startswith('--'): converted.insert(0, '-Skill')
            cmd = ['pwsh', '-NoProfile', '-File', str(ROOT / 'install.ps1'), '-Scope', 'project'] + (['-Tool', tool] if tool else []) + converted
        else:
            package = self.base / 'fixture.tar.gz'
            with tarfile.open(package, 'w:gz') as tar: tar.add(self.archive, arcname='fixture')
            cmd = ['bash', str(ROOT / 'install.sh'), '--scope', 'project'] + (['--tool', tool] if tool else []) + list(args)
        env = dict(os.environ, TARBALL_URL=f'http://127.0.0.1:{self.server.server_port}/{package.name}', TEMP=str(self.base))
        return subprocess.run(cmd, cwd=self.project, env=env, capture_output=True, text=True)

    def test_no_selection_does_not_install_everything(self):
        result = self.run_install()
        self.assertNotEqual(0, result.returncode)
        self.assertFalse((self.project / 'skills').exists())

    def test_empty_category_does_not_fall_back_to_all(self):
        result = self.run_install('--category', 'Missing')
        self.assertNotEqual(0, result.returncode)
        self.assertFalse((self.project / 'skills').exists())

    def test_explicit_retired_skill_fails_even_when_stale_export_exists(self):
        result = self.run_install('graphify')
        self.assertNotEqual(0, result.returncode)
        self.assertFalse((self.project / 'skills/graphify').exists())

    def test_aggregate_selection_filters_retirements(self):
        for args in [('--all',), ('--bundle', 'mixed'), ('--category', 'Example'), ('--all', '--update')]:
            with self.subTest(args=args):
                result = self.run_install(*args)
                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                self.assertTrue((self.project / 'skills/safe-skill/SKILL.md').exists())
                self.assertTrue((self.project / 'skills/architecture/SKILL.md').exists())
                self.assertFalse((self.project / 'skills/graphify').exists())
                self.assertNotIn('graphify', (self.project / 'AGENTS.md').read_text())

    def test_claude_retirement_does_not_block_codex(self):
        rejected = self.run_install('architecture', tool='claude-code')
        self.assertNotEqual(0, rejected.returncode)
        allowed = self.run_install('architecture')
        self.assertEqual(0, allowed.returncode, allowed.stdout + allowed.stderr)
        self.assertTrue((self.project / 'skills/architecture/SKILL.md').exists())

    def test_claude_bulk_skips_scoped_retirement(self):
        result = self.run_install('--all', tool='claude-code')
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertTrue((self.project / '.claude/skills/safe-skill/SKILL.md').exists())
        self.assertFalse((self.project / '.claude/skills/architecture').exists())

    def test_update_preserves_existing_blocked_copy(self):
        dest = self.project / 'skills/graphify'
        dest.mkdir(parents=True)
        (dest / 'SKILL.md').write_text('owner content')
        result = self.run_install('--all', '--update')
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertEqual('owner content', (dest / 'SKILL.md').read_text())

    def test_missing_retirement_policy_fails_closed(self):
        (self.archive / 'dist/retirement-index.tsv').unlink()
        result = self.run_install('safe-skill')
        self.assertNotEqual(0, result.returncode)
        self.assertFalse((self.project / 'skills').exists())

    def test_empty_policy_and_empty_tool_list_fail_closed(self):
        policy = self.archive / 'dist/retirement-index.tsv'
        header = 'name\tsource_slug\ttools\tstatus\treason\n'
        for content in [header, header + 'graphify\tfixture-source\t\tquarantine\tReason\n']:
            policy.write_text(content)
            self.assertNotEqual(0, self.run_install('graphify').returncode)
            self.assertFalse((self.project / 'skills').exists())

    def test_historical_claude_standalone_names_cannot_return_from_stale_export(self):
        policy = self.archive / 'dist/retirement-index.tsv'
        for name in ['grill-me', 'security-audit', 'business-model-canvas']:
            dest = self.archive / 'dist/skills' / name
            dest.mkdir(); (dest / 'SKILL.md').write_text('stale copy')
            with policy.open('a') as f: f.write(f'{name}\t*\tclaude-code\tretired\tHistorical standalone duplicate\n')
        result = self.run_install('--all', tool='claude-code')
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        for name in ['grill-me', 'security-audit', 'business-model-canvas']:
            self.assertFalse((self.project / '.claude/skills' / name).exists())

    def test_malformed_policy_fails_closed(self):
        (self.archive / 'dist/retirement-index.tsv').write_text('broken policy')
        self.assertNotEqual(0, self.run_install('safe-skill').returncode)
        self.assertFalse((self.project / 'skills').exists())

    def test_different_publisher_is_not_banned_by_name(self):
        p = self.archive / 'dist/skills-index.tsv'
        p.write_text(p.read_text().replace('graphify\tExample\tfixture-source', 'graphify\tExample\tanother-source'))
        result = self.run_install('graphify')
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertTrue((self.project / 'skills/graphify/SKILL.md').exists())

    def test_explicit_force_or_update_cannot_overwrite_retired_copy(self):
        dest = self.project / 'skills/graphify'
        dest.mkdir(parents=True)
        (dest / 'SKILL.md').write_text('owner content')
        for flag in ['--force', '--update']:
            result = self.run_install('graphify', flag)
            self.assertNotEqual(0, result.returncode)
            self.assertEqual('owner content', (dest / 'SKILL.md').read_text())

    def test_failed_bundle_and_empty_category_never_expand_to_all(self):
        for args in [('--bundle', 'missing', '--all'), ('--category', 'Missing', '--all')]:
            self.assertNotEqual(0, self.run_install(*args).returncode)
            self.assertFalse((self.project / 'skills').exists())

    def test_mixed_destinations_are_preflighted_before_writes(self):
        (self.project / '.claude').mkdir()
        (self.project / '.codex').mkdir()
        result = self.run_install('architecture', tool=None)
        self.assertNotEqual(0, result.returncode)
        self.assertFalse((self.project / 'skills').exists())
        self.assertFalse((self.project / '.claude/skills').exists())

    def test_mixed_destinations_receive_individual_plans(self):
        (self.project / '.claude').mkdir()
        (self.project / '.codex').mkdir()
        result = self.run_install('--all', tool=None)
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertTrue((self.project / 'skills/architecture/SKILL.md').exists())
        self.assertFalse((self.project / '.claude/skills/architecture').exists())

    def test_dry_run_does_not_mutate_destinations(self):
        self.assertEqual(0, self.run_install('--all', '--dry-run').returncode)
        self.assertFalse((self.project / 'skills').exists())

    def test_modified_skill_survives_refresh(self):
        target = self.project / 'skills/safe-skill'
        target.mkdir(parents=True)
        (target / 'SKILL.md').write_text('owner copy')
        self.run_install('safe-skill', '--force')
        self.assertEqual((target / 'SKILL.md').read_text(), 'owner copy')

    def test_stale_quarantine_or_unindexed_export_fails(self):
        with (self.archive / 'dist/quarantine-index.tsv').open('a') as f:
            f.write('safe-skill\tquarantine\tfixture-source\t-\t-\tReview\n')
        self.assertNotEqual(0, self.run_install('safe-skill').returncode)
        dest = self.archive / 'dist/skills/stale'
        dest.mkdir()
        (dest / 'SKILL.md').write_text('unindexed')
        self.assertNotEqual(0, self.run_install('stale').returncode)
        self.assertFalse((self.project / 'skills').exists())

    @unittest.skipIf(os.name == 'nt', 'Symlink privileges vary')
    def test_linked_parent_does_not_redirect_install(self):
        (self.project / '.claude').symlink_to(self.base, target_is_directory=True)
        self.assertNotEqual(0, self.run_install('safe-skill', tool='claude-code').returncode)
        self.assertFalse((self.base / 'skills').exists())

    def test_tampered_and_unexpected_payloads_fail(self):
        folder = self.archive / 'dist/skills/safe-skill'
        extra = folder / 'unexpected.sh'
        extra.write_text('unexpected')
        self.assertNotEqual(0, self.run_install('safe-skill').returncode)
        extra.unlink()
        (folder / 'SKILL.md').write_text('changed')
        self.assertNotEqual(0, self.run_install('safe-skill').returncode)
        self.assertFalse((self.project / 'skills').exists())

    def test_invalid_name_cannot_escape_target(self):
        result = self.run_install('../bundles')
        self.assertNotEqual(0, result.returncode)
        self.assertFalse((self.project / 'bundles').exists())

if __name__ == '__main__':
    unittest.main()
