"""Sculpt the field geology and canopy species. Coordinates are metres, Y up."""

import math
import random

import numpy as np

from sculpt import Model, TAU


def tube(model, stations, pigment, sides=10, **options):
    model.sweep(
        [(*point, radius, radius * aspect) for point, radius, aspect in stations],
        pigment,
        sides=sides,
        **options,
    )


def salt(m, rng):
    # Intergrown halite hopper crystals. Their square, recessed staircases expose
    # nested rims and the shadowed floor of each evaporation cavity.
    for i in range(12):
        a = i * 2.40
        size = 0.88 if i == 0 else rng.uniform(0.27, 0.62)
        x, z = math.cos(a) * 0.38 * math.sqrt(i), math.sin(a) * 0.29 * math.sqrt(i)
        spin = a * 0.16
        footprint = [
            (1, 0.84),
            (0.85, 1),
            (-0.86, 1),
            (-1, 0.82),
            (-1, -0.86),
            (-0.85, -1),
            (0.86, -1),
            (1, -0.83),
        ]
        rings = []
        for radius, y in [
            (0.84, -0.28),
            (0.95, 0.12),
            (1, 0.51),
            (0.98, 0.58),
            (0.80, 0.60),
            (0.78, 0.48),
            (0.62, 0.48),
            (0.60, 0.39),
            (0.42, 0.39),
            (0.40, 0.30),
            (0.10, 0.29),
        ]:
            ring = []
            for u, v in reversed(footprint):
                dx = size * radius * (u * math.cos(spin) - v * math.sin(spin))
                dz = size * radius * (v * math.cos(spin) + u * math.sin(spin))
                ring.append((x + dx, size * y + dx * 0.16 + dz * 0.09, z + dz))
            rings.append(ring)
        m.loft(
            rings,
            "c4bba7",
            flat=True,
            bands=[
                "8a8579",
                "bdb6a4",
                "e1d7bc",
                "e6e0cd",
                "989589",
                "d7cfb9",
                "9a9a8e",
                "c5c4ae",
                "909889",
                "c1c3ad",
            ],
        )


def silicon(m, rng):
    for i in range(10):
        a = i * 2.40
        k = 1 if i == 0 else rng.uniform(0.33, 0.78)
        h = 3.2 * k
        x, z = math.cos(a) * 0.37 * math.sqrt(i), math.sin(a) * 0.31 * math.sqrt(i)
        dx, dz = 0.68 * math.cos(a) * k, 0.68 * math.sin(a) * k
        rad = 0.47 * k
        rings = []
        for y, s in [
            (-0.3, 0.7),
            (0.06, 1),
            (0.67, 0.98),
            (0.80, 1.01),
            (0.82, 0.99),
            (0.87, 0.95),
            (1, 0.055),
        ]:
            rings.append(
                [
                    (
                        x + dx * y + math.cos(a - j * TAU / 6) * rad * s,
                        h * y + 0.06 * k * math.cos(j * TAU / 6),
                        z + dz * y + math.sin(a - j * TAU / 6) * rad * s,
                    )
                    for j in range(6)
                ]
            )
        m.loft(
            rings,
            "708898",
            flat=True,
            bands=["393e52", "61788a", "8196a2", "8d9896", "78909d", "aac0c1"],
        )


