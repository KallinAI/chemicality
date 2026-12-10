"""Sculpt articulated silhouettes for the field bestiary. Front is -Z. Pigment slots are set per species in Godot."""

import math
from sculpt import Model, TAU

HIDE, BELLY, CREST, SHADE, EYE, LIGHT, GLOW = range(7)


def spine(m, sections, pigment=HIDE, **kw):
    # Round organic contours between the sculpted cross sections. Keep the
    # authored endpoints, pigment boundaries and deliberately faceted crystals.
    if 3 <= len(sections) <= 10 and not kw.get("flat"):
        rounded = []
        for i, (a, b) in enumerate(zip(sections, sections[1:])):
            prev = sections[max(0, i - 1)]
            after = sections[min(len(sections) - 1, i + 2)]
            midpoint = []
            for j in range(5):
                value = (a[j] + b[j]) / 2 + (a[j] + b[j] - prev[j] - after[j]) / 16
                midpoint.append(max(min(a[j], b[j]), min(max(a[j], b[j]), value)))
            rounded.extend((a, midpoint))
        sections = rounded + [sections[-1]]
        if "bands" in kw:
            kw["bands"] = [shade for shade in kw["bands"] for _ in range(2)]
    m.sweep(sections, pigment, **kw)


def face(m, x, y, z, radius, snout=0):
    for side in [-1, 1]:
        m.orb((side * x, y, z), (radius * 0.75, radius * 0.76, radius * 0.91), SHADE)
        m.orb((side * (x + 0.009), y + 0.002, z - 0.016), (radius * 0.74, radius * 0.70, radius * 0.90), 7)
        m.orb((side * (x + 0.017), y + 0.004, z - 0.036), (radius * 0.62, radius * 0.61, radius * 0.68), EYE)
        m.orb(
            (side * (x + radius * 0.51), y + radius * 0.32, z - radius * 0.87),
            (radius * 0.21,) * 3,
            LIGHT,
            sides=10,
            rings=7,
        )
        spine(
            m,
            [
                (side * (x - 0.018), y + radius * 0.42, z - radius * 0.72, 0.015, 0.017),
                (side * (x + 0.023), y + radius * 0.68, z - radius * 0.13, 0.024, 0.025),
                (side * (x + 0.013), y + radius * 0.43, z + radius * 0.77, 0.012, 0.017),
            ],
            HIDE,
            sides=8,
        )
    if snout:
        m.orb((0, y - 0.062, z - snout), (0.069, 0.044, 0.042), SHADE)


def ears(m, x, y, z, height, lean=0.14):
    for side in [-1, 1]:

        def sec(a, b, c, w, d):
            return (a * side, b, c, w, d)

        profile = [
            sec(x, y, z, 0.11, 0.083),
            sec(x + 0.03, y + 0.11, z + 0.018, 0.132, 0.081),
            sec(x + lean * 0.66, y + height * 0.70, z + 0.058, 0.082, 0.050),
            sec(x + lean, y + height, z + 0.095, 0.009, 0.012),
        ]
        spine(m, profile)
        spine(
            m,
            [
                sec(x + 0.023, y + 0.067, z - 0.056, 0.062, 0.025),
                sec(x + 0.051, y + 0.13, z - 0.056, 0.083, 0.016),
                sec(x + lean * 0.85, y + height * 0.85, z + 0.03, 0.012, 0.012),
            ],
            CREST,
            sides=10,
        )


def feet(m, pairs, width, hip, length, hoof=False):
    for row in range(pairs):
        z = -length / 2 + row * length / max(pairs - 1, 1)
        for s in [-1, 1]:
            x = s * width
            m.joint("Leg%s%s" % ("L" if s < 0 else "R", row), (x, hip, z))
            spine(
                m,
                [
                    (x, hip + 0.05, z, 0.105, 0.12),
                    (x * 1.07, hip * 0.73, z + 0.056, 0.105, 0.126),
                    (x * 1.1, hip * 0.39, z + 0.09, 0.065, 0.065),
                    (x * 1.15, 0.087, z + 0.011, 0.05, 0.059),
                ],
                bands=[HIDE, HIDE, SHADE],
            )
            m.orb((x * 1.15, 0.065, z - 0.043), (0.082, 0.062, 0.128), SHADE if hoof else BELLY)
    m.group = "Body"


