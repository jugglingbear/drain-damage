"""Verify production routing and reject missing publication inputs."""

import re
import shutil
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tools import build_magazine_site as site


class PublicSiteTests(unittest.TestCase):
    """Keep local preview paths and unpublished issue links out of the release site."""

    def test_landing_routes_and_comic_preview(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / 'marketing/landing-page'
            source.mkdir(parents=True)
            for name in site.LANDING_FILES:
                if name.endswith('.pdf'):
                    continue
                target = source / name
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(site.ROOT / 'marketing/landing-page' / name, target)
            rules, sources = site.sewer_siege.inventory(site.ROOT)
            audio = (*site.WIDOW_AUDIO.values(), *site.MAIN_AUDIO.values(), *sources.values())
            for name in (*site.sewer_siege.INPUTS, *audio):
                (root / name).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(site.ROOT / name, root / name)
            preview = 'comic/issue-01/drain-damage-issue-01-preview.pdf'
            (source / preview).write_bytes(b'%PDF-1.7\nFixture publication bytes')
            (source / 'comic/issue-01/private-notes.txt').write_text('Not approved for publication')
            (source / 'labs/flushfiend/private.blend').write_bytes(b'Private model')
            (root / 'dist').mkdir()
            (root / 'dist/index.html').write_text('<a href="https://example.test/game.zip">Download</a>')
            (root / 'dist/private.zip').write_bytes(b'not public site content')
            output = root / 'builds/site'
            with patch.object(site, 'ROOT', root):
                site.assemble_landings(output)
            script = (output / 'landing.js').read_text()
            self.assertIn("magazine: 'magazine/'", script)
            self.assertIn("labs: 'labs/'", script)
            desk = (output / 'index.html').read_text()
            self.assertIn('href="storybook/storybook.html"', desk)
            self.assertIn('href="labs/"', desk)
            self.assertIn('href="flushfiend/"', (output / 'labs/index.html').read_text())
            self.assertIn('href="hallowed-widow/"', (output / 'labs/index.html').read_text())
            below = output / 'labs/below-ground'
            self.assertIn('href="below-ground/"', (output / 'labs/index.html').read_text())
            for name in site.MAIN_AUDIO:
                self.assertEqual((below / f'audio/{name}.wav').read_bytes()[:4], b'RIFF')
            for room in ('pump', 'junction', 'vault'):
                self.assertEqual((below / f'models/{room}.glb').read_bytes()[:4], b'glTF')
            siege = output / 'labs/sewer-siege'
            self.assertIn('href="sewer-siege/"', (output / 'labs/index.html').read_text())
            for path, _ in rules['cues'].values():
                self.assertEqual((siege / path).read_bytes()[:4], b'RIFF')
            for name in site.sewer_siege.MODELS:
                self.assertEqual((siege / 'models' / f'{name}.glb').read_bytes()[:4], b'glTF')
            widow = output / 'labs/hallowed-widow'
            self.assertEqual((widow / 'widow.glb').read_bytes()[:4], b'glTF')
            self.assertEqual(len(list((widow / 'audio').iterdir())), 11)
            for cue, name in site.WIDOW_AUDIO.items():
                self.assertEqual((widow / 'audio' / f'{cue}.wav').read_bytes(), (site.ROOT / name).read_bytes())
            for model in ('rigged', 'fractured'):
                self.assertEqual((output / f'labs/flushfiend/flushfiend-{model}.glb').read_bytes()[:4], b'glTF')
            lab = output / 'labs/flushfiend'
            self.assertEqual((lab / 'plunger.glb').read_bytes()[:4], b'glTF')
            self.assertEqual((lab / 'game.js').read_text().count("loadAsync('./plunger.glb')"), 1)
            self.assertFalse((output / 'labs/flushfiend/private.blend').exists())
            self.assertIn("game: 'dist/'", script)
            self.assertNotIn('../', script)
            self.assertNotIn('Interactive preview', (output / 'index.html').read_text())
            self.assertIn('href="issue-01/"', (output / 'comic/index.html').read_text())
            directory_index = (output / 'comic/issue-01/index.html').read_text()
            self.assertEqual(directory_index, (source / 'comic/issue-01/index.html').read_text())
            # Compare the download route independently of the preview's cache revision.
            directory_index = re.sub(r'\?rev=\d+(?=")', '', directory_index)
            self.assertIn('href="drain-damage-issue-01-preview.pdf" download', directory_index)
            self.assertIn('Partial work-in-progress preview', directory_index)
            self.assertEqual((source / preview).read_bytes(), (output / preview).read_bytes())
            self.assertFalse((output / 'comic/issue-01/private-notes.txt').exists())
            (source / preview).write_bytes(b'version https://git-lfs.github.com/spec/v1\n')
            with patch.object(site, 'ROOT', root), self.assertRaisesRegex(ValueError, 'Unresolved publication'):
                site.assemble_landings(output)
            self.assertEqual((source / 'comic/issue-01-cover-v5.png').read_bytes(),
                             (output / 'comic/issue-01-cover-v5.png').read_bytes())
            self.assertFalse((output / 'dist/private.zip').exists())
            self.assertTrue((output / 'dist/index.html').exists())

    def test_source_directory_cannot_be_replaced(self) -> None:
        for path in (site.ROOT, site.ROOT / 'storybook', site.ROOT.parent):
            with self.assertRaises(ValueError):
                site.build_site(path)
