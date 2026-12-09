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


def painted_panel(m, rows, texcoords, finish):
    cols = len(rows[0])
    faces = []
    for i in range(len(rows) - 1):
        for j in range(cols - 1):
            k = i * cols + j
            faces.extend([(k, k + cols + 1, k + 1), (k, k + cols, k + cols + 1)])
    m.surface([point for row in rows for point in row], faces, "ffffff", finish)
    uv = m.parts[m.group][finish][-1][3]
    uv[:] = [(x / 768, y / 1024) for row in texcoords for x, y in row]


def surveyor():
    m = Model()
    canvas, amber, binding = "475657", "a7774e", "24343b"
    shell, rim = "e5dcc3", "716456"
    # A fitted climbing harness breaks up the oilskin jacket. The high collar,
    # instrument pack and folded emergency blanket read from the trail behind.
    m.sweep([(0, .77, -.015, .175, .125), (0, .85, 0, .194, .142),
             (0, .90, .004, .191, .146), (0, .99, -.006, .178, .139),
             (0, 1.15, -.014, .215, .15), (0, 1.27, -.02, .246, .145),
             (0, 1.34, -.005, .166, .121)], amber, sides=20, finish="fabric",
            bands=[canvas, binding, amber, amber, amber, shell])
    m.sweep([(0, 1.29, 0, .155, .124), (0, 1.35, .005, .153, .131),
             (0, 1.39, .007, .127, .117)], canvas, finish="fabric", bands=[canvas, binding])
    # Wrap the painted collar, zipper and pockets around the front of the actual jacket.
    rows, coords = [], []
    for y, rx, rz, z, tex_y, half in [
        (1.335, .158, .120, -.004, 106, 130), (1.27, .246, .145, -.020, 214, 304),
        (1.15, .215, .150, -.014, 392, 315), (.99, .178, .139, -.006, 678, 279),
        (.90, .191, .146, .004, 868, 283), (.865, .192, .144, .003, 960, 298),
    ]:
        row, uv = [], []
        for j in range(25):
            u = j / 24
            a = (u - .5) * 2.70
            row.append((sin(a) * (rx + .006), y, z + cos(a) * (rz + .010)))
            uv.append((386 + (2 * u - 1) * half, tex_y))
        rows.append(row)
        coords.append(uv)
    painted_panel(m, rows, coords, "jacket")
    for side in [-1, 1]:
        for y, z in [(1.26, .103), (1.13, .14), (1.01, .141)]:
            m.bar((side * .157, y, z), (side * .124, y - .115, z + .009), .022, binding, sides=6, finish="fabric")
        box(m, (side * .127, 1.065, .153), (.027, .018, .010), STEEL, "alloy")
        box(m, (side * .143, .875, .117), (.049, .047, .034), canvas, "fabric")
    box(m, (.03, 1.17, .143), (.059, .040, .018), binding, "alloy")
    box(m, (.019, 1.175, .164), (.034, .016, .006), "93d8c9", "lens")
    m.sweep([(0, .91, -.145, .153, .091), (0, .96, -.185, .18, .111),
             (0, 1.19, -.188, .178, .116), (0, 1.29, -.17, .146, .092)],
            canvas, finish="fabric", bands=[binding, canvas, canvas])
    m.bar((-.173, 1.235, -.258), (.173, 1.235, -.258), .062, amber, sides=14, finish="fabric")
    for x in [-.108, .108]:
        m.bar((x - .012, 1.235, -.258), (x + .012, 1.235, -.258), .065, binding, sides=14, finish="fabric")
    box(m, (-.095, 1.06, -.30), (.052, .082, .024), STEEL, "alloy")
    m.bar((-.127, 1.11, -.278), (-.165, 1.51, -.233), .009, binding, sides=7)
    box(m, (.095, 1.065, -.303), (.055, .021, .014), shell, "fabric")

    m.joint("Helmet", (0, 1.35, 0))
    m.sweep([(0, 1.36, 0, .105, .10), (0, 1.397, .009, .153, .144),
             (0, 1.475, .004, .177, .16), (0, 1.595, -.009, .178, .164),
             (0, 1.661, -.018, .152, .145), (0, 1.704, -.025, .095, .093),
             (0, 1.718, -.027, .042, .042)], shell, sides=24, finish="alloy",
            bands=[binding, rim, shell, shell, shell, shell])
    # A sealed panoramic visor catches the sky above a darker reflected ridgeline.
    glass = [(1.412, .165, .173, .072), (1.431, .178, .181, .060),
             (1.469, .188, .184, .040), (1.508, .196, .185, .020),
             (1.527, .196, .185, .008), (1.562, .192, .183, -.010),
             (1.585, .183, .181, -.023), (1.605, .174, .178, -.030)]
    rows = []
    for band, (y, depth, width, bend) in enumerate(glass):
        row = []
        for j in range(29):
            a = -1.28 + 2.56 * j / 28
            horizon = .004 * sin(j * 1.26) + .007 * sin(j * .71) if band == 3 else 0
            row.append((sin(a) * width, y + bend * (1 - cos(a)) + horizon, .022 + cos(a) * depth))
        rows.append(row)
    for i, color in enumerate([binding, "152832", "223b44", "597975", "426d79", "84a6a7", rim]):
        faces = [(j, j + 1, j + 30) for j in range(28)] + [(j, j + 30, j + 29) for j in range(28)]
        m.surface(rows[i] + rows[i + 1], faces, color, "lens")
    for side in [-1, 1]:
        m.orb((side * .172, 1.52, -.015), (.031, .064, .058), rim, sides=14, rings=6, finish="alloy")
        m.orb((side * .192, 1.52, -.015), (.019, .043, .039), amber, sides=12, rings=5, finish="fabric")
    box(m, (.085, 1.624, .128), (.031, .022, .025), binding, "alloy")
    box(m, (.085, 1.624, .154), (.025, .014, .004), "f4daa2", "signal")

    for side, prefix in [(-1, "Left"), (1, "Right")]:
        x = side * .106
        m.joint(prefix + "Leg", (x, .80, 0))
        m.sweep([(x, .428, .012, .078, .080), (x, .52, .009, .087, .097),
                 (x, .67, -.009, .109, .115), (x, .795, 0, .10, .099)],
                canvas, sides=14, finish="fabric", bands=[binding, canvas, canvas])
        box(m, (x + side * .078, .63, .019), (.031, .064, .059), amber, "fabric")
        m.joint(prefix + "Shin", (x, .443, .015))
        m.sweep([(x, .11, -.006, .070, .080), (x, .215, -.005, .064, .073),
                 (x, .32, -.013, .084, .09), (x, .445, .018, .08, .073)],
                canvas, sides=14, finish="fabric", bands=[binding, canvas, canvas])
        m.orb((x, .433, .065), (.080, .077, .052), rim, sides=12, rings=7, finish="alloy")
        m.sweep([(x, .012, .043, .084, .133), (x, .048, .043, .089, .133),
                 (x, .095, .028, .086, .122), (x, .151, -.019, .073, .085)],
                binding, sides=14, finish="fabric", bands=[DARK, rim, binding])
    for side, key in [(-1, "LampArm"), (1, "WaveArm")]:
        shoulder = (side * .206, 1.255, 0)
        m.joint(key, shoulder)
        m.sweep([(*shoulder, .083, .09), (side * .245, 1.237, 0, .099, .103),
                 (side * .286, 1.171, .004, .078, .081), (side * .335, 1.063, .015, .061, .068)],
                amber, sides=14, finish="fabric", bands=[shell, amber, amber])
        m.orb((side * .33, 1.069, .008), (.065, .065, .065), binding, sides=12, rings=6, finish="fabric")
        m.sweep([(side * .332, 1.064, .013, .064, .062), (side * .382, 1.081, .033, .071, .068),
                 (side * .428, 1.101, .055, .06, .058), (side * .448, 1.113, .065, .05, .052)],
                canvas, sides=14, finish="fabric", bands=[canvas, canvas, shell])
        m.orb((side * .471, 1.132, .074), (.046, .061, .041), binding, sides=12, rings=6, finish="fabric")
        m.orb((side * .451, 1.158, .108), (.024, .034, .020), binding, sides=10, rings=5, finish="fabric")
    m.group = "LampArm"
    m.bar((-.47, 1.13, .08), (-.54, 1.16, .08), .018, COPPER, finish="alloy")
    box(m, (-.55, 1.155, .09), (.051, .061, .064), binding, "alloy")
    box(m, (-.55, 1.155, .157), (.041, .043, .008), "ffe6a3", "signal")
    for pieces in m.parts["Helmet"].values():
        for vertices, normals, *_ in pieces:
            vertices[:, 0] *= .90
            vertices[:, 2] *= .92
            normals[:, 0] /= .90
            normals[:, 2] /= .92
            normals /= (normals ** 2).sum(axis=1, keepdims=True) ** .5
    m.save("ridge-surveyor", texture="surveyor-kit.jpg", textured_finishes=("jacket",))


if __name__ == "__main__":
    pod()
    chute()
    surveyor()