def graphite(m, rng):
    # A tilted book of foliated carbon, split into irregular parallel leaves.
    for j in range(14):
        x = (j - 6.5) * 0.16
        z = rng.uniform(-0.17, 0.17)
        h = 0.73 + 1.55 * (1 - abs(j - 6.5) / 8) + rng.uniform(-0.22, 0.22)
        depth = 0.49 + 0.23 * rng.random()
        rings = []
        for t, w in [
            (-0.2, 1.1),
            (0.24, 1.0),
            (0.60, 0.88),
            (0.70, 0.91),
            (0.72, 0.82),
            (0.94, 0.52),
            (1, 0.33),
        ]:
            ring = []
            for u, v in [
                (1, 0.73),
                (1, -0.61),
                (0.57, -1),
                (-0.81, -0.97),
                (-1, -0.38),
                (-0.89, 0.80),
                (-0.44, 1),
                (0.63, 0.96),
            ]:
                ring.append(
                    (
                        x + t * h * 0.63 + u * 0.118 * w,
                        h * t + v * t * 0.25,
                        z + v * depth * w + 0.12 * t * t,
                    )
                )
            rings.append(ring)
        m.loft(
            rings,
            "465057",
            flat=True,
            bands=["3b4248", "49545b", "697279", "899197", "4e585d", "778086"],
        )


def mangrove(m, rng):
    for j in range(8):
        a = j * TAU / 8 + rng.uniform(-0.16, 0.16)
        x, z = math.cos(a), math.sin(a)
        tube(
            m,
            [
                ((x * 1.12, -0.45, z * 1.12), 0.115, 0.86),
                ((x * 0.94, 0.25, z * 0.94), 0.13, 0.78),
                ((x * 0.80, 0.86, z * 0.80), 0.14, 0.74),
                ((x * 0.38, 1.31, z * 0.38), 0.19, 0.75),
                ((0.06, 1.51, 0.04), 0.22, 0.85),
            ],
            "5a5647",
            8,
        )
    tube(
        m,
        [
            ((0.02, 0.48, 0), 0.32, 0.89),
            ((0.08, 1.62, 0), 0.34, 0.78),
            ((-0.13, 2.23, 0.09), 0.22, 0.88),
            ((-0.23, 2.85, 0.14), 0.12, 0.82),
        ],
        "595747",
    )
    for j in range(7):
        a = j * 2.4
        reach = rng.uniform(0.93, 1.60)
        radial = np.array([math.cos(a), 0, math.sin(a)])
        across = np.array([-radial[2], 0, radial[0]])
        origin = np.array([-0.07, 1.62 + 0.13 * j, 0.08])
        shoulder = origin + radial * reach * 0.62 + [0, 0.49, 0]
        for fork in [-1, 1]:
            tip = (
                origin
                + radial * reach
                + across * fork * 0.32
                + [0, rng.uniform(0.65, 1.06), 0]
            )
            tube(
                m,
                [(origin, 0.16, 0.86), (shoulder, 0.105, 0.88), (tip, 0.029, 0.80)],
                "5a5847",
                8,
            )
            # Flat sprays of keeled lance leaves. Each crown has open gaps between branches.
            for n in range(17):
                v = n * 2.4 + a
                d = np.array([math.cos(v), 0, math.sin(v)])
                side = np.array([-d[2], 0, d[0]])
                root = tip + d * (0.06 + 0.12 * (n % 3)) + [0, 0.06 * (n % 4), 0]
                length = rng.uniform(0.37, 0.78)
                width = length * 0.27
                mid = root + d * length * 0.5 + [0, 0.10, 0]
                points = [
                    root,
                    mid - side * width,
                    mid + [0, 0.062, 0],
                    mid + side * width,
                    root + d * length + [0, -0.105, 0],
                ]
                tris = [(0, 2, 1), (1, 2, 4), (0, 3, 2), (2, 3, 4)]
                # One face above and one below each blade share its silhouette.
                m.surface(
                    points, tris, rng.choice(["6c8669", "748d71", "506e5b", "8c9a70"])
                )
                m.surface(points, [tuple(reversed(t)) for t in tris], "576e59")