def antlers(m, x, y, z, ram=False):
    for s in [-1, 1]:
        if ram:
            path = []
            for i in range(21):
                t = i / 20
                a = t * math.pi * 1.73
                path.append(
                    (
                        s * (x + 0.095 + 0.078 * t),
                        y + 0.03 + math.cos(a) * (0.20 - 0.10 * t),
                        z + math.sin(a) * (0.235 - 0.12 * t),
                        0.081 * (1 - 0.94 * t),
                        0.076 * (1 - 0.94 * t),
                    )
                )
            spine(m, path, BELLY, sides=10, bands=[CREST if i % 4 == 0 else BELLY for i in range(20)])
        else:
            for tier in range(2):
                at = x + 0.09 + tier * 0.06
                spine(
                    m,
                    [
                        (s * at, y + 0.15 + tier * 0.12, z + 0.043 + tier * 0.10, 0.035, 0.034),
                        (s * (at + 0.075), y + 0.28 + tier * 0.12, z - 0.019 + tier * 0.10, 0.023, 0.023),
                        (s * (at + 0.082), y + 0.37 + tier * 0.12, z - 0.063 + tier * 0.10, 0.005, 0.006),
                    ],
                    GLOW,
                    sides=8,
                )
            spine(
                m,
                [
                    (s * x, y, z, 0.064, 0.061),
                    (s * (x + 0.09), y + 0.18, z + 0.05, 0.047, 0.042),
                    (s * (x + 0.18), y + 0.35, z + 0.17, 0.034, 0.032),
                    (s * (x + 0.22), y + 0.51, z + 0.23, 0.007, 0.006),
                ],
                BELLY,
                sides=10,
            )


def mammal(kind):
    m = Model()
    tall = kind in ["stag", "ram"]
    long = kind == "ferret"
    hip = 0.58 if tall else 0.34
    head = 0.88 if tall else (0.48 if long else 0.58)
    zhead = -0.38 if long else -0.255
    width = 0.245 if kind == "ram" else 0.181 if long else 0.215
    spine(
        m,
        [
            (0, hip - 0.007, -0.36, 0.07, 0.10),
            (0, hip + 0.04, -0.24, width, 0.21),
            (0, hip + 0.015, -0.02, width * 1.06, 0.23),
            (0, hip + 0.018, 0.245, width, 0.218),
            (0, hip + 0.02, 0.39, width * 0.71, 0.14),
            (0, hip + 0.008, 0.45, 0.06, 0.065),
        ],
    )
    spine(
        m,
        [
            (0, hip - 0.035, -0.23, 0.147, 0.143),
            (0, head - 0.055, zhead, 0.18, 0.16),
            (0, head + 0.043, zhead, 0.158, 0.12),
        ],
        BELLY,
    )
    m.joint("Head", (0, head - 0.09, zhead))
    spine(
        m,
        [
            (0, head - 0.038, zhead - 0.325, 0.056, 0.040),
            (0, head - 0.017, zhead - 0.25, 0.127, 0.094),
            (0, head + 0.019, zhead - 0.14, 0.197, 0.164),
            (0, head + 0.044, zhead - 0.005, 0.204, 0.175),
            (0, head + 0.055, zhead + 0.12, 0.117, 0.105),
        ],
    )
    face(m, 0.143, head + 0.068, zhead - 0.215, 0.059, 0.118)
    for s in [-1, 1]:
        spine(
            m,
            [
                (s * 0.103, head - 0.020, zhead - 0.274, 0.05, 0.023),
                (s * 0.15, head - 0.016, zhead - 0.201, 0.068, 0.043),
                (s * 0.182, head - 0.011, zhead - 0.151, 0.055, 0.065),
                (s * 0.236, head - 0.047, zhead - 0.049, 0.009, 0.014),
            ],
            BELLY,
        )
    ears(m, 0.10, head + 0.13, zhead + 0.01, 0.46 if kind == "hare" else 0.24 if kind == "fox" else 0.14)
    for s in [-1, 1]:
        # Tapered throat ruff and teardrop brow marking follow the cheeks.
        for j in range(3):
            x = 0.105 + j * 0.03
            spine(
                m,
                [
                    (s * x, head + 0.012, zhead - 0.113 + j * 0.029, 0.062, 0.063),
                    (s * (x + 0.036), head - 0.061, zhead - 0.087 + j * 0.031, 0.055, 0.061),
                    (s * (x + 0.07), head - 0.115 - j * 0.011, zhead - 0.054 + j * 0.034, 0.009, 0.012),
                ],
                BELLY,
            )
        spine(
            m,
            [
                (s * 0.072, head + 0.138, zhead - 0.221, 0.019, 0.010),
                (s * 0.114, head + 0.17, zhead - 0.159, 0.025, 0.013),
                (s * 0.135, head + 0.184, zhead - 0.112, 0.009, 0.006),
            ],
            BELLY,
            sides=10,
        )
    if tall:
        antlers(m, 0.13, head + 0.16, zhead + 0.049, kind == "ram")
    m.joint("Tail", (0, hip + 0.04, 0.34))
    if kind in ["fox", "ferret"]:
        thick = 0.115 if long else 0.17
        spine(
            m,
            [
                (0, hip + 0.02, 0.32, 0.073, 0.078),
                (0.06, hip + 0.035, 0.53, thick * 0.83, thick * 0.76),
                (0.16, hip + 0.09, 0.70, thick, thick),
                (0.235, hip + 0.21, 0.835, thick * 0.88, thick),
                (0.28, hip + 0.32, 0.85, thick * 0.52, thick * 0.49),
                (0.30, hip + 0.41, 0.805, 0.014, 0.017),
            ],
            bands=[HIDE, CREST, HIDE, BELLY, BELLY],
        )
    else:
        m.orb((0, hip + 0.11, 0.405), (0.091, 0.11, 0.092), BELLY)
    feet(m, 2, width * 0.69, hip, 0.46, hoof=tall)
    return m


