import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

from build import FIELD_MODELS, ROOT, creature_artwork


class WebTemplateTests(unittest.TestCase):
    def test_gameplay_shaders_in_release_preset(self):
        # The editor can load files that the exported resource list omits.
        preset = (ROOT / "export_presets.cfg").read_text()
        for file in (ROOT / "scripts").rglob("*.gdshader"):
            self.assertIn(f'"res://{file.relative_to(ROOT).as_posix()}"', preset)

    def test_release_template(self):
        preset = (ROOT / "export_presets.cfg").read_text()
        template = re.search(r'^custom_template/release="res://(.+)"$', preset, re.M)
        self.assertIsNotNone(template)
        with ZipFile(ROOT / template[1]) as archive:
            self.assertIsNone(archive.testzip())
            self.assertIn("godot.js", archive.namelist())
            self.assertEqual(archive.read("godot.wasm")[:4], b"\0asm")


class WebCreaturePackTests(unittest.TestCase):
    def test_same_creature_has_same_pack_in_different_checkouts(self):
        engine = shutil.which(os.environ.get("GODOT", "godot"))
        if not engine:
            self.skipTest("Requires Godot to pack a scene")
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            scratch = root / "packer"
            scratch.mkdir()
            archives = []
            for checkout in ("first", "second"):
                folder = root / checkout
                folder.mkdir()
                source = folder / "creature.tscn"
                source.write_text('[gd_scene format=3]\n[node name="Rig" type="Node3D"]\n')
                pack = folder / "creature.pck"
                jobs = folder / "jobs.json"
                jobs.write_text(json.dumps({str(pack): {"res://creature.scn": str(source)}}))
                subprocess.run([engine, "--headless", "--path", str(scratch), "--script",
                                str(ROOT / "tools/web/pack_models.gd"), "--", str(jobs)],
                               check=True, capture_output=True, timeout=30)
                archives.append(pack.read_bytes())
            self.assertTrue(archives[0])
            self.assertEqual(archives[0], archives[1])


class CreatureArtworkTests(unittest.TestCase):
    def test_field_shaders_ship_with_web_preset(self):
        preset = (ROOT / "export_presets.cfg").read_text()
        references = set()
        for path in (ROOT / "scripts").rglob("*.gd"):
            references.update(re.findall(r'res://assets/art/scavenge/[\w-]+\.gdshader\b', path.read_text()))
        for shader in (ROOT / "assets/art/scavenge").glob("*.gdshader"):
            references.update(re.findall(r'#include "(res://[^"]+\.gdshaderinc)"', shader.read_text()))
        self.assertTrue(references)
        for reference in sorted(references):
            with self.subTest(shader=reference):
                self.assertIn(json.dumps(reference), preset)

    def test_fixed_field_models_cover_runtime_references(self):
        references = set()
        for path in (ROOT / "scripts").rglob("*.gd"):
            references.update(re.findall(r'assets/art/scavenge/field/([\w-]+\.glb)', path.read_text()))
        self.assertEqual(FIELD_MODELS, references)

    def test_animated_creatures_only_ship_their_active_atlas(self):
        creature = {
            "animation": {"atlas": "attacks/creature.png"},
            "look": {"atlas": "unused-base.png"},
            "evolutions": [{"look": {"atlas": "unused-evolution.png"}}],
        }
        self.assertEqual(creature_artwork(creature), {"attacks/creature.png"})

    def test_nonanimated_creatures_keep_all_painted_forms(self):
        creature = {
            "look": {"atlas": "base.png"},
            "evolutions": [{"look": {"atlas": "evolution.png"}}, {"look": {"atlas": "base.png"}}],
        }
        self.assertEqual(creature_artwork(creature), {"base.png", "evolution.png"})
        self.assertEqual(creature_artwork({"look": {"body": "orb"}}), set())

    def test_shipped_creatures_include_every_rendered_animation(self):
        for path in (ROOT / "data/creatures").glob("*.json"):
            if path.name.startswith("_"):
                continue
            creature = json.loads(path.read_text())
            with self.subTest(creature=path.stem):
                self.assertTrue(creature_artwork(creature))
                if creature.get("animation"):
                    self.assertEqual(creature_artwork(creature), {creature["animation"]["atlas"]})


if __name__ == "__main__":
    unittest.main()
