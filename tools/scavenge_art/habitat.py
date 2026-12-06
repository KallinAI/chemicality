"""Build rooted canyon colonies, in metres."""

import math
import random

import numpy as np

from sculpt import Model, TAU


def blade(model, origin, angle, length, rise, breadth, curl, colors):
    """A folded lance leaf with a raised midrib and two rolled margins."""
    along = np.array([math.cos(angle), 0, math.sin(angle)])
    cross = np.array([-along[2], 0, along[0]])
    up = np.array([0, 1, 0])
    stations = []
    for j in range(8):
        t = j / 7
        arch = math.sin(math.pi * t)
        width = breadth * (0.025 + math.sin(math.pi * t**0.82) ** 0.77)
        center = (
            origin
            + along * length * t**1.38
            + up * (rise * t + curl * arch)
            + cross * arch * t * length * 0.12
        )
        stations.append(
            [
                center + cross * (u * width) + up * (v * width)
                for u, v in [
                    (-1, 0.18),
                    (-0.64, 0.03),
                    (0, 0.42),
                    (0.60, 0.0),
                    (1, 0.15),
                    (0.58, -0.10),
                    (0, 0.10),
                    (-0.64, -0.08),
                ]
            ]
        )
    for i, color in enumerate(colors):
        points = [p for station in stations for p in (station[i], station[(i + 1) % 8])]
        faces = [(j, j + 1, j + 3) for j in range(0, 14, 2)] + [
            (j, j + 3, j + 2) for j in range(0, 14, 2)
        ]
        model.surface(points, faces, color)


def colony(kind):
    rng = random.Random(kind)
    model = Model()
    if kind == "agave":
        colors = [
            "968159",
            "557262",
            "94a78a",
            "cbb784",
            "8d815b",
            "38574e",
            "435e50",
            "665f46",
        ]
        for j in range(19):
            t = j / 19
            blade(
                model,
                np.array([0.0, -0.035, 0.0]),
                j * 2.40,
                0.55 * (1 - t) + 0.09,
                0.16 + t * 0.54,
                0.088 - t * 0.028,
                0.055,
                colors,
            )
        for i in range(3):
            x, z = rng.uniform(-0.14, 0.14), rng.uniform(-0.14, 0.14)
            h = 0.78 + 0.16 * i
            model.bar((0, 0, 0), (x, h, z), 0.012, "826948", sides=6)
            for j in range(4):
                a = j * 2.4 + i
                at = (
                    x + math.cos(a) * 0.035,
                    h - 0.12 + j * 0.04,
                    z + math.sin(a) * 0.035,
                )
                model.orb(
                    at,
                    (0.035, 0.049, 0.027),
                    "c78343" if j % 2 else "ae6846",
                    sides=8,
                    rings=5,
                )
    elif kind == "sedge":
        colors = [
            "a6ac78",
            "62897a",
            "b4b789",
            "9b986f",
            "557768",
            "395f5b",
            "486b5a",
            "736f55",
        ]
        for j in range(31):
            a = j * 2.4
            p = np.array([rng.uniform(-0.19, 0.19), -0.035, rng.uniform(-0.16, 0.16)])
            blade(
                model,
                p,
                a,
                rng.uniform(0.12, 0.59),
                rng.uniform(0.22, 0.86),
                rng.uniform(0.021, 0.057),
                0.14,
                colors,
            )
        for j in range(7):
            a = j * 2.4
            x, z = 0.23 * math.cos(a), 0.23 * math.sin(a)
            h = rng.uniform(0.63, 1.15)
            model.sweep(
                [
                    (x * 0.37, 0, z * 0.39, 0.014, 0.014),
                    (x * 0.59, h * 0.70, z * 0.60, 0.012, 0.012),
                    (x, h, z, 0.008, 0.008),
                ],
                "827b4d",
                sides=6,
            )
            model.sweep(
                [
                    (x * 0.9, h - 0.15, z * 0.9, 0.016, 0.019),
                    (x * 0.96, h - 0.05, z * 0.96, 0.029, 0.03),
                    (x + 0.018, h + 0.085, z, 0.015, 0.012),
                    (x + 0.024, h + 0.13, z, 0.003, 0.004),
                ],
                "b99559",
                sides=8,
                bands=["8a6a47", "b59861", "d1b27e"],
            )
    else:
        # Thick scalelike mineral shelves bud from a common dark holdfast.
        for j in range(7):
            a = j * 2.40
            radial = np.array([math.cos(a), 0, math.sin(a)])
            cross = np.array([-radial[2], 0, radial[0]])
            extent = rng.uniform(0.20, 0.37)
            root = radial * 0.09 + [0, 0.01 + 0.027 * j, 0]
            stations = []
            for frac, lift in [
                (0.11, -0.046),
                (0.64, 0.015),
                (0.94, 0.059),
                (1, 0.078),
                (0.93, 0.090),
                (0.66, 0.103),
                (0.26, 0.116),
                (0.02, 0.119),
            ]:
                ring = []
                for i in range(32):
                    theta = -TAU * i / 32
                    scallop = (
                        1
                        + 0.037 * math.cos(5 * theta + 0.6 * j)
                        + 0.025 * math.cos(8 * theta)
                    )
                    u = math.cos(theta) * frac * extent * scallop
                    v = math.sin(theta) * frac * extent * 0.79 * scallop
                    up = lift + (
                        0.27 * u
                        + 0.07 * frac * frac
                        + 0.016 * frac * math.cos(theta * 5 + 0.6 * j)
                    )
                    ring.append(
                        root + radial * (extent * 0.66 + u) + cross * v + [0, up, 0]
                    )
                stations.append(ring)
            model.loft(
                stations,
                "768878",
                bands=[
                    "685e50",
                    "a18d6b",
                    "b7a27a",
                    "b9b38a",
                    "899d83",
                    "677c6e",
                    "5c7169",
                ],
            )
            model.bar(
                root - [0, 0.11, 0],
                root + radial * extent * 0.66 + [0, 0.047, 0],
                0.051,
                "6e7460",
                sides=9,
            )
    model.save("bank-" + kind)


def shingles():
    rng = random.Random(862)
    m = Model()
    for i in range(13):
        x, z = rng.uniform(-0.66, 0.66), rng.uniform(-0.32, 0.32)
        width = rng.uniform(0.07, 0.26)
        depth = width * rng.uniform(0.46, 0.78)
        spin = rng.uniform(0, TAU)
        outline = []
        for j in range(10):
            a = j * TAU / 10
            r = rng.uniform(0.79, 1.08)
            u, v = math.cos(a) * r * width, math.sin(a) * r * depth
            outline.append(
                (
                    u * math.cos(spin) - v * math.sin(spin),
                    v * math.cos(spin) + u * math.sin(spin),
                )
            )
        rings = []
        for t, scale in [(-0.25, 0.78), (0.17, 1), (0.34, 0.89), (0.60, 0.79)]:
            rings.append(
                [
                    (x + dx * scale, t * width + dx * 0.18 + dz * 0.09, z + dz * scale)
                    for dx, dz in reversed(outline)
                ]
            )
        m.loft(rings, "877867", bands=["5c5952", "ad997e", "927e6b"])
    m.save("bank-shingle")


if __name__ == "__main__":
    for kind in ["agave", "sedge", "bracket"]:
        colony(kind)
    shingles()