def neon(m, rng):
    for j in range(5):
        a = j * 2.4
        scale = 1.0 if j == 0 else rng.uniform(0.35, 0.73)
        h = 3.15 * scale
        x, z = math.cos(a) * 0.62 * math.sqrt(j), math.sin(a) * 0.54 * math.sqrt(j)
        tube(
            m,
            [
                ((x, -0.32, z), 0.26 * scale, 1),
                ((x + 0.13, 0.35 * h, z - 0.07), 0.14 * scale, 0.8),
                ((x - 0.18, 0.70 * h, z + 0.06), 0.10 * scale, 0.87),
                ((x - 0.27, h, z + 0.04), 0.20 * scale, 1),
            ],
            "615978",
            12,
        )
        rings = []
        for radius, lift in [
            (0.10, -0.26),
            (0.54, -0.16),
            (0.94, -0.08),
            (1, 0.005),
            (0.96, 0.065),
            (0.63, 0.20),
            (0.28, 0.26),
            (0.024, 0.265),
        ]:
            ring = []
            for i in range(32):
                u = -TAU * i / 32
                r = (
                    radius
                    * scale
                    * (1 + 0.09 * math.cos(5 * u + a) + 0.042 * math.sin(3 * u))
                )
                ring.append(
                    (
                        x - 0.27 + math.cos(u) * r,
                        h + scale * lift + 0.061 * radius * scale * math.sin(5 * u + a),
                        z + 0.04 + math.sin(u) * r * 0.83,
                    )
                )
            rings.append(ring)
        m.loft(
            rings,
            "655f8a",
            bands=[
                "776785",
                "97859a",
                "77c9c3",
                "b6ddd2",
                "827c9b",
                "546487",
                "666e91",
            ],
        )
        for i in range(18):
            u = TAU * i / 18
            end = rings[2][round(-i * 32 / 18) % 32]
            m.bar(
                (
                    x - 0.27 + 0.14 * scale * math.cos(u),
                    h - 0.24 * scale,
                    z + 0.04 + 0.14 * scale * math.sin(u),
                ),
                end,
                0.012 * scale,
                "9ad4cc",
                sides=5,
                finish="signal",
            )


def vent(m, rng):
    for j in range(6):
        a = j * 2.4
        h = 2.72 if j == 0 else rng.uniform(0.60, 1.72)
        x, z = math.cos(a) * 0.49 * math.sqrt(j), math.sin(a) * 0.48 * math.sqrt(j)
        radius = 0.26 + 0.11 * h
        rings = []
        for y, r in [
            (-0.30, 1.35),
            (0.04, 1.19),
            (0.19, 0.92),
            (0.48, 0.64),
            (0.72, 0.71),
            (0.91, 0.53),
            (0.99, 0.59),
            (1.0, 0.45),
            (0.92, 0.39),
            (0.69, 0.32),
            (0.66, 0.06),
        ]:
            ring = []
            for n in range(17):
                u = -TAU * n / 17
                w = (
                    radius
                    * r
                    * (1 + 0.15 * math.sin(5 * u + a) + 0.12 * math.sin(3 * u + y * 2))
                )
                ring.append(
                    (
                        x + math.cos(u) * w + y * 0.12,
                        h * y + r * 0.064 * math.sin(3 * u + a),
                        z + math.sin(u) * w,
                    )
                )
            rings.append(ring)
        m.loft(
            rings,
            "53554d",
            bands=[
                "4c4e49",
                "42443e",
                "565448",
                "4d4c42",
                "67614a",
                "948453",
                "b7a563",
                "6b6540",
                "68814b",
                "94b759",
            ],
        )
        for n in range(3):
            i = (n * 5 + j) % 17
            line = [rings[k][i] for k in [2, 3, 4, 5]]
            for a0, b0 in zip(line, line[1:]):
                m.bar(a0, b0, 0.014, "c2d786", sides=5, finish="signal")


if __name__ == "__main__":
    for name, build in [
        ("halite", salt),
        ("prism", silicon),
        ("graphite", graphite),
        ("mangrove", mangrove),
        ("veilcap", neon),
        ("fumarole", vent),
    ]:
        for variant in range(2):
            model = Model()
            build(model, random.Random(name + str(variant)))
            model.save("region-%s-%s" % (name, variant))
