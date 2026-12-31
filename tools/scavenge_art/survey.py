"""Author the field supply cases and reactor cells. Coordinates are metres, Y up."""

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


if __name__ == "__main__":
    case(False)
    case(True)
    reactor_cell()