def carapace(kind):
    m = Model()
    crab = kind == "crab"
    turtle = kind == "turtle"
    scale = kind == "pangolin"
    w = 0.33 if crab else 0.30
    y = 0.31 if crab else 0.35
    m.orb((0, y, 0), (w, 0.21, 0.39), BELLY)
    for s in [-1, 1]:
        spine(
            m,
            [
                (s * 0.06, y + 0.06, -0.31, 0.09, 0.10),
                (s * 0.115, y + 0.097, -0.22, 0.17, 0.17),
                (s * 0.14, y + 0.12, 0.026, 0.18, 0.202),
                (s * 0.12, y + 0.104, 0.25, 0.15, 0.14),
                (s * 0.052, y + 0.06, 0.415, 0.062, 0.047),
            ],
            HIDE,
        )
    if turtle or scale:
        for j in range(4):
            k = j / 3
            z = -0.22 + j * 0.141
            spine(
                m,
                [
                    (0, y + 0.185 - 0.046 * k, z - 0.073, 0.11, 0.065),
                    (0, y + 0.232 - 0.046 * k, z, 0.165, 0.064),
                    (0, y + 0.20 - 0.046 * k, z + 0.106, 0.083, 0.029),
                ],
                CREST if j == 2 else HIDE,
            )
    else:
        for s in [-1, 1]:
            spine(
                m,
                [
                    (s * 0.097, y + 0.207, -0.23, 0.053, 0.016),
                    (s * 0.164, y + 0.271, -0.09, 0.056, 0.021),
                    (s * 0.181, y + 0.286, 0.041, 0.045, 0.018),
                    (s * 0.148, y + 0.245, 0.212, 0.021, 0.012),
                ],
                CREST,
            )
    m.joint("Head", (0, y, -0.28))
    m.orb((0, y - 0.015, -0.329), (0.172, 0.135, 0.193), HIDE)
    face(m, 0.139, y + 0.041, -0.42, 0.046)
    for s in [-1, 1]:
        spine(
            m,
            [
                (s * 0.10, y + 0.097, -0.35, 0.038, 0.037),
                (s * 0.17, y + 0.202, -0.43, 0.024, 0.023),
                (s * 0.199, y + 0.248, -0.54, 0.014, 0.013),
            ],
            CREST,
            sides=8,
        )
    for row in range(2 if turtle or scale else 3):
        z = -0.19 + row * (0.31 if turtle or scale else 0.183)
        for s in [-1, 1]:
            m.joint("Leg%s%s" % ("L" if s < 0 else "R", row), (s * 0.19, y, z))
            spine(
                m,
                [
                    (s * 0.18, y, z, 0.063, 0.071),
                    (s * 0.306, y * 0.87, z - 0.054, 0.075, 0.075),
                    (s * 0.395, y * 0.68, z - 0.018, 0.055, 0.055),
                    (s * 0.42, y * 0.24, z + 0.07, 0.032, 0.042),
                    (s * 0.48, 0.033, z + 0.07, 0.045, 0.022),
                ],
                guide=(0, 0, 1),
                bands=[HIDE, CREST, SHADE, BELLY],
            )
            if crab and row == 0:
                m.orb((s * 0.411, y * 0.72, -0.33), (0.12, 0.11, 0.18), CREST)
                for offset in [-0.06, 0.055]:
                    spine(
                        m,
                        [
                            (s * 0.418 + offset, y * 0.73, -0.40, 0.053, 0.068),
                            (s * 0.424 + offset, y * 0.76, -0.51, 0.042, 0.044),
                            (s * 0.424 + offset * 0.56, y * 0.80, -0.57, 0.008, 0.01),
                        ],
                        BELLY,
                    )
    if scale:
        m.joint("Tail", (0, y, 0.27))
        spine(
            m,
            [
                (0, y, 0.25, 0.16, 0.133),
                (0.038, 0.29, 0.50, 0.12, 0.11),
                (0.10, 0.21, 0.67, 0.08, 0.075),
                (0.205, 0.17, 0.79, 0.037, 0.046),
                (0.269, 0.19, 0.82, 0.008, 0.012),
            ],
            bands=[HIDE, CREST, HIDE, BELLY],
        )
    return m


