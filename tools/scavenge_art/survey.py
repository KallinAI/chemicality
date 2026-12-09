"""Author the survey lander, extraction relay, and field supplies. Coordinates are metres, Y up."""

import math
import numpy as np
from sculpt import BEVEL, CHINE, Model, TAU

BONE, PANEL, STEEL, DARK = "e1d3af", "aaa999", "748184", "293039"
ORANGE, COPPER, GASKET = "db6437", "b18a68", "202731"
GLASS, SEAL, CYAN = "27647a", "41555e", "87eee1"


def chassis(m, profile, color, *, finish="alloy", bands=None):
    m.sweep(profile, color, profile=CHINE, finish=finish, bands=bands, flat=True)


def box(m, center, half, color, finish="matte"):
    x, y, z = center
    w, h, d = half
    bevel = min(w, h, d) * 0.24
    m.sweep(
        [
            (x, y - h, z, w - bevel, d - bevel),
            (x, y - h + bevel, z, w, d),
            (x, y + h - bevel, z, w, d),
            (x, y + h, z, w - bevel, d - bevel),
        ],
        color,
        profile=BEVEL,
        finish=finish,
        flat=True,
    )


def axial(m, origin, axis, profile, bands, sides=20):
    p = np.array(origin)
    d = np.array(axis)
    m.sweep([(*(p + d * t), r, r) for t, r in profile], bands[0], sides=sides, bands=bands, finish="alloy")


