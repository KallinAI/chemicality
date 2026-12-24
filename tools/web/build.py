#!/usr/bin/env python3
"""Export Chemicality and assemble the Cloudflare site. No credentials required."""
import argparse
import gzip
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
WEB = ROOT / "web"
EXPORT = ROOT / "export"
GAME = EXPORT / "web/chemicality"
SITE = EXPORT / "site"
CHUNK_SIZE = 16 * 1024 * 1024
# The lead, optional support and wild encounter each load a model pack on demand.
FIELD = ROOT / "assets/art/scavenge/field"
FIELD_MODELS = {"field-relay.glb", "cell-cache.glb", "medical-case.glb", "reactor-cell.glb",
                "weapon-press.glb", "ridge-pod.glb", "orange-chute.glb", "ridge-surveyor.glb", "flight-pilot.glb", "flight-arc.glb"}
PACKS = SITE / "chemicality/packs"
# Family -> pack file name. Exported inside the game pack for scripts/scavenge/wild_packs.gd.
WILD_MANIFEST = ROOT / "data/wild_packs.json"
# The same list as the last export got it, so --skip-export can check its packs are in the site.
WILD_RECORD = EXPORT / "wild-packs.json"


def godot(arguments, log, failure, timeout=None):
    command = [os.environ.get("GODOT", "godot"), "--headless"] + arguments
    result = subprocess.run(command, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
    (EXPORT / log).write_text(result.stdout)
    if result.returncode or "ERROR:" in result.stdout or "SCRIPT ERROR" in result.stdout:
        raise SystemExit(f"{failure} See export/{log}")


def creature_artwork(creature):
    atlas = creature.get("animation", {}).get("atlas")
    if atlas:
        return {atlas}
    looks = [creature.get("look", {})] + [form.get("look", {}) for form in creature.get("evolutions", [])]
    return {look["atlas"] for look in looks if look.get("atlas")}


def isolate_browser_saves():
    # IDBFS reconciles the entire /userfs mount when saving. Two tabs with the
    # same database could delete each other's files, even with distinct names.
    path = GAME / "index.js"
    script = path.read_text()
    marker = "IDBFS.indexedDB().open(name,IDBFS.DB_VERSION)"
    if script.count(marker) != 1:
        raise SystemExit("Godot IDBFS changed. Verify the save namespace before shipping.")
    path.write_text(script.replace(marker, 'IDBFS.indexedDB().open("vanillak.chemicality.v2:" + name,IDBFS.DB_VERSION)'))


def export_preset(bundle_wild=False):
    # JSON is loaded through FileAccess; PNGs through dynamic atlas names. Both
    # need explicit inclusion. Historical art/review videos never enter the game.
    artwork = {
        "title-creatures-v1.png", "biomes-v3.png", "props-v3.png",
        "expedition/elemental-cores-v1.png", "expedition/reactor-v1.png", "expedition/survey-ship-v1.png",
        "expedition/camp-valley.webp", "expedition/ridge-shelter.webp",
        "scavenge/night-sky-v1.png",
        "scavenge/expedition-sky.gdshader", "scavenge/grade.gdshaderinc", "scavenge/relay-signal.gdshader",
        "scavenge/field-creature.gdshader", "scavenge/wild-skin.gdshader", "scavenge/field-metal.gdshader", "scavenge/field-fabric.gdshader", "scavenge/flight-cloth.gdshader", "scavenge/armor-wear-v1.png",
        "scavenge/flight-finish.gdshader", "scavenge/arc-pistol-v3.png",
        "scavenge/mineral-drift.gdshader", "scavenge/habitat-growth.gdshader",
        "scavenge/growth-motion.gdshaderinc", "scavenge/habitat-veil.gdshader",
        "scavenge/mineral-growth-1-v1.png", "scavenge/mineral-growth-2-v1.png", "scavenge/survey-equipment-v1.png",
        "scavenge/armor-surface.gdshader", "scavenge/sediment.gdshader", "scavenge/crash-alloy.gdshader",
        "scavenge/vent-vapor.gdshader", "scavenge/native-surface.gdshader", "scavenge/bank-growth.gdshader", "scavenge/canyon.gdshader", "scavenge/ground-light.gdshader", "scavenge/charge-lane.gdshader", "scavenge/shardwing.gdshader",
        "scavenge/shield-impact.gdshader", "scavenge/carapace.gdshader", "scavenge/fps-crawler-v1.glb",
        "scavenge/fps-skitter-v1.glb", "scavenge/fps-brute-v1.glb", "scavenge/fps-titan-v1.glb",
    }
    # Mineral scenery is generated; obsolete vegetation and outcrop meshes stay as source art.
    artwork.update("scavenge/field/" + path.name for path in FIELD.iterdir()
                   if path.suffix == ".jpg" or path.name in FIELD_MODELS
                   or (bundle_wild and path.suffix == ".glb" and path.name.startswith("wild-")))
    for path in sorted((ROOT / "data/creatures").glob("*.json")):
        if path.name.startswith("_"):
            continue
        creature = json.loads(path.read_text())
        artwork.update(creature_artwork(creature))
    resources = ["res://icon.svg", "res://assets/audio/scavenge.res"]
    for folder in ["scripts", "scenes"]:
        resources += ["res://" + p.relative_to(ROOT).as_posix() for p in sorted((ROOT / folder).rglob("*")) if p.suffix in [".gd", ".tscn", ".gdshader"]]
    resources += ["res://assets/art/planet.gdshader"]
    resources += ["res://assets/art/" + name for name in sorted(artwork)]
    content = '''; Generated by tools/web/build.py from runtime scripts and creature data.
[preset.0]

name="Web"
platform="Web"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="resources"
export_files=PackedStringArray(RESOURCES)
include_filter="data/*.json, data/creatures/*.json"
exclude_filter="docs/*, tools/*, web/*"
export_path="export/web/chemicality/index.html"
script_export_mode=2

[preset.0.options]

custom_template/release="res://tools/web/godot/godot-4.7.2-web.zip"
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=false
html/custom_html_shell="res://web/game-shell.html"
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
'''
    (ROOT / "export_presets.cfg").write_text(content.replace("RESOURCES", ", ".join(json.dumps(p) for p in resources)))


def pack_wild_models():
    """Write one pack per wild creature model into the site. Returns {family: pack file name}."""
    packs = {}
    with tempfile.TemporaryDirectory() as scratch:
        jobs = {}
        for settings in sorted(FIELD.glob("wild-*.glb.import")):
            family = settings.name[len("wild-"):-len(".glb.import")]
            imported = re.search(r'^path="res://(.+)"$', settings.read_text(), re.M)[1]
            # Keep the imported resource paths so the compact scene mounts beside the game pack.
            jobs[f"{scratch}/{family}.pck"] = {"res://" + settings.relative_to(ROOT).as_posix(): str(settings),
                                              "res://" + imported: str(ROOT / imported)}
        Path(scratch, "jobs.json").write_text(json.dumps(jobs))
        # Run outside the project, so packing starts no game code.
        godot(["--path", scratch, "--script", str(Path(__file__).with_name("pack_models.gd")), "--", f"{scratch}/jobs.json"],
              "wild-packs.log", "Could not pack the wild creature models.", timeout=600)
        PACKS.mkdir(parents=True, exist_ok=True)
        for pack in map(Path, jobs):
            content = pack.read_bytes()
            # Named after its own content: the game checks each download against the name, and a
            # name whose content never changes can be cached for good. Earlier packs stay for open tabs.
            packs[pack.stem] = f"wild-{pack.stem}.{hashlib.sha256(content).hexdigest()[:12]}.pck"
            (PACKS / packs[pack.stem]).write_bytes(content)
    return packs


def export_game(bundle_wild):
    export = ["--path", str(ROOT), "--export-release", "Web", str(GAME / "index.html")]
    WILD_MANIFEST.unlink(missing_ok=True)
    WILD_RECORD.unlink(missing_ok=True)
    if bundle_wild:
        godot(export, "web-export.log", "Godot export failed.")
        return
    # The packer reads the imported scenes and strips the extra shadow geometry.
    godot(["--path", str(ROOT), "--import"], "web-import.log", "Godot import failed.")
    packs = pack_wild_models()
    WILD_MANIFEST.write_text(json.dumps(packs, indent=2) + "\n")
    try:
        godot(export, "web-export.log", "Godot export failed.")
    finally:
        WILD_MANIFEST.unlink()
    if pack_wild_models() != packs:
        raise SystemExit("The wild creature models changed during the export. Run the build again.")
    WILD_RECORD.write_text(json.dumps(packs, indent=2) + "\n")


def build(skip_export=False, bundle_wild=False, defense_export=None, export_only=False):
    if not skip_export:
        for helper in ["tools/art/portrait_bounds.py", "tools/performance_resources.py"]:
            subprocess.run([sys.executable, str(ROOT / helper), "--check"], cwd=ROOT, check=True)
    export_preset(bundle_wild)
    GAME.mkdir(parents=True, exist_ok=True)
    (EXPORT / ".gdignore").touch()
    if not skip_export:
        export_game(bundle_wild)
        isolate_browser_saves()
    if export_only:
        return
    if not defense_export:
        defense_export = ROOT.parent / "chain-reaction/export/web/chain-reaction"
    if not (defense_export / "index.html").exists():
        raise SystemExit("Build Chain Reaction first or supply --defense-export PATH. Use --export-only for a standalone Chemicality build.")
    SITE.mkdir(parents=True, exist_ok=True)
    for path in SITE.rglob("*.import"):
        path.unlink()
    (SITE / "assets").mkdir(exist_ok=True)
    for name in ["index.html", "privacy.html", "style.css", "404.html", "favicon.svg", "_headers", "_redirects"]:
        shutil.copyfile(WEB / name, SITE / name)
    if (WEB / "assets").exists():
        shutil.copytree(WEB / "assets", SITE / "assets", dirs_exist_ok=True)
    shutil.copytree(WEB / "auth", SITE / "auth", dirs_exist_ok=True)
    shutil.copyfile(ROOT / "assets/art/title-creatures-v1.png", SITE / "assets/chemicality-world.png")
    shutil.copyfile(ROOT / "docs/previews/grid-placement/deployed.png", SITE / "assets/chain-reaction.png")
    for creature_id in ["Na", "Cu", "Ne"]:
        creature = json.loads((ROOT / f"data/creatures/{creature_id}.json").read_text())
        shutil.copyfile(ROOT / "assets/art" / creature["animation"]["atlas"], SITE / f"assets/{creature_id}.png")
    (SITE / "robots.txt").write_text("User-agent: *\nAllow: /\nSitemap: https://vanillak.games/sitemap.xml\n")
    (SITE / "sitemap.xml").write_text('<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>https://vanillak.games/</loc></url><url><loc>https://vanillak.games/chemicality/</loc></url><url><loc>https://vanillak.games/chain-reaction/</loc></url></urlset>\n')

    # Preserve content-addressed downloads for clients already running earlier releases.
    manifest_file = EXPORT / "downloads.json"
    manifest = json.loads(manifest_file.read_text()) if manifest_file.exists() else {}
    for slug, folder in [("chemicality", GAME), ("chain-reaction", defense_export)]:
        package_game(slug, folder, manifest)
    manifest_file.write_text(json.dumps(manifest, indent=2) + "\n")
    wild = json.loads(WILD_RECORD.read_text()) if WILD_RECORD.exists() else {}
    if any(not (PACKS / name).exists() for name in wild.values()):
        raise SystemExit("The export's wild creature packs are missing from the site. Run the build without --skip-export.")
    print(f"Chemicality wild models: {len(wild)} packs")
    # The old HTML is replaced by a redirect; retain immutable assets for open tabs.
    (SITE / "towers/index.html").unlink(missing_ok=True)

    oversized = [str(p.relative_to(SITE)) for p in SITE.rglob("*") if p.is_file() and p.stat().st_size > 25 * 1024 * 1024]
    if oversized:
        raise SystemExit("Assets exceed Cloudflare's limit: " + ", ".join(oversized))
    print(f"Built VanillaK Games in {SITE}")


def package_game(slug, folder, manifest):
    html = (folder / "index.html").read_text()
    if f"game: '{slug}'" not in html or 'id="godot-config"' not in html:
        raise SystemExit(f"Wrong or outdated game shell for {slug} in {folder}.")
    for name in ["index.pck", "index.wasm", "index.js"]:
        if not (folder / name).is_file():
            raise SystemExit(f"Missing {name} for {slug}.")
    if f'vanillak.{slug}.v2:' not in (folder / "index.js").read_text():
        raise SystemExit(f"Unscoped browser storage in {slug}. Re-export the game first.")
    files = sorted(p for p in folder.iterdir() if p.suffix in [".js", ".pck", ".wasm"])
    digest = hashlib.sha256(html.encode())
    for path in files:
        digest.update(path.read_bytes())
    build_id = digest.hexdigest()[:16]
    prefix = f"/{slug}/builds/{build_id}"
    build_dir = SITE / prefix.lstrip("/")
    build_dir.mkdir(parents=True, exist_ok=True)
    chunks_dir = SITE / "towers/chunks"
    chunks_dir.mkdir(parents=True, exist_ok=True)
    download = 0
    for path in files:
        if path.suffix not in [".wasm", ".pck"]:
            shutil.copyfile(path, build_dir / path.name)
            continue
        content = path.read_bytes()
        encoded = gzip.compress(content, compresslevel=9, mtime=0)
        chunks = []
        for offset in range(0, len(encoded), CHUNK_SIZE):
            chunk = encoded[offset:offset + CHUNK_SIZE]
            chunk_name = hashlib.sha256(chunk).hexdigest() + ".bin"
            (chunks_dir / chunk_name).write_bytes(chunk)
            chunks.append("/towers/chunks/" + chunk_name)
        manifest[prefix + "/" + path.name] = {
            "chunks": chunks, "contentType": "application/wasm" if path.suffix == ".wasm" else "application/octet-stream",
            "encodedSize": len(encoded), "decodedSize": len(content), "digest": hashlib.sha256(encoded).hexdigest(),
        }
        download += len(encoded)
        print(f"{path.name}: {len(content)/1024**2:.1f} MiB → {len(encoded)/1024**2:.1f} MiB download, {len(chunks)} storage part(s)")
    config_match = re.search(r'(<script id="godot-config" type="application/json">)(.*?)(</script>)', html, re.S)
    config = json.loads(config_match[2])
    config["executable"] = "builds/" + build_id + "/index"
    config["mainPack"] = config["executable"] + ".pck"
    config["fileSizes"] = {"builds/" + build_id + "/" + key: value for key, value in config["fileSizes"].items()}
    config["fileHashes"] = {"builds/" + build_id + "/" + path.name: hashlib.sha256(path.read_bytes()).hexdigest()
                           for path in files if path.suffix in [".wasm", ".pck"]}
    html = html[:config_match.start(2)] + json.dumps(config) + html[config_match.end(2):]
    html = html.replace('src="index.js"', f'src="builds/{build_id}/index.js"')
    (SITE / slug / "index.html").write_text(html)
    print(f"{slug}: {build_id}, {download/1024**2:.1f} MiB")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--skip-export", action="store_true", help="Reuse the last Godot export when only assembling the website")
    parser.add_argument("--bundle-wild", action="store_true", help="Keep the wild creature models in the game pack instead of separate packs")
    parser.add_argument("--defense-export", type=Path, help="Chain Reaction's exported web directory")
    parser.add_argument("--export-only", action="store_true", help="Only export Chemicality")
    arguments = parser.parse_args()
    build(arguments.skip_export, arguments.bundle_wild, arguments.defense_export, arguments.export_only)