def wing(m, s, kind, y):
    label = "WingL" if s < 0 else "WingR"
    m.joint(label, (s * 0.11, y, 0.008))
    ray = kind in ["ray", "whale"]
    moth = kind == "moth"
    end = 0.91 if ray else 0.82
    leading = [
        (s * 0.091, y, 0.04, 0.077, 0.125),
        (s * 0.28, y + 0.072, -0.044, 0.065, 0.164),
        (s * 0.48, y + 0.13, -0.093, 0.055, 0.149),
        (s * 0.67, y + 0.154, -0.07, 0.041, 0.092),
        (s * end, y + 0.194, -0.015, 0.011, 0.023),
    ]
    spine(m, leading, CREST, guide=(0, 1, 0))
    for i in range(6):
        t = i / 5
        root = 0.15 + 0.44 * t
        length = (0.36 + 0.11 * t) if not ray else 0.31 - 0.13 * t
        start_z = 0.074 - 0.105 * t
        spine(
            m,
            [
                (s * root, y + 0.028 + 0.095 * t, start_z, 0.042, 0.082),
                (s * (root + 0.10), y + 0.027 + 0.116 * t, start_z + 0.073, 0.046, 0.121),
                (s * (root + 0.215), y + 0.008 + 0.137 * t, start_z + length * 0.68, 0.027, 0.077),
                (s * (root + 0.25 + (1 - t) * 0.014), y - 0.015 + 0.14 * t, start_z + length, 0.008, 0.012),
            ],
            guide=(0, 1, 0),
            bands=[HIDE, CREST if moth and i % 2 else HIDE, BELLY if i % 2 == 0 else CREST],
        )
    if moth:
        m.orb((s * 0.47, y + 0.109, 0.09), (0.081, 0.021, 0.076), BELLY)
        m.orb((s * 0.47, y + 0.129, 0.09), (0.043, 0.011, 0.044), SHADE)