def lander():
    m = Model()
    chassis(
        m,
        [
            (0, 0.40, -2.0, 0.08, 0.065),
            (0, 0.49, -1.73, 0.33, 0.18),
            (0, 0.58, -0.95, 0.64, 0.33),
            (0, 0.64, -0.13, 0.74, 0.43),
            (0, 0.65, 0.74, 0.73, 0.42),
            (0, 0.60, 1.35, 0.48, 0.30),
        ],
        BONE,
        bands=[DARK, BONE, BONE, PANEL, STEEL],
    )
    # Recessed canopy bed, deeply raked windscreen, three structural bows.
    canopy = [
        (0, 0.62, -1.40, 0.10, 0.055),
        (0, 0.79, -1.16, 0.31, 0.11),
        (0, 0.96, -0.74, 0.48, 0.24),
        (0, 1.08, -0.22, 0.48, 0.29),
        (0, 1.06, 0.13, 0.405, 0.23),
        (0, 0.91, 0.39, 0.34, 0.13),
    ]
    chassis(m, [(x, y - 0.064, z, w + 0.036, h + 0.036) for x, y, z, w, h in canopy], GASKET)
    chassis(m, canopy, GLASS, finish="lens", bands=["426d76", "428495", "4093a5", "266478", "234552"])
    for x, y, z, w, h in [canopy[2], canopy[4]]:
        chassis(m, [(x, y, z - 0.02, w + 0.015, h + 0.015), (x, y, z + 0.023, w + 0.018, h + 0.016)], BONE)
    m.bar((0, 0.77, -1.17), (0, 1.31, -0.20), 0.019, STEEL)
    # Fuselage cheek plates, landing shoes, swept outrigger wings and paired engine pods.
    for side in [-1, 1]:

        def P(x, y, z):
            return (x * side, y, z)

        for z in [-0.77, 0.72]:
            m.bar(P(0.40, 0.54, z), P(0.72, 0.14, z + 0.14), 0.065, STEEL, finish="alloy")
            m.bar(P(0.72, 0.17, z + 0.14), P(0.54, 0.40, z + 0.32), 0.029, COPPER)
            chassis(
                m,
                [
                    (*P(0.73, 0.10, z - 0.22), 0.07, 0.045),
                    (*P(0.73, 0.075, z), 0.14, 0.062),
                    (*P(0.73, 0.082, z + 0.35), 0.13, 0.062),
                ],
                DARK,
            )
        chassis(
            m,
            [
                (*P(0.49, 0.52, -1.15), 0.12, 0.075),
                (*P(0.58, 0.62, -0.83), 0.155, 0.16),
                (*P(0.64, 0.66, -0.22), 0.15, 0.16),
            ],
            PANEL,
            bands=[BONE, ORANGE],
        )
        m.bar(P(0.568, 0.66, -1.04), P(0.665, 0.77, -0.59), 0.029, CYAN, finish="signal")
        wing = [
            (*P(0.50, 0.65, 0.0), 0.19, 0.14),
            (*P(0.83, 0.61, 0.29), 0.33, 0.12),
            (*P(1.15, 0.52, 0.61), 0.49, 0.091),
            (*P(1.18, 0.48, 0.94), 0.53, 0.048),
        ]
        chassis(m, wing, BONE, bands=[STEEL, BONE, ORANGE])
        # Long stepped nacelles run along the inner wing.
        at = P(0.78, 0.66, 0.65)
        axial(
            m,
            at,
            (0, 0, 1),
            [
                (-0.49, 0.105),
                (-0.40, 0.20),
                (-0.23, 0.245),
                (0.20, 0.252),
                (0.28, 0.235),
                (0.4, 0.211),
                (0.46, 0.24),
            ],
            [DARK, BONE, ORANGE, PANEL, DARK, STEEL],
        )
        for zz in (0.06, 0.13, 0.36):
            axial(m, at, (0, 0, 1), [(zz, 0.25), (zz + 0.026, 0.25)], [STEEL], 16)
        axial(
            m, P(0.78, 0.66, 1.11), (0, 0, 1), [(0.0, 0.202), (0.032, 0.163), (0.037, 0.11)], [GASKET, "a85f36"]
        )
        m.orb(P(0.78, 0.66, 1.15), (0.088, 0.088, 0.014), "ed9850", finish="signal")
        # Battered asymmetric vertical stabilizers, trailing edge in warning orange.
        fin_h = 0.69 if side == 1 else 0.44
        m.sweep(
            [
                (*P(0.76, 0.82, 0.67), 0.083, 0.39),
                (*P(0.85, 1.08, 0.81), 0.065, 0.31),
                (*P(0.96, 0.93 + fin_h, 1.04), 0.038, 0.17),
                (*P(0.98, 1.00 + fin_h, 1.10), 0.026, 0.11),
            ],
            BONE,
            profile=BEVEL,
            flat=True,
            bands=[DARK, BONE, ORANGE],
        )
        for i in range(4):
            z = -0.01 + i * 0.12
            m.bar(P(0.663, 0.86, z), P(0.687, 0.81, z + 0.054), 0.023, GASKET)
    box(m, (0, 1.065, 0.62), (0.30, 0.058, 0.22), DARK)
    for i in range(5):
        box(m, (0, 1.129, 0.46 + i * 0.066), (0.235, 0.014, 0.012), STEEL)
    # A split amber nose flash and an exposed service channel on the port cheek.
    for side in [-1, 1]:
        for i in range(3):
            z = -1.565 + i * 0.105
            w = 0.22 + i * 0.048
            m.bar(
                (side * (w - 0.074), 0.573 + i * 0.037, z),
                (side * w, 0.552 + i * 0.039, z + 0.052),
                0.020,
                ORANGE,
            )
        m.bar((side * 0.432, 0.57, -1.14), (side * 0.604, 0.658, -0.64), 0.018, GASKET)
        m.bar((side * 0.604, 0.658, -0.64), (side * 0.693, 0.718, -0.12), 0.018, GASKET)
        m.bar((side * 0.648, 0.72, -0.36), (side * 0.695, 0.74, -0.11), 0.023, COPPER)
        for j in range(6):
            m.orb(
                (side * (0.682 + j * 0.003), 0.711, -0.056 + j * 0.111),
                (0.018, 0.021, 0.024),
                COPPER,
                sides=8,
                rings=5,
            )
        # Contrasting leading-edge stripe and nav lamp at the wingtip.
        m.bar((side * 0.828, 0.731, 0.321), (side * 1.495, 0.595, 0.68), 0.016, PANEL)
        m.orb(
            (side * 1.622, 0.522, 0.886), (0.046, 0.021, 0.059), CYAN if side > 0 else "eb7558", finish="signal"
        )
    for z, w, h in [(-0.94, 0.313, 1.027), (-0.57, 0.423, 1.204)]:
        for side in [-1, 1]:
            m.bar(
                (side * w * 0.61, h + 0.009, z - 0.064),
                (side * w * 0.79, h - 0.032, z + 0.075),
                0.012,
                "80bac4",
                finish="lens",
            )
    for x, y, z in [(-0.34, 1.07, 0.73), (0.32, 1.075, 0.38)]:
        m.bar((x, y, z), (x - 0.037, y + 0.38, z + 0.13), 0.018, STEEL)
        m.orb((x - 0.037, y + 0.38, z + 0.13), (0.024, 0.024, 0.024), ORANGE)
    m.save("survey-lander")


