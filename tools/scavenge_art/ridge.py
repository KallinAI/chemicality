"""The answering surveyor, escape pod and parachute. Model units are metres, +Z faces camp."""

from math import cos, pi, sin

from sculpt import Model
from survey import BONE, COPPER, DARK, GASKET, GLASS, ORANGE, PANEL, STEEL, box


def pod():
    m = Model()
    m.sweep([
        (0, .05, 0, .62, .63), (0, .14, 0, .90, .90), (0, .35, 0, 1.02, .99),
        (0, .43, 0, 1.0, .97), (0, .49, 0, .97, .95), (0, .96, -.03, .86, .80),
        (0, 1.18, -.04, .67, .65), (0, 1.28, -.04, .56, .58),
    ], BONE, sides=20, finish="alloy", bands=[DARK, STEEL, GASKET, ORANGE, BONE, PANEL, BONE])
    # A pressure hatch faces out over the valley, below a flat roof escape hatch.
    m.orb((0, .74, .80), (.41, .36, .14), GASKET, finish="alloy")
    m.orb((0, .77, .88), (.34, .27, .09), COPPER, finish="alloy")
    m.orb((0, .79, .93), (.29, .21, .05), GLASS, finish="lens")
    m.bar((-.18, .87, .966), (.06, .92, .966), .014, "9abeaf", sides=6)
    m.sweep([(0, 1.27, 0, .50, .47), (0, 1.30, 0, .46, .43)], DARK, finish="alloy")
    for side in [-1, 1]:
        m.bar((side * .46, .20, .84), (side * .46, 1.11, .58), .027, STEEL, finish="alloy")
        for i in range(3):
            y, z = .22 + i * .19, .88 - i * .045
            m.bar((side * .44, y, z), (side * .68, y, z - .12), .028, COPPER)
        for i in range(3):
            a = side * (.93 + i * .47)
            m.bar((sin(a) * .98, .43, cos(a) * .95), (sin(a) * .76, 1.08, cos(a) * .72),
                  .018, STEEL, sides=6, finish="alloy")
        box(m, (side * .88, .29, .1), (.13, .11, .29), DARK, "alloy")
        box(m, (side * .91, .37, .10), (.085, .05, .22), ORANGE)
    m.save("ridge-pod")


def chute():
    m = Model()
    # Nine inflated cells make a salvaged ram-air canopy. One replaced panel is sailcloth white.
    cells = 9

    def cloth(x, v, belly=0):
        crown = 1 - (x / 1.62) ** 2
        z = 1.02 - 2.05 * v + .10 * crown
        y = .58 + .62 * (1 - v) + .22 * crown + (.78 + .18 * crown) * sin(v * pi) - .055 * sin(v * pi * 2)
        return x, y + belly, z

    colors = ["d65323", "f97732", "ec672d", "fff0c9", "ea6024", "fd8140", "d75022", "f47732", "df5e28"]
    for i, shade in enumerate(colors):
        left = -1.62 + 3.24 * i / cells
        width = 3.24 / cells
        # Separate upper and lower skins leave open, shaded cell mouths at the leading edge.
        for underside in [False, True]:
            pts, faces = [], []
            for row in range(7):
                v = row / 6
                for j in range(5):
                    u = j / 4
                    bulge = sin(u * pi) * (.09 + .025 * sin(v * pi))
                    belly = -.045 - bulge * (1 - v) if underside else bulge
                    pts.append(cloth(left + width * u, v, belly))
            for row in range(6):
                for j in range(4):
                    k = row * 5 + j
                    pair = [(k, k + 1, k + 6), (k, k + 6, k + 5)]
                    faces.extend([f[::-1] for f in pair] if underside else pair)
            lining = "e3d3ab" if i == 3 else ("f9803e" if i % 2 else "e86a2e")
            m.surface(pts, faces, lining if underside else shade, "cloth")
        # A short hem rolls under the inflated leading lip of each mouth.
        for j in range(4):
            a, b = left + width * j / 4, left + width * (j + 1) / 4
            top_a = cloth(a, 0, .09 * sin(j * pi / 4))
            top_b = cloth(b, 0, .09 * sin((j + 1) * pi / 4))
            hem_a = (top_a[0], top_a[1] - .042, top_a[2] + .015)
            hem_b = (top_b[0], top_b[1] - .042, top_b[2] + .015)
            m.surface([top_a, top_b, hem_a, hem_b], [(0, 2, 1), (1, 2, 3)], shade, "cloth")
        for row in range(4):
            m.bar(cloth(left, row / 4, .006), cloth(left, (row + 1) / 4, .006),
                  .008, "af4f2e" if i != 3 else "bdae94", sides=4, finish="cloth")
        if i % 2 == 0:
            side = -1 if left < 0 else 1
            m.bar(cloth(left, 0), (side * 1.93, .035, 1.38), .009, "dab888", sides=4, finish="cloth")
    for side in [-1, 1]:
        x = side * 1.62
        tip = cloth(x, 0)
        m.bar((x, .02, .99), tip, .025, STEEL, finish="alloy")
        for point, length in [(tip, 1.38), (cloth(x, 1), -1.38)]:
            stake = (side * 1.93, .035, length)
            m.bar(point, stake, .014, "f2d5a3", sides=5, finish="cloth")
            m.bar(stake, (stake[0] + side * .04, .12, stake[2]), .027, DARK)
    m.save("orange-chute")


