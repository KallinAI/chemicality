"""Cinderkit's field sculpt. Coordinates are in metres, nose toward -Z."""
import math
import numpy as np

from sculpt import Model, TAU, rgb

FOX = "bf5c28"
RUST = "924322"
CREAM = "ecd3a4"
SOOT = "473127"
INK = "2d201d"
m = Model()


def oval(center, radii, pigment, finish="matte"):
    m.orb(center, radii, pigment, sides=32, rings=20, finish=finish)


def lock(sections, pigment, **kw):
    m.sweep(sections, pigment, sides=20, **kw)


def blend(a, b, amount):
    return a + (b - a) * np.clip(amount, 0, 1)


def fur_form(center, radii, head=False):
    """Continuous round skull/haunch surfaces with painted countershading."""
    rings = []
    for latitude in np.linspace(-1.56, 1.56, 38):
        ring = []
        for longitude in np.linspace(0, TAU, 72, endpoint=False):
            x = math.cos(latitude) * math.cos(longitude)
            y = math.sin(latitude)
            z = -math.cos(latitude) * math.sin(longitude)
            width = 1 + (0.13 * y if head else 0.12 * z)
            ring.append(np.array(center) + np.array(radii) * [x * width, y, z])
        rings.append(ring)
    start = len(m.parts[m.group]["matte"])
    m.loft(rings, FOX)
    for points, _, colors, _, _ in m.parts[m.group]["matte"][start:]:
        x, y, z = ((points + m.joints[m.group] - center) / radii).T
        # The muzzle mask sweeps upward beneath each eye and ends at the temples.
        if head:
            line = -0.29 + 0.29 * abs(x) - 0.20 * z + 0.055 * np.sin(12 * z)
            ivory = np.clip((line - y) * 14, 0, 1) * np.clip((0.45 - z) * 4, 0, 1)
        else:
            ivory = np.clip((-0.34 - y - 0.50 * z) * 4, 0, 1)
        base = blend(rgb(FOX), rgb("dc823c"), ((1 - z) * 0.35)[:, None])
        base = blend(base, rgb(RUST), np.clip((y + 0.25) * (z + 0.5), 0, 0.8)[:, None])
        if head:
            # Taper the flame-shaped blaze between the eyes; the darker sides
            # continue over the temples instead of ending at a mesh seam.
            front = np.clip((-z - .18) * 3, 0, 1)
            blaze = np.exp(-(x / (.045 + .13 * np.maximum(y, 0)))**2)
            base = blend(base, rgb("f1a34b"), (blaze * front * np.clip(y + .35, 0, 1))[:, None])
            path = .30 + .34 * y
            streak = np.exp(-((abs(x) - path) / .077)**2)
            base = blend(base, rgb("8d452b"), (streak * front * np.clip(y * 2, 0, .70))[:, None])
        else:
            # Warm saddle and pale shoulder guard hairs follow the rib cage.
            saddle = np.exp(-((y-.80)/.43)**2 - ((z-.24)/.85)**2)
            base = blend(base, rgb("975232"), (.62*saddle)[:, None])
            for band in [-.47, -.20]:
                ridge = np.exp(-((z - band + .23*y)/.075)**2)
                base = blend(base, rgb("e4a468"), (.46*ridge*np.clip(1-abs(y)*1.2,0,1))[:, None])
        colors[:, :3] = blend(base, rgb(CREAM), ivory[:, None])


fur_form((0, 0.405, 0.07), (0.225, 0.28, 0.35))
# Compact hocks, slim wrists and individually split dark toes.
for side in [-1, 1]:
    for hind in [0, 1]:
        x = side * (0.148 if hind else 0.116)
        z = 0.255 if hind else -0.15
        m.joint("Leg%s%d" % ("L" if side < 0 else "R", hind), (x, 0.38, z))
        lock([(x, .44, z, .095, .105), (x, .35, z-.012, .103, .116),
              (x, .25, z-.045*hind, .079, .074), (x, .18, z+.055*hind, .055, .061),
              (x, .095, z+.04*hind, .044, .048), (x, .053, z, .048, .054)],
             FOX, bands=[FOX, FOX, RUST, SOOT, SOOT])
        oval((x, .055, z-.035), (.062, .053, .084), SOOT)
        for toe in [-1, 0, 1]:
            oval((x+toe*.032,.032,z-.090+abs(toe)*.012),(.024,.028,.040), "594034")

m.group = "Body"
# Overlapping bib tufts hang over the forelegs.
for x, y, z, length in [(0,.57,-.20,.26),(.092,.55,-.18,.18),(-.092,.55,-.18,.18)]:
    lock([(x,y,z,.092,.077),(x*1.05,y-.060,z-.025,.102,.085),
          (x*1.18,y-.125,z-.035,.076,.058),(x*1.26,y-length,z-.04,.008,.010)], CREAM)

