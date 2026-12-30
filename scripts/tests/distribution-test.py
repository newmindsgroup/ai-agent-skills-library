# Version-Timestamp: 2026-12-30 15:10:00 AST
import csv, hashlib, json, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
def read(path):
    return json.loads((ROOT / path).read_text(encoding='utf-8'))

class Distribution(unittest.TestCase):
    def test_export_is_pinned_and_disjoint_from_review_only(self):
        published = {p.name for p in (ROOT/'dist/skills').iterdir() if p.is_dir()}
        self.assertNotIn('skill-router', published)
        policy = read('manifests/distribution.json')['skills']
        self.assertEqual(published, set(policy))
        self.assertTrue({'financial-reporting','vendor-negotiation-prep','business-model-designer','cold-email'} <= published)
        with (ROOT/'archive/inventory.tsv').open(encoding='utf-8') as f:
            archived = [row['path'] for row in csv.DictReader(f, delimiter='\t')]
        all_paths = {p.parent.relative_to(ROOT).as_posix() for p in ROOT.glob('sources/*/skills/*/SKILL.md')}
        kept = {'sources/original/skills/'+name for name in published}
        self.assertEqual(all_paths-kept, set(archived))
        self.assertEqual(len(archived),len(set(archived)))
        for name, rule in policy.items():
            directory = ROOT/'dist/skills'/name
            self.assertTrue(rule['tags'])
            self.assertFalse(any(p.is_symlink() for p in directory.rglob('*')))
            for file in directory.rglob('*.md'):
                text = file.read_text(encoding='utf-8')
                self.assertNotIn('/Users/', text, name)
                self.assertNotIn('curl -fsSL', text, name)
            self.assertEqual({p.relative_to(directory).as_posix():hashlib.sha256(p.read_bytes().replace(b'\r\n',b'\n')).hexdigest()
                for p in directory.rglob('*') if p.is_file()}, rule['files'])
            self.assertTrue(all(x.endswith('.md') or x.startswith('LICENSE') for x in rule['files']))

    def test_marketplace_only_exposes_approved_packages_once(self):
        seen = set()
        packs = {p['name']: set(p['skills']) for p in read('manifests/starter-packs.json')['packs']}
        codex = read('.agents/plugins/marketplace.json')['plugins']
        self.assertEqual(sorted(packs), sorted(p['name'] for p in codex))
        self.assertEqual(sorted(packs), sorted(p['name'] for p in read('.claude-plugin/marketplace.json')['plugins']))
        self.assertEqual(sorted(packs), sorted(p.name for p in (ROOT/'dist/plugins').iterdir() if p.is_dir()))
        for p in codex:
            self.assertEqual(p['source'], {'source':'local', 'path':'./dist/plugins/'+p['name']})
        for plugin in read('.claude-plugin/marketplace.json')['plugins']:
            self.assertTrue(plugin.get('source','').startswith('./dist/plugins/'))
            path = ROOT/plugin['source']
            self.assertEqual(path, ROOT/'dist/plugins'/plugin['name'])
            self.assertEqual(packs[plugin['name']], {s.name for s in (path/'skills').iterdir()})
            self.assertEqual({x.name for x in path.iterdir()}, {'.claude-plugin','.codex-plugin','skills'})
            for app in ('claude','codex'):
                meta = path/f'.{app}-plugin'
                self.assertEqual([p.name for p in meta.iterdir()], ['plugin.json'])
                self.assertFalse(set(read(meta/'plugin.json')) - {'name','version','description','author','skills'})
            self.assertEqual(plugin['name'],read(path/'.claude-plugin/plugin.json')['name'])
            self.assertEqual(plugin['name'],read(path/'.codex-plugin/plugin.json')['name'])
            for skill in (path/'skills').iterdir():
                self.assertNotIn(skill.name,seen)
                seen.add(skill.name)
                original = ROOT/'dist/skills'/skill.name
                def tree(folder):
                    return {str(f.relative_to(folder)):f.read_bytes() for f in folder.rglob('*') if f.is_file()}
                self.assertEqual(tree(original),tree(skill))
        self.assertEqual(seen,set(read('manifests/distribution.json')['skills']))

if __name__=='__main__': unittest.main()