def surveyor():
    m = Model()
    suit, teal, gloves = "d6c9a8", "327475", "303d43"
    m.sweep([(0, .72, 0, .17, .12), (0, .86, 0, .18, .14), (0, .98, 0, .17, .13),
             (0, 1.17, -.005, .24, .15), (0, 1.30, -.01, .21, .12), (0, 1.35, 0, .13, .11)],
            suit, sides=12, finish="fabric", bands=[DARK, teal, suit, ORANGE, suit])
    box(m, (0, 1.13, -.15), (.17, .23, .09), teal, "fabric")
    box(m, (0, 1.18, -.232), (.14, .12, .025), ORANGE, "fabric")
    for side in [-1, 1]:
        m.bar((side * .14, 1.30, .055), (side * .10, .94, .125), .023, DARK, finish="fabric")
    box(m, (0, 1.11, .14), (.085, .062, .024), STEEL, "alloy")
    box(m, (.02, 1.13, .169), (.037, .011, .009), "9adbd3", "signal")
    m.orb((0, 1.34, 0), (.13, .06, .13), GASKET, finish="fabric")
    m.orb((0, 1.52, -.012), (.185, .20, .17), suit, finish="fabric")
    m.orb((0, 1.52, .045), (.178, .145, .137), DARK, finish="lens")
    m.orb((0, 1.54, .065), (.167, .109, .125), "317982", finish="lens")
    m.bar((-.115, 1.575, .143), (-.035, 1.606, .158), .010, "b6dfcf", sides=6, finish="lens")
    for side, key in [(-1, "LeftLeg"), (1, "RightLeg")]:
        m.group = "Body"
        m.orb((side * .172, 1.50, -.01), (.034, .065, .052), STEEL, sides=12, rings=6, finish="alloy")
        m.orb((side * .191, 1.51, -.013), (.021, .041, .035), ORANGE, sides=10, rings=5, finish="fabric")
        x = side * .112
        m.joint(key, (x, .79, 0))
        m.sweep([(x, .13, 0, .065, .073), (x, .33, -.011, .085, .083), (x, .43, .018, .075, .079),
                 (x, .49, .02, .09, .091), (x, .69, 0, .108, .11), (x, .81, 0, .096, .094)],
                suit, sides=10, finish="fabric", bands=[teal, suit, DARK, suit, suit])
        box(m, (x, .435, .075), (.069, .07, .029), gloves, "fabric")
        box(m, (x, .091, .027), (.082, .083, .119), gloves, "fabric")
        box(m, (x, .033, .038), (.087, .028, .130), DARK, "fabric")
    for side, key in [(-1, "LampArm"), (1, "WaveArm")]:
        m.joint(key, (side * .206, 1.255, 0))
        shoulder = (side * .215, 1.25, 0)
        elbow = (side * .335, 1.055, .005)
        wrist = (side * .47, 1.12, .07)
        m.orb(shoulder, (.09, .096, .092), suit, sides=12, rings=5, finish="fabric")
        m.bar(shoulder, elbow, .071, ORANGE, finish="fabric")
        m.orb(elbow, (.065, .067, .068), DARK, sides=12, rings=5, finish="fabric")
        m.bar(elbow, wrist, .061, suit, finish="fabric")
        m.bar((side * .424, 1.097, .050), (side * .446, 1.109, .060), .063, teal, finish="fabric")
        m.orb(wrist, (.057, .066, .045), gloves, sides=12, rings=5, finish="fabric")
        if side == 1:
            m.orb((.502, 1.168, .077), (.048, .07, .031), gloves, sides=12, rings=5, finish="fabric")
    m.group = "LampArm"
    m.bar((-.47, 1.13, .08), (-.54, 1.16, .08), .019, DARK, finish="alloy")
    box(m, (-.55, 1.155, .09), (.053, .064, .068), DARK, "alloy")
    box(m, (-.55, 1.155, .159), (.041, .048, .010), "ffe9aa", "signal")
    m.save("ridge-surveyor")


if __name__ == "__main__":
    pod()
    chute()
    surveyor()