# A scalloped cream collar spreads onto the shoulder in three overlapping layers.
for side in [-1, 1]:
    for x, y, z, length in [(.074,.55,-.224,.16), (.13,.57,-.19,.17), (.168,.568,-.13,.14)]:
        lock([(side*x,y,z,.045,.045),
              (side*(x+.012),y-.043,z-.024,.055,.038),
              (side*(x+.039),y-.082,z-.018,.036,.025),
              (side*(x+.055),y-length,z+.003,.003,.004)], "e7c89c")

m.joint("Head", (0,.575,-.16))
fur_form((0,.714,-.226), (.277,.229,.235), True)
for side in [-1, 1]:
    # Wide cheek whiskers taper back over the jaw instead of projecting forwards.
    for k in range(2):
        lock([(side*.165,.680-k*.034,-.310,.070,.055),
              (side*.224,.670-k*.032,-.245,.077,.055),
              (side*(.281-k*.009),.661-k*.040,-.19,.044,.035),
              (side*(.326-k*.017),.682-k*.069,-.139,.003,.004)], CREAM)
    # A cupped pinna. Layers are sculpted from back to rim and down into the ear bowl.
    # Front is concave, with a dark outside edge, copper rim and muted pink lining.
    outline = [(-.088,-.019),(-.107,.049),(-.092,.119),(-.046,.201),
               (.006,.273),(.064,.331),(.082,.318),(.091,.224),
               (.087,.125),(.069,.038),(.035,-.018)]
    rings = []
    for sx, sy, depth in [(.05,.05,.090),(.72,.76,.068),(1,1,.008),
                          (.94,.96,-.021),(.77,.79,-.024),(.54,.57,.002),(.07,.08,.026)]:
        ring = []
        for u,v in outline:
            ring.append((side*(.164+u*sx),.836+.13+(v-.13)*sy,
                         -.195+depth+v*.15+u*.15))
        rings.append(ring if side == 1 else ring[::-1])
    # Orient around the bowl with the front cap facing -Z.
    m.loft(rings, FOX, bands=[RUST, FOX, SOOT, FOX, "bf8272", "955f55"])
    # Almond-shaped eye and lids follow the skull curvature, including at the temples.
    def eye_point(u,v,raise_by):
        x = .127 + u
        y = .735 + v + u*.16
        width = .277*(1+.13*(y-.714)/.229)
        z = -.226-.235*math.sqrt(max(.02,1-(x/width)**2-((y-.714)/.229)**2))
        return (side*x,y,z-raise_by)
    rings = []
    for radius, height in [(1,.004),(.94,.007),(.85,.014),(.68,.018),(.49,.020),(.035,.021)]:
        ring = []
        for j in range(40):
            a = TAU*j/40
            u = .077*math.cos(a)
            v = .059*math.sin(a)*(1-.38*abs(math.cos(a)))
            if radius <= .49:
                u *= .80
            ring.append(eye_point(u*radius,v*radius,height))
        rings.append(ring[::-1] if side == 1 else ring)
    first_eye_piece = len(m.parts["Head"]["lens"])
    m.loft(rings, INK, finish="lens", bands=["503626","92663d","d79545","c7873b",INK])
    # The upper lid shades the iris. Radial amber fibres brighten toward
    # the lower edge, surrounding the pupil instead of tinting it.
    for points, _, colors, _, _ in m.parts["Head"]["lens"][first_eye_piece:]:
        absolute = points + m.joints["Head"]
        u = (absolute[:, 0]*side - .127)/.077
        v = (absolute[:, 1] - .735 - u*.077*.16)/.059
        fibre = .5 + .5*np.cos(np.arctan2(v, u)*17)
        iris = (colors[:, 0] > .18) & (colors[:, 0] < .9)
        intensity = np.clip(.55-.58*v+.12*fibre, 0, 1)
        colors[iris, :3] = blend(rgb("794726"), rgb("e9ad4e"), intensity[iris, None])
    oval(eye_point(-.018,.018,.022),(.013,.014,.009),"f7e3bf","lens")

    # A low copper lid overlaps the rim. Both ends follow the head surface.
    lid = []
    for angle in np.linspace(.04, math.pi-.05, 13):
        u = .080 * math.cos(angle)
        v = .058 * math.sin(angle) * (1-.38*abs(math.cos(angle)))
        width = .003 + .009*math.sin(angle)
        lid.append((*eye_point(u,v+.003,.008), width, width*.72))
    lock(lid, "a6542e")
    # Three whiskers sweep back over each cheek from the muzzle pads.
    for j in range(3):
        y = .666 - j*.009
        z = -.492 + j*.009
        tip = .254 - .024*j
        m.sweep([(side*.059,y,z,.0028,.0032),
                 (side*.121,y+.004,z+.002,.0026,.0027),
                 (side*.185,y+.009-j*.006,z+.017,.0019,.0020),
                 (side*tip,y+.008-j*.012,z+.049,.0007,.0007)], "ccb49b", sides=8)

    # Paired pale brow flashes, inner-ear guard hairs and whisker follicles.
    lock([(side*.067,.817,-.419,.007,.009),(side*.092,.828,-.410,.019,.010),
          (side*.128,.837,-.393,.015,.009),(side*.145,.835,-.379,.003,.004)], "e6b077")
    for j in range(3):
        x = side*(.135 + j*.019)
        lock([(x,.889,-.206,.015,.012),(x,.927,-.208,.014,.010),
              (x+side*.015,.968+j*.014,-.196,.002,.003)], "d8ac8c")
    for j in range(3):
        oval((side*(.058+j*.013),.667-j*.006,-.483+j*.010),(.004,.004,.003),SOOT)

