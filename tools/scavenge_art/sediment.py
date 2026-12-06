"""Bake tileable relief masks for fractured bedding and sorted river gravel.

RG encodes prefiltered surface slopes. Blue distinguishes mineral fillings from joints.
The runtime material blends these with the painted albedo in world coordinates.
"""

from pathlib import Path

import numpy as np
from PIL import Image

DEST = Path(__file__).resolve().parents[2] / "assets/art/scavenge/field"
SIZE = 768
y, x = np.mgrid[:SIZE, :SIZE] / SIZE


def noise(u, v, cols, rows, seed):
    rng = np.random.default_rng(seed)
    points = rng.random((rows, cols))
    px, py = u * cols, v * rows
    ix, iy = np.floor(px).astype(int), np.floor(py).astype(int)
    fx, fy = px - ix, py - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = (
        points[iy % rows, ix % cols] * (1 - fx)
        + points[iy % rows, (ix + 1) % cols] * fx
    )
    b = (
        points[(iy + 1) % rows, ix % cols] * (1 - fx)
        + points[(iy + 1) % rows, (ix + 1) % cols] * fx
    )
    return a * (1 - fy) + b * fy


def cells(u, v, cols, rows, seed):
    rng = np.random.default_rng(seed)
    sites = rng.uniform(0.12, 0.88, (rows, cols, 2))
    ix, iy = np.floor(u * cols).astype(int), np.floor(v * rows).astype(int)
    fx, fy = u * cols - ix, v * rows - iy
    nearest = np.full_like(u, 10.0)
    second = nearest.copy()
    for dy in [-1, 0, 1]:
        for dx in [-1, 0, 1]:
            site = sites[(iy + dy) % rows, (ix + dx) % cols]
            d = np.hypot(dx + site[:, :, 0] - fx, dy + site[:, :, 1] - fy)
            second = np.minimum(second, np.maximum(nearest, d))
            nearest = np.minimum(nearest, d)
    return nearest, second - nearest


def write(name, relief, joints, mineral):
    # Filter in texture space before building mipmaps. Screen-space derivatives
    # of a sampled height map produced a visible two-pixel staircase on slopes.
    smooth = (
        4 * relief + sum(np.roll(relief, k, axis=a) for a in (0, 1) for k in (-1, 1))
    ) / 8
    dx = np.roll(smooth, -1, axis=1) - np.roll(smooth, 1, axis=1)
    dy = np.roll(smooth, -1, axis=0) - np.roll(smooth, 1, axis=0)
    mask = 0.5 + 0.48 * np.clip(mineral - joints, -1, 1)
    pixels = np.clip(
        np.stack([0.5 - 1.8 * dx, 0.5 - 1.8 * dy, mask], axis=-1) * 255, 0, 255
    ).astype("uint8")
    Image.fromarray(pixels).save(DEST / (name + ".jpg"), quality=93, subsampling=0)


def bake():
    fine = noise(x, y, 128, 128, 71)
    tilt = noise(x, y, 5, 5, 19)
    # Desiccation polygons, thermal joints, and isolated specks. Bake the
    # cellular searches once; each field surface costs one filtered texture fetch.
    bend = noise(x, y, 6, 6, 231)
    _, rims = cells(x + 0.021 * bend, y + 0.018 * bend, 7, 7, 219)
    _, fault = cells(x + 0.041 * bend + 0.012 * fine, y + 0.035 * bend, 5, 8, 224)
    rim = np.exp(-np.square(rims / 0.068))
    fault = np.exp(-np.square(fault / 0.050)) * np.clip((bend - 0.22) * 2.0, 0, 1)
    seeds = np.power(np.clip((noise(x, y, 65, 65, 227) - 0.65) / 0.35, 0, 1), 2)
    packed = np.stack([rim, fault, seeds], axis=-1)
    Image.fromarray((packed * 255).astype("uint8")).save(
        DEST / "province-deposits.jpg", quality=93, subsampling=0
    )
    # Periodic cloud cover, with a broad weather front and fine, stretched wisps.
    u = x + 0.17 * noise(x, y, 3, 3, 91)
    v = y + 0.15 * noise(x, y, 4, 2, 92)
    cloud = sum(
        w * noise(u, v, k, k + 2, 111 + k)
        for w, k in [(0.49, 5), (0.27, 11), (0.14, 23), (0.07, 47), (0.03, 96)]
    )
    drift = (
        noise(u + 0.18 * cloud, v, 11, 56, 107) * 0.58 + noise(u, v, 5, 18, 109) * 0.42
    )
    silver = np.clip(0.5 + 5.4 * (cloud - np.roll(cloud, 6, axis=1)), 0, 1)
    atlas = np.stack([cloud, silver, drift], axis=-1)
    Image.fromarray((atlas * 255).astype("uint8")).save(
        DEST / "high-clouds.jpg", quality=91, subsampling=0
    )
    grain, edge = cells(x + 0.009 * tilt, y + 0.013 * tilt, 22, 27, 47)
    wash = noise(x, y, 5, 4, 52)
    exposed = np.clip((wash - 0.29) * 2.8, 0, 1)
    flake = np.clip(edge * 8, 0, 1) * np.clip(1.24 - grain, 0, 1)
    sand = 0.5 + 0.5 * np.sin(
        2 * np.pi * (y * 19 + 0.85 * tilt + 0.18 * noise(x, y, 11, 4, 19))
    )
    write(
        "wash-relief",
        0.24 + 0.52 * flake * exposed + 0.12 * sand * (1 - exposed) + 0.14 * fine,
        (1 - np.clip(edge * 12, 0, 1)) * exposed * 0.85,
        exposed * flake * noise(x, y, 37, 33, 69),
    )


if __name__ == "__main__":
    bake()