def flier(kind):
    m = Model()
    y = 0.52
    ray = kind in ["ray", "whale"]
    moth = kind == "moth"
    spine(
        m,
        [
            (0, y, -0.46, 0.039, 0.045),
            (0, y + 0.025, -0.315, 0.151, 0.118),
            (0, y + 0.01, -0.15, 0.198, 0.172),
            (0, y + 0.019, 0.12, 0.173, 0.15),
            (0, y + 0.025, 0.31, 0.126, 0.103),
            (0, y + 0.052, 0.425, 0.062, 0.055),
        ],
    )
    spine(
        m,
        [
            (0, y - 0.036, -0.34, 0.087, 0.05),
            (0, y - 0.104, -0.14, 0.152, 0.101),
            (0, y - 0.105, 0.05, 0.128, 0.084),
            (0, y - 0.016, 0.26, 0.061, 0.049),
        ],
        BELLY,
    )
    m.joint("Head", (0, y, -0.185))
    m.orb((0, y + 0.083, -0.268), (0.143, 0.13, 0.158), HIDE)
    face(m, 0.112, y + 0.111, -0.352, 0.047)
    if not ray and not moth:
        spine(
            m,
            [
                (0, y + 0.053, -0.545, 0.009, 0.008),
                (0, y + 0.078, -0.476, 0.064, 0.050),
                (0, y + 0.082, -0.377, 0.094, 0.072),
            ],
            BELLY,
            profile=[(1, 0), (0, 1), (-1, 0), (0, -1)],
        )
    for s in [-1, 1]:
        spine(
            m,
            [
                (s * 0.052, y + 0.16, -0.237, 0.041, 0.05),
                (s * 0.083, y + 0.226, -0.18, 0.04, 0.05),
                (s * 0.109, y + 0.285, -0.109, 0.01, 0.011),
            ],
            CREST,
        )
    for s in [-1, 1]:
        wing(m, s, kind, y)
    m.joint("Tail", (0, y, 0.29))
    for i in [-1, 0, 1]:
        spine(
            m,
            [
                (i * 0.047, y + 0.035, 0.27, 0.045, 0.044),
                (i * 0.071, y + 0.055, 0.43, 0.067, 0.037),
                (i * (0.18 if ray else 0.124), y + 0.094, 0.66 - 0.066 * abs(i), 0.05, 0.026),
                (i * (0.253 if ray else 0.159), y + 0.14, 0.75 - 0.056 * abs(i), 0.01, 0.009),
            ],
            bands=[HIDE, CREST, BELLY],
        )
    if kind == "whale":
        m.orb((0, y + 0.06, -0.105), (0.235, 0.203, 0.366), HIDE)
    return m


def bell(kind):
    m = Model()
    orb = kind == "orb"
    cap = kind == "cap"
    y = 0.64
    spine(
        m,
        [
            (0, y - 0.19, 0, 0.16, 0.14),
            (0, y - 0.13, 0, 0.256, 0.234),
            (0, y + 0.04, 0, 0.285, 0.263),
            (0, y + 0.156, 0, 0.211, 0.194),
            (0, y + 0.19, 0, 0.081, 0.073),
        ],
        BELLY,
    )
    rings = []
    for h, r, ruffle in [
        (-0.04, 0.33, 0.020),
        (0.0, 0.396, 0.025),
        (0.035, 0.409, 0.026),
        (0.085, 0.395, 0.016),
        (0.15, 0.35, 0.011),
        (0.23, 0.26, 0.009),
        (0.286, 0.14, 0.003),
        (0.302, 0.018, 0),
    ]:
        ring = []
        for i in range(40):
            a = i * TAU / 40
            wobble = math.cos(a * 8) * ruffle
            ring.append((math.cos(a) * (r + wobble), y + h + wobble * 0.77, -math.sin(a) * (r + wobble) * 0.92))
        rings.append(ring)
    m.loft(rings, HIDE, bands=[SHADE, CREST, BELLY, HIDE, HIDE, HIDE, CREST])
    face(m, 0.085, y - 0.093, -0.207, 0.037)
    for i in range(12):
        a = i * TAU / 12
        m.orb(
            (math.cos(a) * 0.297, y + 0.178, -math.sin(a) * 0.276),
            (0.038, 0.031, 0.040),
            GLOW,
            sides=10,
            rings=6,
        )
    for i in range(6):
        a = TAU * i / 6
        x = 0.198 * math.cos(a)
        z = 0.18 * math.sin(a)
        m.joint("Tendril%d" % i, (x, y - 0.05, z))
        spine(
            m,
            [
                (x, y - 0.035, z, 0.058, 0.071),
                (x * 1.13, y - 0.15, z * 1.1, 0.070, 0.058),
                (x * 1.32, y - 0.26, z * 1.27, 0.044, 0.038),
                (x * 1.37 + 0.058, y - 0.37, z * 1.36, 0.031, 0.028),
                (x * 1.23 + 0.096, y - (0.40 if cap else 0.48), z * 1.37, 0.016, 0.019),
                (x * 1.04 + 0.12, y - (0.38 if cap else 0.53), z * 1.26, 0.006, 0.007),
            ],
            bands=[SHADE, HIDE, CREST, BELLY, GLOW],
        )
    if not orb:
        # Fine trailing ribbons and scalloped ribs under the outer mantle.
        for i in range(9):
            a = TAU * i / 9 + 0.20
            x = 0.25 * math.cos(a)
            z = 0.224 * math.sin(a)
            m.group = "Body"
            spine(
                m,
                [
                    (x * 0.60, y + 0.23, z * 0.60, 0.018, 0.012),
                    (x * 1.20, y + 0.167, z * 1.20, 0.019, 0.015),
                    (x * 1.48, y + 0.073, z * 1.48, 0.011, 0.009),
                    (x * 1.58, y + 0.03, z * 1.58, 0.006, 0.006),
                ],
                CREST,
                sides=7,
            )
            m.joint("Tendril%d" % (i + 6), (x, y - 0.025, z))
            spine(
                m,
                [
                    (x, y, z, 0.017, 0.018),
                    (x * 1.11, y - 0.12, z * 1.11, 0.014, 0.016),
                    (x * 1.20 + 0.015, y - 0.28, z * 1.20, 0.011, 0.012),
                    (x * 1.11 + 0.046, y - 0.43, z * 1.22, 0.008, 0.008),
                    (x + 0.062, y - 0.48 - 0.035 * (i % 3), z * 1.12, 0.004, 0.005),
                ],
                CREST,
                sides=6,
            )
    if orb:
        m = Model()
        m.orb((0, 0.50, 0), (0.327, 0.326, 0.324), HIDE, sides=28, rings=16)
        face(m, 0.101, 0.49, -0.293, 0.050)
        for i in range(7):
            a = TAU * i / 7

            def plate(h, delta, r, w, d):
                return (math.cos(a + delta) * r, 0.50 + h, math.sin(a + delta) * r, w, d)

            spine(
                m,
                [
                    plate(-0.25, -0.18, 0.22, 0.019, 0.031),
                    plate(-0.14, -0.10, 0.326, 0.066, 0.065),
                    plate(0.035, 0, 0.362, 0.088, 0.071),
                    plate(0.19, 0.11, 0.295, 0.059, 0.048),
                    plate(0.294, 0.20, 0.18, 0.012, 0.018),
                ],
                bands=[CREST, BELLY, CREST, GLOW],
                sides=9,
            )
    return m


