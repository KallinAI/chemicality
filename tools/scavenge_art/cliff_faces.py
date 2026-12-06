"""Grade CC0 rock scans into the field palette and pack their normal and cavity maps.

Usage: python cliff_faces.py CACHE_DIR. Source JPEGs are cached outside the project.
Poly Haven source IDs, artists and license are recorded in the scavenge art README.
"""

import argparse
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image

FIELD = Path(__file__).resolve().parents[2] / "assets/art/scavenge/field"
# Target midtones keep the exposed face and the surrounding habitat in the same light.
FACES = [
    ("sandstone", "copper-sandstone", "cliff_side", (166, 111, 83)),
    ("limestone", "fossil-limestone", "marble_cliff_04", (172, 160, 136)),
    ("schist", "folded-schist", "marble_cliff_06", (114, 106, 123)),
    ("basalt", "marsh-basalt", "rock_face_04", (97, 104, 91)),
]


def source(cache, asset, channel):
    path = cache / f"{asset}-{channel}.jpg"
    if not path.exists():
        url = f"https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/{asset}/{asset}_{channel}_1k.jpg"
        subprocess.run(
            ["curl", "-fsSL", "--retry", "2", url, "-o", str(path)], check=True
        )
    return np.asarray(Image.open(path).convert("RGB"), dtype=np.float32) / 255


def write(name, data):
    image = Image.fromarray(np.uint8(np.clip(data, 0, 1) * 255 + 0.5))
    image.save(FIELD / (name + ".jpg"), quality=90, subsampling=0, optimize=True)


def bake(cache):
    cache.mkdir(parents=True, exist_ok=True)
    for stone, field_rock, asset, palette in FACES:
        albedo = source(cache, asset, "diff")
        normal = source(cache, asset, "nor_dx")
        ao = source(cache, asset, "ao")[:, :, 0]
        middle = np.median(albedo, axis=(0, 1))
        local = albedo / middle
        value = local @ [0.30, 0.58, 0.12]
        pigment = np.array(palette) / 255 * np.power(value[:, :, None], 0.85)
        pigment *= (
            np.clip(local / np.maximum(0.015, value[:, :, None]), 0.65, 1.55) ** 0.54
        )
        write("cliff-" + stone, pigment)
        # In Godot the vertical projection runs down the cliff (DirectX green).
        # Store signed slopes for lighting and keep measured cavity depth in blue.
        slopes = (normal[:, :, :2] * 2 - 1) / np.maximum(0.49, normal[:, :, 2:] * 2 - 1)
        write(field_rock + "-relief", np.dstack((0.5 + slopes * 0.40, ao)))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path)
    bake(parser.parse_args().cache)
