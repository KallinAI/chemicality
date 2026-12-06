"""Extract each species' pigments from the opaque pixels of its adult-independent base portrait (Pillow, NumPy)."""

import json
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def hexcolor(rgb):
    return "#" + "".join(f"{int(c):02x}" for c in np.clip(rgb, 0, 255))


def colors(model):
    look = model["look"]
    form = model["evolutions"][0]["look"] if model.get("evolutions") else {}
    look = {**look, **form}
    image = Image.open(ROOT / "assets/art" / look["atlas"]).convert("RGBA")
    cols, rows = look.get("atlas_columns", 4), look.get("atlas_rows", 2)
    # The original evolution sheets are uniformly 5 x 4.
    if look["atlas"].startswith("evolution-"):
        cols, rows = 5, 4
    w, h = image.width / cols, image.height / rows
    col, row = look["sprite"] % cols, look["sprite"] // cols
    crop = np.asarray(image.crop(tuple(map(round, [w * col, h * row, w * (col + 1), h * (row + 1)]))))
    pixels = crop[crop[:, :, 3] > 225, :3].astype(float)
    luminance = pixels @ np.array([0.26, 0.59, 0.15])

    def swatch(lo, hi):
        a, b = np.percentile(luminance, [lo, hi])
        return np.median(pixels[(luminance >= a) & (luminance <= b)], axis=0)

    base = swatch(36, 57)
    light = swatch(82, 94)
    sat = pixels.max(axis=1) - pixels.min(axis=1)
    bright = pixels[(sat >= np.percentile(sat, 80)) & (luminance >= np.percentile(luminance, 52))]
    accent = np.median(bright, axis=0) if len(bright) else light
    if np.linalg.norm(accent - base) < 55 and look.get("attack_color"):
        accent = np.asarray(list(bytes.fromhex(look["attack_color"].strip("#"))))
    return [hexcolor(base * 1.06 + 7), hexcolor(light * 0.80 + 49), hexcolor(accent * 0.95 + 14)]


if __name__ == "__main__":
    species = [json.loads(p.read_text()) for p in sorted((ROOT / "data/creatures").glob("[A-Z]*.json"))]
    result = {s["id"]: colors(s) for s in species}
    result.update(
        {
            "Og": ["#362b63", "#ae9cca", "#dd94ea"],
            "Cf": ["#414754", "#c5c4ac", "#d7ee71"],
            "Cn": ["#577286", "#c6d6d4", "#72e1d2"],
            "Ts": ["#3e735e", "#b88957", "#b8db67"],
            "Fr": ["#784333", "#f09349", "#f46732"],
            "Tc": ["#47534e", "#c5c5a0", "#d6ed6b"],
        }
    )
    lines = [f'  "{key}": {json.dumps(value)}' for key, value in result.items()]
    (ROOT / "data/field_pigments.json").write_text("{\n" + ",\n".join(lines) + "\n}\n")
