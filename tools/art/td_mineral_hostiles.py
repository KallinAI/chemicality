"""Bake distance-driven TD mineral locomotion; Python 3 + Pillow, no runtime meshes.

Run python3 tools/art/td_mineral_hostiles.py with an imported project and Godot on PATH.
A real graphics context is needed for the field rigs. Linux CI can use xvfb-run -a.
"""

import hashlib
import json
import math
import os
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "assets/art/expedition/td-mineral-hostiles-v1.png"
KINDS = ("crawler", "skitter", "brute", "titan", "warden", "behemoth", "colossus")
CELL, BODY, FRAMES = 56, 48, 12
TURN_FRAMES = FRAMES // 2
DIRECTIONS = 8


def capture_rows(folder, kind):
    views = []
    for view in range(DIRECTIONS):
        frames = []
        for frame in range(FRAMES):
            with Image.open(folder / f"{kind}-{view:02d}-{frame:02d}.png") as image:
                bounds = image.getchannel("A").getbbox()
                assert bounds and min(bounds[:2]) > 0 and max(bounds[2:]) < image.width, (kind, view, frame)
                frames.append(image.copy())
        views.append(frames)
    # Preserve the same pivot and scale across all directions of one rig, including its turns.
    center = views[0][0].width // 2
    extent = max(abs(px - center) for frames in views for pose in frames for px in pose.getbbox())
    half = math.ceil(extent * CELL / BODY)
    box = (center - half, center - half, center + half, center + half)
    for frames in views:
        row = []
        for pose in frames:
            small = pose.crop(box).resize((CELL, CELL), Image.Resampling.LANCZOS)
            # Restore the fine rim lighting lost when the field camera shrinks to lane scale.
            rgb = small.convert("RGB").filter(ImageFilter.UnsharpMask(radius=.95, percent=70, threshold=5))
            rgb.putalpha(small.getchannel("A"))
            row.append(rgb)
        yield row


def pack(folder):
    # Two directions per row keep the atlas below 2048 px on both axes.
    atlas = Image.new("RGBA", (CELL * (FRAMES + TURN_FRAMES), CELL * DIRECTIONS * len(KINDS) // 2))
    report = []
    for index, kind in enumerate(KINDS):
        strip = Image.new("RGBA", (atlas.width, CELL * DIRECTIONS // 2))
        for view, frames in enumerate(capture_rows(folder, kind)):
            # Diagonals only appear during brief corner transitions. Sample every other pose.
            poses = frames[::2] if view % 2 else frames
            first = FRAMES if view % 2 else 0
            for frame, image in enumerate(poses):
                strip.paste(image, ((first + frame) * CELL, view // 2 * CELL))
        # One palette per entire gait prevents frame-to-frame color shifts at battle scale.
        alpha = strip.getchannel("A").point(lambda a: round(a / 17) * 17)
        strip = strip.convert("RGB").quantize(128, dither=Image.Dither.NONE).convert("RGB")
        strip.putalpha(alpha)
        hashes = set()
        for y in range(0, strip.height, CELL):
            for x in range(0, strip.width, CELL):
                image = strip.crop((x, y, x + CELL, y + CELL))
                bounds = image.getbbox()
                assert bounds and all(3 <= v <= CELL - 3 for v in bounds), (kind, x, y, bounds)
                hashes.add(hashlib.sha256(image.tobytes()).digest())
        assert len(hashes) == (FRAMES + TURN_FRAMES) * DIRECTIONS // 2, f"{kind}: repeated poses"
        atlas.paste(strip, (0, index * strip.height))
        report.append({"kind": kind, "unique_poses": len(hashes)})
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(OUTPUT, optimize=True)
    print(json.dumps({"atlas": str(OUTPUT.relative_to(ROOT)), "size": atlas.size,
                      "bytes": OUTPUT.stat().st_size, "sha256": hashlib.sha256(OUTPUT.read_bytes()).hexdigest(),
                      "species": report}, indent=2))


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as temp:
        subprocess.run([os.environ.get("GODOT", "godot"), "--path", str(ROOT), "--rendering-method", "gl_compatibility",
                        "--resolution", "256x256", "--audio-driver", "Dummy", "--disable-vsync",
                        "--quit-after", "1200", "--script", "res://tools/art/td_field_bake.gd",
                        "--", temp, str(FRAMES)], check=True)
        pack(Path(temp))