def relay():
    m = Model()
    axial(
        m,
        (0, 0, 0),
        (0, 1, 0),
        [(0.02, 0.45), (0.08, 0.50), (0.18, 0.46), (0.30, 0.32), (0.42, 0.34), (0.51, 0.29)],
        [DARK, STEEL, BONE, DARK, COPPER],
    )
    for i in range(3):
        a = i * TAU / 3 + 0.32

        def p(r, y):
            return (r * math.cos(a), y, r * math.sin(a))

        m.sweep(
            [
                (*p(0.60, 0.07), 0.15, 0.20),
                (*p(0.56, 0.14), 0.17, 0.20),
                (*p(0.45, 0.34), 0.13, 0.15),
                (*p(0.32, 0.60), 0.075, 0.12),
            ],
            BONE,
            guide=(-math.sin(a), 0, math.cos(a)),
            profile=BEVEL,
            flat=True,
            bands=[DARK, BONE, ORANGE],
        )
        m.bar(p(0.47, 0.16), p(0.30, 0.68), 0.048, STEEL, finish="alloy")
        m.bar(p(0.28, 0.46), p(0.28, 1.37), 0.042, COPPER, finish="alloy")
    axial(
        m, (0, 0, 0), (0, 1, 0), [(0.46, 0.28), (0.53, 0.36), (0.62, 0.36), (0.66, 0.28)], [DARK, STEEL, COPPER]
    )
    for h in (0.64, 1.30):
        axial(m, (0, 0, 0), (0, 1, 0), [(h, 0.275), (h + 0.035, 0.275), (h + 0.065, 0.26)], [GLASS, STEEL])
        m.sweep(
            [(0, h + 0.014, 0, 0.282, 0.282), (0, h + 0.032, 0, 0.282, 0.282)], CYAN, sides=24, finish="signal"
        )
    m.sweep(
        [
            (0, 0.68, 0, 0.135, 0.135),
            (0, 0.85, 0, 0.19, 0.19),
            (0, 1.14, 0, 0.16, 0.16),
            (0, 1.30, 0, 0.08, 0.08),
        ],
        GLASS,
        sides=8,
        flat=True,
        bands=["4397a5", "5ddbd0", "98f2cd"],
    )
    for i in range(3):
        a = i * TAU / 3 + 0.4
        m.sweep(
            [
                (math.cos(a + y * 4) * 0.174, y, math.sin(a + y * 4) * 0.174, 0.019, 0.019)
                for y in np.linspace(0.70, 1.26, 15)
            ],
            CYAN,
            sides=6,
            finish="signal",
        )
    axial(
        m,
        (0, 0, 0),
        (0, 1, 0),
        [(1.35, 0.26), (1.41, 0.32), (1.48, 0.28), (1.55, 0.15), (1.67, 0.11)],
        [DARK, BONE, STEEL, COPPER],
    )
    m.joint("Dish", (0, 1.59, 0))
    axis = np.array((0.47, 0.84, -0.27))
    base = np.array((0, 1.64, 0))
    # A concave copper dish, stepped rim, and suspended receiver.
    axial(
        m,
        base,
        axis,
        [
            (-0.02, 0.06),
            (0.005, 0.16),
            (0.065, 0.26),
            (0.13, 0.32),
            (0.15, 0.33),
            (0.152, 0.307),
            (0.09, 0.245),
            (0.05, 0.16),
            (0.034, 0.04),
        ],
        [STEEL, STEEL, BONE, DARK, BONE, "c3956d", COPPER, DARK],
        24,
    )
    m.bar(base, base + axis * 0.29, 0.019, DARK)
    m.orb(base + axis * 0.30, (0.042, 0.042, 0.042), CYAN, finish="signal")
    m.save("field-relay")


def case(medical):
    m = Model()
    w, d, h = (0.35, 0.20, 0.23) if medical else (0.46, 0.31, 0.28)
    base = BONE if medical else "d99538"
    box(m, (0, h + 0.02, 0), (w, h, d), base)
    for y in [h * 0.29, h * 1.57]:
        box(m, (0, y, 0), (w * 1.02, 0.035, d * 1.025), DARK)
    for x in [-w * 0.63, w * 0.63]:
        box(m, (x, h + 0.024, 0), (0.039, h * 1.025, d * 1.04), STEEL)
        box(m, (x, h * 1.38, -d - 0.019), (0.048, 0.055, 0.022), COPPER)
    for side in [-1, 1]:
        if medical:
            box(m, (0, h + 0.035, side * (d + 0.006)), (0.089, 0.027, 0.01), "3a8c87")
            box(m, (0, h + 0.035, side * (d + 0.008)), (0.026, 0.086, 0.011), "3a8c87")
        else:
            box(m, (0, h * 1.3, side * (d + 0.013)), (0.096, 0.038, 0.016), DARK)
            box(m, (0, h * 1.3, side * (d + 0.032)), (0.060, 0.011, 0.006), "f6c267", finish="signal")
    for x in [-0.095, 0.095]:
        m.bar((x, h * 2, 0), (x, h * 2 + 0.11, 0), 0.025, STEEL)
    m.bar((-0.095, h * 2 + 0.11, 0), (0.095, h * 2 + 0.11, 0), 0.029, GASKET)
    m.save("medical-case" if medical else "cell-cache")