# Short muzzle and triangular charcoal nose.
for s in [-1,1]:
    oval((s*.036,.663,-.442),(.062,.047,.077),CREAM)
lock([(0,.665,-.512,.025,.017),(0,.681,-.513,.041,.027),
      (0,.698,-.507,.036,.021),(0,.702,-.500,.020,.015)], INK, finish="lens")

# Lower lip and whisker pads frame the mouth below the nose.
oval((0,.632,-.456), (.058,.023,.055), "d3ad85")
for side in [-1, 1]:
    lock([(0,.659,-.513,.004,.004),
          (side*.015,.646,-.511,.004,.004),
          (side*.043,.644,-.507,.004,.003),
          (side*.070,.651,-.493,.002,.002)], "674939")

m.joint("Tail", (0,.38,.321))
# An oversized uphill brush, with swept copper guard locks and a flame at its tip.
lock([(0,.38,.29,.080,.077),(.035,.369,.41,.119,.102),(.097,.409,.517,.154,.141),
      (.148,.499,.571,.174,.151),(.174,.611,.57,.160,.141),
      (.198,.715,.531,.121,.119),(.177,.799,.501,.090,.086),
      (.154,.868,.498,.047,.052),(.166,.917,.501,.009,.010)], RUST,
     bands=[RUST,RUST,FOX,FOX,"cf712d","de7d28","e89b36","ffc867"])
# Break up the brush outline with long locks that curl around its mass.
for i, angle in enumerate(np.linspace(0, TAU, 11, endpoint=False)):
    dx, dz = math.cos(angle), math.sin(angle)
    lock([(.14+.110*dx,.506,.554+.103*dz,.061,.067),
          (.17+.148*dx,.575,.568+.133*dz,.065,.061),
          (.17+.160*dx,.648,.548+.135*dz,.054,.052),
          (.19+.144*dx,.724,.523+.114*dz,.028,.032),
          (.20+.155*dx+.028*dz,.751+.047*math.sin(i*2.1),.507+.113*dz-.028*dx,.003,.004)], "bd602c")
for s in [-1,1]:
    lock([(.14+s*.095,.51,.563,.070,.064),(.17+s*.122,.60,.563,.060,.055),
          (.176+s*.136,.676,.54,.039,.044),(.175+s*.133,.738,.503,.003,.004)], "cd692d")
for x,y,z,h,r,lean in [(.164,.756,.50,.338,.084,-.061),
                        (.207,.765,.527,.237,.057,.073),(.114,.764,.49,.145,.042,-.047)]:
    lock([(x,y,z,r*.7,r*.75),(x+.016,y+h*.24,z,r,r),
          (x+.013,y+h*.51,z-.012,r*.70,r*.64),(x+lean,y+h*.78,z-.020,r*.33,r*.4),
          (x+lean+.013,y+h,z-.006,.002,.002)], "ffa532",finish="signal",
         bands=["d86820","fa9928","ffbc42","ffdf83"])

# Carry finish through the shared animated material.
for joint, finishes in m.parts.items():
    for finish, pieces in finishes.items():
        for points, _, colors, uv, _ in pieces:
            height = (points + m.joints[joint])[:, 1:2]
            if joint.startswith("Leg"):
                colors[:, :3] = blend(rgb(SOOT), rgb(FOX), (height - .11) / .22)
            elif joint == "Tail" and finish == "matte":
                colors[:, :3] = blend(rgb(RUST), rgb("e7993d"), (height - .36) / .55)
            elif finish == "signal":
                # A narrow incandescent heart shows through copper edges. Keep
                # the hue gradient visible even under direct canyon sunlight.
                x = (points + m.joints[joint])[:, :1]
                axis = .165 + .028*np.sin((height - .76)*18)
                core = np.exp(-((x-axis)/.044)**2) * np.clip((1.1-height)/.20, 0, 1)
                colors[:, :3] = blend(rgb("e07619"), rgb("ffe397"), core)
                uv[:, 1] = core[:, 0]
            uv[:, 0] = {"matte": 0.125, "lens": 0.5, "signal": 0.875}[finish]
m.save("wild-cinderkit")
