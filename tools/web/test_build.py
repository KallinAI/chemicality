import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

from build import FIELD, ROOT, ROSTER, companion_families, game_resources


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

    def test_crossing_uses_only_game_art_and_run_data(self):
        preset = (ROOT / "export_presets.cfg").read_text()
        self.assertIn('custom_features=""', preset)
        self.assertIn('include_filter="data/scavenge.json, data/types.json, data/crossing_roster.json, data/wild_packs.json"', preset)
        for path in game_resources():
            if path.startswith("res://assets/art/"):
                self.assertTrue(path.startswith("res://assets/art/scavenge/"), path)
            self.assertNotIn("res://scripts/dev/", path)
        for path in (ROOT / "scripts").rglob("*.gd"):
            for model in re.findall(r'res://assets/art/scavenge/field/[\w-]+\.glb', path.read_text()):
                self.assertIn(json.dumps(model), preset)

    def test_only_the_crossing_is_in_the_game(self):
        resources = game_resources()
        screens = [p for p in resources if p.startswith("res://scripts/screens/")]
        self.assertEqual(screens, ["res://scripts/screens/scavenge.gd"])
        self.assertIn("res://scripts/stages/second_leg.gd", resources)
        self.assertIn("res://assets/art/scavenge/squad.png", resources)
        self.assertFalse(any(p.startswith("res://scripts/wilds/") for p in resources))
        self.assertNotIn("res://scripts/scavenge/expedition.gd", resources)
        config = json.loads((ROOT / "data/scavenge.json").read_text())
        self.assertFalse({"campaign_field", "campaign_missions", "region_rules", "relays"} & config.keys())

    def test_companion_models_match_the_roster(self):
        roster = json.loads(ROSTER.read_text())
        families = {creature["family"] for creature in roster.values()}
        self.assertEqual(len(families), 16)
        self.assertEqual(sorted(c["look"]["sprite"] for c in roster.values()), list(range(16)))
        self.assertEqual(companion_families(), sorted(families))
        for family in families:
            self.assertTrue((FIELD / f"wild-{family}.glb.import").is_file(), family)
        bundled = {f"res://assets/art/scavenge/field/wild-{name}.glb" for name in families}
        self.assertEqual(set(game_resources(True)) - set(game_resources()), bundled)
        self.assertFalse(any(path.endswith(".glb") and "/wild-" in path for path in game_resources()))


if __name__ == "__main__":
    unittest.main()