def reactor_cell():
    m = Model()
    # A removable cartridge lying on the flats of its two ceramic end collars.
    y = 0.155
    chamber = [(-0.19, 0.088), (-0.15, 0.119), (-0.09, 0.119), (0.09, 0.119), (0.15, 0.119), (0.19, 0.088)]
    m.sweep(
        [(0, y, z, r, r) for z, r in chamber], CYAN, sides=16, finish="signal",
        bands=["277582", "5ad4c8", "a2f6dc", "5ad4c8", "277582"],
    )
    # Paint a bright meniscus into the charge tube so its curved glass reads in shadow.
    for points, _, colors, _, _ in m.parts["Body"]["signal"]:
        height = np.clip((points[:, 1] - y) / 0.119, -1, 1)
        highlight = np.exp(-((height - 0.48) / 0.30) ** 2)
        colors[:, :3] *= (0.66 + 0.31 * height)[:, None]
        colors[:, :3] = np.minimum(1, colors[:, :3] + highlight[:, None] * [0.34, 0.16, 0.22])
    hoop = [(-0.012, 0.119), (-0.008, 0.126), (0.006, 0.126), (0.012, 0.119)]
    for z in [-0.065, 0.065]:
        axial(m, (0, y, z), (0, 0, 1), hoop, [DARK, COPPER, STEEL], sides=16)
    collar = [
        (0.147, 0.132), (0.159, 0.155), (0.178, 0.155), (0.184, 0.145),
        (0.214, 0.145), (0.222, 0.155), (0.246, 0.155), (0.258, 0.134),
    ]
    for sign in [-1, 1]:
        m.sweep(
            [(0, y, sign * z, r, r) for z, r in collar], BONE, profile=BEVEL, flat=True,
            finish="alloy", bands=[DARK, STEEL, BONE, BONE, COPPER, BONE, STEEL],
        )
    for angle in [0, TAU / 3, 2 * TAU / 3]:
        x = 0.126 * math.sin(angle)
        h = y + 0.126 * math.cos(angle)
        m.bar((x, h, -0.16), (x, h, 0.16), 0.018, DARK, sides=6, finish="alloy")
    # Copper contacts on the plug end and an orange release catch on the opposite shoulder.
    axial(m, (0, y, 0.258), (0, 0, 1), [(0, 0.097), (0.009, 0.088)], [GASKET], sides=12)
    for x in [-0.041, 0.041]:
        box(m, (x, y, 0.280), (0.019, 0.030, 0.017), "e6b56c", finish="alloy")
    box(m, (0, 0.314, -0.198), (0.062, 0.016, 0.041), ORANGE, finish="alloy")
    m.save("reactor-cell")


def weapon_press():
    m = Model()
    gold, enamel, lamp = "db9a38", "35424a", "ffdd80"
    # The open center is the walk-through contact. The cartridge rack and its
    # illuminated sign sit on the back edge, visible above canyon scrub.
    chassis(m, [(0, .00, 0, .85, .82), (0, .07, 0, .85, .82),
                (0, .14, 0, .74, .71)], STEEL, bands=[DARK, STEEL])
    for x in [-.54, .54]:
        box(m, (x, .145, .06), (.052, .012, .46), gold, "alloy")
    box(m, (0, .38, -.52), (.38, .26, .20), enamel, "alloy")
    for x in [-.23, 0, .23]:
        axial(m, (x, .39, -.315), (0, 1, 0),
              [(0, .07), (.04, .087), (.24, .072), (.31, .040)], [COPPER, gold, BONE], sides=12)
    box(m, (0, 1.00, -.62), (.085, .58, .085), STEEL, "alloy")
    box(m, (0, 1.59, -.62), (.30, .31, .075), gold, "alloy")
    for face in [-1, 1]:
        z = -.62 + face * .086
        box(m, (0, 1.59, z), (.263, .273, .018), enamel, "alloy")
    for name, y in [("Chevron", 1.46), ("SecondChevron", 1.64)]:
        m.joint(name, (0, 0, 0))
        for face in [-1, 1]:
            z = -.62 + face * .112
            for side in [-1, 1]:
                m.bar((side * .156, y, z), (0, y + .112, z),
                      .027, lamp, sides=8, finish="signal")
    m.save("weapon-press")


if __name__ == "__main__":
    lander()
    relay()
    case(False)
    case(True)
    reactor_cell()
    weapon_press()