def soft(kind):
    m = Model()
    if kind == "serpent":
        coords = [
            (0.35, 0.09, 0.49, 0.018),
            (0.25, 0.129, 0.53, 0.067),
            (0.04, 0.16, 0.46, 0.117),
            (-0.13, 0.17, 0.28, 0.145),
            (-0.18, 0.19, 0.06, 0.143),
            (-0.088, 0.23, -0.11, 0.139),
            (0.037, 0.327, -0.18, 0.113),
            (0.068, 0.46, -0.26, 0.104),
        ]
        spine(
            m,
            [(x, y, z, r, r * 0.91) for x, y, z, r in coords],
            bands=[CREST, HIDE, HIDE, CREST, HIDE, HIDE, BELLY],
        )
        m.joint("Head", (0.067, 0.44, -0.244))
        spine(
            m,
            [
                (0.06, 0.479, -0.49, 0.063, 0.051),
                (0.06, 0.49, -0.411, 0.139, 0.096),
                (0.067, 0.505, -0.308, 0.153, 0.116),
                (0.069, 0.482, -0.23, 0.093, 0.089),
            ],
        )
        for s in [-1, 1]:
            x = 0.063 + s * 0.112
            m.orb((x, 0.532, -0.397), (0.041, 0.045, 0.049), EYE)
            m.orb((x + s * 0.019, 0.55, -0.427), (0.012,) * 3, LIGHT, sides=8, rings=5)
            spine(
                m,
                [
                    (x, 0.555, -0.28, 0.041, 0.047),
                    (x + s * 0.08, 0.64, -0.216, 0.049, 0.041),
                    (x + s * 0.132, 0.71, -0.126, 0.009, 0.008),
                ],
                CREST,
            )
    else:
        crystal = kind == "crystal"
        slug = kind == "slug"
        # A broad crouched body with an inset jaw and levator pads around the face.
        spine(
            m,
            [
                (0, 0.26, -0.38, 0.128, 0.065),
                (0, 0.30, -0.29, 0.246, 0.164),
                (0, 0.33, -0.10, 0.306, 0.219),
                (0, 0.32, 0.14, 0.311, 0.206),
                (0, 0.25, 0.34, 0.209, 0.143),
                (0, 0.21, 0.434, 0.074, 0.059),
            ],
        )
        spine(
            m,
            [
                (0, 0.215, -0.398, 0.122, 0.037),
                (0, 0.20, -0.33, 0.227, 0.071),
                (0, 0.191, -0.125, 0.259, 0.095),
            ],
            BELLY,
        )
        for s in [-1, 1]:
            m.orb((s * 0.167, 0.408, -0.257), (0.099, 0.098, 0.097), HIDE)
        face(m, 0.18, 0.424, -0.317, 0.051)
        if not slug:
            feet(m, 2, 0.219, 0.222, 0.388)
        for j in range(3):
            for s in [-1, 1]:
                x = s * (0.143 + 0.032 * math.sin(j))
                z = -0.15 + j * 0.139
                if crystal:
                    height = 0.31 if j == 1 else 0.176
                    spine(
                        m,
                        [
                            (x, 0.46, z, 0.075, 0.088),
                            (x + s * 0.025, 0.51, z, 0.082, 0.10),
                            (x + s * 0.052, 0.51 + height * 0.66, z + 0.05, 0.06, 0.063),
                            (x + s * 0.085, 0.51 + height, z + 0.073, 0.007, 0.009),
                        ],
                        CREST,
                        sides=5,
                        flat=True,
                        bands=[SHADE, CREST, GLOW],
                    )
                else:
                    m.orb((x, 0.508 - 0.015 * abs(j - 1), z), (0.056, 0.03, 0.062), CREST, sides=10, rings=6)
    return m


