#!/usr/bin/env python3
"""Fetch the unmodified CC0 ground scan; verify bytes before replacing each file."""

import hashlib
import json
from pathlib import Path
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parents[2]
DESTINATION = ROOT / "assets/art/scavenge/field"
SOURCE = "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/gravelly_sand/"
MAPS = (
    ("ground-gravel-diffuse.jpg", "gravelly_sand_diff_1k.jpg", "16b7593a26ce1bd43f1d95e61dc25f05", 1062525, "sRGB albedo"),
    ("ground-gravel-normal.jpg", "gravelly_sand_nor_gl_1k.jpg", "92053a3e135c938def2dc974c76e3763", 1387739, "linear OpenGL normal"),
    ("ground-gravel-roughness.jpg", "gravelly_sand_rough_1k.jpg", "1152ab34b85ec42a5d4d6c8ed2c1100b", 419895, "linear roughness"),
)


def main():
    DESTINATION.mkdir(parents=True, exist_ok=True)
    files = []
    for destination, source, checksum, size, interpretation in MAPS:
        url = SOURCE + source
        request = Request(url, headers={"User-Agent": "TowersGroundAssetFetcher/1.0"})
        with urlopen(request, timeout=60) as response:
            data = response.read()
        actual = hashlib.md5(data).hexdigest()
        if len(data) != size or actual != checksum:
            raise ValueError(f"Source verification failed for {source}: {len(data)} bytes, {actual}")
        (DESTINATION / destination).write_bytes(data)
        files.append({"path": destination, "url": url, "md5": checksum, "bytes": size, "interpretation": interpretation})
        print(f"Verified {destination}: {size:,} bytes")
    provenance = {
        "asset": "Gravelly Sand",
        "author": "Dario Barresi",
        "source": "https://polyhaven.com/a/gravelly_sand",
        "metadata": "https://api.polyhaven.com/files/gravelly_sand",
        "license": "CC0-1.0",
        "license_url": "https://polyhaven.com/license",
        "tile_width_meters": 2.5,
        "resolution": "1k",
        "modifications": "None. Original downloads preserved byte-for-byte; Godot handles runtime texture compression.",
        "files": files,
    }
    (DESTINATION / "ground-gravel.source.json").write_text(json.dumps(provenance, indent=2) + "\n")


if __name__ == "__main__":
    main()
