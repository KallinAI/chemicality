"""Sculpt canyon outcrops as offline implicit surfaces.

Regeneration requires NumPy, scikit-image and fast-simplification. The game loads
the decimated GLBs and uses their triangle surfaces directly for shot impacts.
"""

import math

import fast_simplification
import numpy as np
from scipy.ndimage import label
from skimage.measure import marching_cubes

from sculpt import Model


def ellipsoid(x, y, z, center, radii):
    a, b, c = radii
    return (
        np.sqrt(
            ((x - center[0]) / a) ** 2
            + ((y - center[1]) / b) ** 2
            + ((z - center[2]) / c) ** 2
        )
        - 1
    ) * min(radii)


def union(a, b, width):
    blend = np.maximum(width - np.abs(a - b), 0) / width
    return np.minimum(a, b) - blend * blend * width * 0.25


def formation(x, y, z, kind):
    dip = y + 0.14 * x + 0.08 * np.sin(x * 2.1 + z)
    weather = 0.040 * np.sin(4.5 * x + 0.61 * np.sin(y * 3.6)) * np.cos(z * 5.1 - y)
    rind = 0.026 * np.sin(dip * 26 + 0.85 * np.cos(z * 1.8)) + 0.033 * np.sin(
        dip * 11 + x * 0.42
    )
    if kind == "windstone":
        # The broad tilted crown bridges two thicker abutments. Wind has
        # breached the thin center, hollowing smaller pockets at different depths.
        body = ellipsoid(x, dip, z, (-0.05, 0.93, 0), (2.12, 1.30, 0.81))
        body = union(
            body, ellipsoid(x, dip, z, (-1.05, 0.32, -0.03), (1.14, 1.1, 0.93)), 0.25
        )
        for cx, cy, cz, rx, ry, rz in [
            (-0.28, 0.72, -0.06, 0.73, 0.49, 1.23),
            (0.66, 1.39, -0.18, 0.55, 0.31, 1.1),
            (-1.17, 1.14, -0.56, 0.41, 0.38, 0.47),
            (-0.53, 1.66, -0.41, 0.31, 0.23, 0.44),
            (1.35, 0.73, -0.43, 0.37, 0.34, 0.60),
            (0.81, 0.37, -0.67, 0.28, 0.21, 0.32),
            (-1.57, 0.44, -0.44, 0.29, 0.22, 0.44),
            (1.22, 1.59, -0.12, 0.24, 0.18, 0.72),
        ]:
            body = -union(-body, ellipsoid(x, dip, z, (cx, cy, cz), (rx, ry, rz)), 0.14)
    elif kind == "schist":
        body = ellipsoid(x, dip, z, (-0.1, 0.14, 0), (2.0, 0.68, 0.94))
        for i in range(8):
            cx = -1.56 + 0.44 * i
            slope = 0.46 + 0.10 * math.sin(i * 2.2)
            # Thick basal roots splinter into long tilted blades of layered schist.
            dx = x - cx - slope * y
            h = (
                0.72
                + 0.45 * (0.5 + 0.5 * math.sin(i * 1.3))
                + 0.32 * (1 - abs(i - 3.5) / 3.5)
            )
            slab = ellipsoid(
                dx,
                y,
                z,
                (0, 0.58, 0.12 * math.sin(i)),
                (0.27, h, 0.62 + 0.19 * math.cos(i)),
            )
            body = union(body, slab, 0.10)
    else:
        body = ellipsoid(x, dip, z, (-0.15, 0.16, 0), (2.09, 0.83, 0.94))
        for cx, cy, cz, rx, ry, rz in [
            (-1.32, 0.57, -0.02, 0.84, 0.82, 0.78),
            (-0.29, 0.66, 0.12, 1.02, 1.01, 0.88),
            (0.82, 0.58, -0.20, 0.87, 0.91, 0.69),
            (1.56, 0.17, 0.12, 0.60, 0.55, 0.54),
            (-0.64, 1.46, 0.18, 0.74, 0.61, 0.59),
            (0.39, 1.27, 0.10, 0.72, 0.91, 0.65),
        ]:
            body = union(body, ellipsoid(x, dip, z, (cx, cy, cz), (rx, ry, rz)), 0.11)
        # Shrink along narrow cooling joints that cut across multiple pillows.
        body += 0.10 * np.exp(-(((x - 0.30 * z + 0.07 * np.sin(3 * y)) / 0.09) ** 2))
    return body + weather + rind


def sculpt(kind):
    spacing = 0.049
    bounds = np.array([-2.85, -1.24, -1.39])
    x, y, z = np.meshgrid(
        *(np.arange(a, b, spacing) for a, b in zip(bounds, [3.2, 3.05, 1.48])),
        indexing="ij",
    )
    field = formation(x, y, z, kind)
    pieces, _ = label(field <= 0)
    main_piece = np.bincount(pieces.ravel())[1:].argmax() + 1
    field[(pieces != 0) & (pieces != main_piece)] = spacing
    verts, faces, _, _ = marching_cubes(field, level=0, spacing=(spacing,) * 3)
    verts, faces = fast_simplification.simplify(
        verts + bounds, faces, target_count=4400
    )
    eps = 0.006
    offsets = np.eye(3) * eps
    grad = np.stack(
        [
            formation(*(verts + d).T, kind) - formation(*(verts - d).T, kind)
            for d in offsets
        ],
        axis=1,
    )
    grad /= np.maximum(np.linalg.norm(grad, axis=1, keepdims=True), 1.0e-8)
    normals = np.cross(
        verts[faces[:, 1]] - verts[faces[:, 0]], verts[faces[:, 2]] - verts[faces[:, 0]]
    )
    if np.sum(normals * grad[faces[:, 0]]) < 0:
        faces = faces[:, ::-1]
    model = Model()
    model.surface(verts, faces, "ffffff")
    # Bake contact occlusion in porous pockets that the short shadow map cannot resolve.
    cavity = np.zeros(len(verts))
    for distance, weight in [(0.10, 0.24), (0.28, 0.26), (0.57, 0.20)]:
        clearance = formation(*(verts + grad * distance).T, kind)
        cavity += weight * np.clip(1 - clearance / distance, 0, 1)
    colors = model.parts["Body"]["matte"][0][2]
    colors[:, :3] = np.clip(0.96 - cavity, 0.36, 0.99)[:, None]
    model.save("outcrop-" + kind)


if __name__ == "__main__":
    for kind in ["windstone", "schist", "pillow"]:
        sculpt(kind)