def legendary(kind):
    # Six silhouettes retain their family gait and add the structure visible in the field guide.
    if kind == "voidbell":
        m = bell("jelly")
        m.group = "Body"
        for tier in range(2):
            rings = []
            for h, r in [(0.0, 0.26), (0.05, 0.32), (0.095, 0.33), (0.18, 0.23), (0.23, 0.06)]:
                ring = []
                for i in range(48):
                    a = TAU * i / 48
                    scallop = math.cos(a * 6 + tier * 0.44)
                    radial = r * (1.0 + scallop * 0.08) * (1.05 - tier * 0.29)
                    ring.append(
                        (
                            math.cos(a) * radial,
                            0.79 + tier * 0.13 + h + scallop * 0.022,
                            -math.sin(a) * radial * 0.95,
                        )
                    )
                rings.append(ring)
            m.loft(rings, HIDE, bands=[GLOW, SHADE, CREST, HIDE])
        for i in range(7):
            a = TAU * i / 7
            x, z = 0.246 * math.cos(a), 0.241 * math.sin(a)
            m.joint("Tendril%d" % (21 + i), (x, 0.62, z))
            ribbon = []
            for j in range(13):
                t = j / 12
                ribbon.append(
                    (
                        x + math.cos(a + t * 4) * t * 0.18,
                        0.63 - 0.62 * t,
                        z + math.sin(a + t * 5) * t * 0.18,
                        0.031 * (1.02 - t) + 0.002,
                        0.011,
                    )
                )
            spine(m, ribbon, CREST, sides=7, bands=[GLOW if j in [3, 4, 9] else CREST for j in range(12)])
    elif kind == "phaseorb":
        m = bell("orb")
        m.joint("Orbit", (0, 0.50, 0))
        for i in range(7):
            a = TAU * i / 7
            ribbon = []
            for k in range(10):
                t = k / 9
                theta = a + t * 0.62
                ribbon.append(
                    (
                        0.48 * math.cos(theta),
                        0.5 + 0.16 * math.sin(theta) + 0.035 * math.sin(t * math.pi),
                        0.42 * math.sin(theta),
                        0.022 + 0.029 * math.sin(t * math.pi),
                        0.017,
                    )
                )
            spine(m, ribbon, GLOW, sides=7)
    elif kind == "fissionhorn":
        m = mammal("stag")
        for s in [-1, 1]:
            m.joint("LegL2" if s < 0 else "LegR2", (s * 0.13, 0.51, 0.015))
            spine(
                m,
                [
                    (s * 0.13, 0.52, 0.015, 0.074, 0.082),
                    (s * 0.20, 0.38, 0.05, 0.083, 0.085),
                    (s * 0.185, 0.24, 0.14, 0.038, 0.046),
                    (s * 0.205, 0.09, 0.19, 0.033, 0.043),
                    (s * 0.21, 0.042, 0.15, 0.040, 0.060),
                ],
                bands=[HIDE, HIDE, SHADE, BELLY],
            )
        m.group = "Head"
        for s in [-1, 1]:
            spine(
                m,
                [
                    (s * 0.30, 1.32, -0.12, 0.034, 0.032),
                    (s * 0.39, 1.47, -0.13, 0.028, 0.024),
                    (s * 0.47, 1.56, -0.075, 0.009, 0.009),
                ],
                GLOW,
                sides=8,
            )
            spine(
                m,
                [(s * 0.37, 1.46, -0.13, 0.025, 0.021), (s * 0.36, 1.58, -0.20, 0.008, 0.009)],
                BELLY,
                sides=8,
            )
        m.group = "Body"
        m.orb((0, 0.60, -0.335), (0.081, 0.112, 0.071), GLOW)
    elif kind == "flashquake":
        m = carapace("pangolin")
        m.group = "Body"
        for row in range(4):
            for i in range(5):
                a = (i - 2) * 0.43
                z = -0.20 + row * 0.112
                x = 0.257 * math.sin(a)
                y = 0.412 + 0.15 * math.cos(a)
                spine(
                    m,
                    [
                        (x, y, z, 0.055, 0.058),
                        (x * 1.12, y + 0.081, z + 0.034, 0.082, 0.074),
                        (x * 1.35, y + 0.16 * math.cos(a), z + 0.091, 0.047, 0.039),
                        (x * 1.51, y + 0.23 * math.cos(a), z + 0.148, 0.006, 0.007),
                    ],
                    sides=6,
                    flat=True,
                    bands=[GLOW, HIDE, CREST],
                )
    elif kind == "etchweaver":
        m = soft("serpent")
        m.group = "Body"
        for i, (x, y, z) in enumerate(
            [
                (0.18, 0.24, 0.46),
                (0.02, 0.29, 0.38),
                (-0.13, 0.31, 0.25),
                (-0.17, 0.30, 0.10),
                (-0.12, 0.34, -0.04),
                (0.003, 0.39, -0.14),
            ]
        ):
            for s in [-1, 1]:
                spine(
                    m,
                    [
                        (x + s * 0.066, y, z, 0.033, 0.068),
                        (x + s * 0.101, y + 0.077, z + 0.019, 0.052, 0.063),
                        (x + s * 0.18, y + 0.18, z + 0.053, 0.015, 0.039),
                        (x + s * 0.21, y + 0.19, z + 0.099, 0.005, 0.007),
                    ],
                    sides=7,
                    flat=True,
                    bands=[HIDE, CREST, GLOW],
                )
    else:
        m = flier("bird")
        for s in [-1, 1]:
            m.group = "WingL" if s < 0 else "WingR"
            for j in range(4):
                x = 0.24 + j * 0.116
                spine(
                    m,
                    [
                        (s * x, 0.608 + j * 0.018, -0.018, 0.014, 0.026),
                        (s * (x + 0.09), 0.615 + j * 0.02, 0.052, 0.014, 0.029),
                        (s * (x + 0.24), 0.614 + j * 0.020, 0.26, 0.006, 0.007),
                    ],
                    GLOW,
                    guide=(0, 1, 0),
                    sides=8,
                )
        m.group = "Head"
        m.orb((0.132, 0.655, -0.336), (0.032, 0.035, 0.035), GLOW)
    return m


if __name__ == "__main__":
    for build, families in [
        (legendary, ["voidbell", "phaseorb", "fissionhorn", "flashquake", "etchweaver", "tracewing"]),
        (mammal, ["fox", "ferret", "hare", "stag", "ram"]),
        (carapace, ["beetle", "turtle", "pangolin", "crab"]),
        (flier, ["bird", "moth", "ray", "whale"]),
        (bell, ["jelly", "orb", "cap"]),
        (soft, ["serpent", "toad", "slug", "crystal"]),
    ]:
        for family in families:
            build(family).save("wild-" + family)
