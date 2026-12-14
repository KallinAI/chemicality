"""Bake the four field props with UV islands taken from their armory paintings."""

from contextlib import contextmanager
from math import cos, pi, sin, tau

import numpy as np

from sculpt import BEVEL, Model
from survey import box

DARK, GRAPHITE, STEEL = "251f26", "564d50", "b0a29a"
BRONZE, IVORY, GOLD, COPPER = "946244", "f5e6c9", "eaae62", "c76b3c"
ICE, CORAL, AMBER, PINK = "28ecf3", "ff5f13", "ffaa14", "ff39a4"


class Relic(Model):
    def __init__(self, height=498):
        super().__init__()
        self.canvas = np.array([664, height])

    @contextmanager
    def paint(self, origin, right, down, face="side"):
        # Author the islands in painting coordinates. The whole assembly moves
        # with its joint, so highlights on a cell follow it out of the cradle.
        meshes = self.parts[self.group]
        start = {key: len(items) for key, items in meshes.items()}
        yield
        pieces = [piece for key, items in meshes.items() for piece in items[start.get(key, 0):]]
        x, y, z = np.concatenate([p[0] for p in pieces]).T
        if face == "end":
            axes = (x, -y)
        elif face == "top":
            axes = (z, -x)
        else:
            axes = (z, -y - x * .46)
        u, v = [(a - a.min()) / max(np.ptp(a), 1e-6) for a in axes]
        coords = (origin + np.outer(u, right) + np.outer(v, down)) / self.canvas
        offset = 0
        for _, _, _, uv, _ in pieces:
            uv[:] = coords[offset:offset+len(uv)]
            offset += len(uv)


def case(m, x, y, front, rear, w, h, dye):
    bevel = min(.014, (rear - front) * .2, .35 * min(w, h))
    m.sweep([(x, y, front, w-bevel, h-bevel), (x, y, front+bevel, w, h),
             (x, y, rear-bevel, w, h), (x, y, rear, w-bevel, h-bevel)],
            dye, profile=BEVEL, flat=True, finish="alloy", bands=[BRONZE, dye, GOLD if dye == IVORY else STEEL])


def band(m, z, length, radius, dye, y=.052, glow=False, x=0):
    m.bar((x, y, z), (x, y, z+length), radius, dye, sides=16, finish="signal" if glow else "alloy")


def conduit(m, path, radius=.011, color=COPPER):
    m.sweep([(*p, radius, radius) for p in path], color, guide=(0, 1, 0), sides=8, finish="alloy")


def port(m, y, z, dye, radius):
    m.joint("Port", (0, y, z))
    band(m, z, .012, radius, dye, y, True)


def arc():
    m = Relic(1148)
    case(m, 0, .006, -.24, .132, .073, .046, DARK)
    case(m, 0, .052, -.357, -.268, .079, .060, GRAPHITE)
    band(m, -.355, .41, .061, DARK, .077)
    with m.paint((101, 79), (93, 75), (-32, 54)):
        band(m, -.294, .151, .067, ICE, .091, True)
    with m.paint((214, 228), (47, 74), (-57, 32)):
        band(m, -.136, .16, .089, ICE, .081, True)
    for z, r in [(-.314, .073), (-.172, .081), (-.138, .092), (.007, .09)]:
        band(m, z, .024, r, GRAPHITE, .075)
        band(m, z+.005, .009, r+.001, GOLD, .075)
    for side in (-1, 1):
        x = side * .088
        case(m, x*.85, .099, -.367, -.297, .024, .055, STEEL)
        box(m, (x*1.11, .103, -.329), (.005, .013, .019), ICE, "signal")
        with m.paint((49, 204), (74, 84), (1, 167)):
            case(m, x, .027, -.253, .073, .027, .061, GRAPHITE)
        case(m, x*1.31, .028, -.203, -.059, .006, .036, BRONZE)
        with m.paint((80, 324), (26, 28), (1, 66)):
            box(m, (x*1.39, .03, -.131), (.005, .026, .059), ICE, "signal")
        conduit(m, [(x*.63, .065, -.253), (x*1.13, .066, -.205), (x*1.22, .077, -.16),
                    (x*1.25, .088, -.08), (x, .135, -.063), (x*.56, .166, -.062),
                    (0, .17, -.062)], .019)
        for z in (-.176, -.103):
            band(m, z, .013, .021, GOLD, .083, x=x*1.22)
        m.bar((x, .027, .041), (x*1.45, .027, .041), .04, BRONZE, finish="alloy")
        m.orb((x*1.45, .027, .041), (.007, .024, .024), ICE, finish="signal")
    case(m, 0, .156, -.154, .101, .022, .022, STEEL)
    box(m, (0, .18, -.036), (.01, .004, .035), ICE, "signal")
    case(m, 0, .045, .015, .14, .106, .08, GRAPHITE)
    with m.paint((186, 348), (287, 0), (0, 219), "end"):
        case(m, 0, .062, .085, .154, .109, .082, STEEL)
    case(m, 0, .029, .149, .157, .042, .046, DARK)
    for i in range(5):
        box(m, (0, .159 - .004*i, .025+.023*i), (.029, .007, .006), GRAPHITE, "alloy")
    port(m, .078, -.366, ICE, .04)
    m.save("flight-arc")


def ferrite():
    m = Relic(494)
    case(m, 0, .036, -.678, .223, .058, .043, GRAPHITE)
    with m.paint((420, 161), (116, 50), (0, 93)):
        case(m, 0, .044, -.09, .192, .08, .068, IVORY)
    with m.paint((505, 166), (91, 39), (-27, 48)):
        case(m, 0, .084, .097, .295, .07, .047, DARK)
    case(m, 0, .046, .236, .31, .076, .065, BRONZE)
    for side in (-1, 1):
        x = side*.06
        with m.paint((65, 64), (179, 75), (-3, 32)):
            case(m, x, .052, -.728, -.205, .019, .044, IVORY)
        case(m, x, .078, -.72, -.195, .022, .019, IVORY)
        for z in (-.656, -.481, -.296):
            case(m, x, .042, z, z+.019, .023, .052, BRONZE)
        conduit(m, [(x, .015, -.411), (x*1.45, .004, -.321), (x*1.48, .006, -.174),
                    (x*1.55, -.025, -.125), (x*1.68, -.018, -.063), (x*1.72, .057, -.025),
                    (x*1.69, .072, .025), (x, .072, .066)])
        for z in (-.273, -.225, .01):
            band(m, z, .024, .016, GOLD, .072 if z>0 else .006, x=x*(1.68 if z>0 else 1.46))
    case(m, 0, .047, -.772, -.71, .069, .06, DARK)
    band(m, -.759, .032, .076, COPPER)
    band(m, -.751, .008, .078, AMBER, glow=True)
    for z in (-.186, -.091, -.004):
        with m.paint((294, 164), (24, 14), (-17, 41)):
            band(m, z, .074, .073, COPPER, .053)
        band(m, z-.025, .026, .079, IVORY if z<-.03 else BRONZE, .053)
    band(m, -.045, .017, .081, AMBER, .053, True)
    case(m, 0, .125, -.169, .072, .042, .025, BRONZE)
    m.sweep([(0, .188, z, w, h) for z, w, h in [
        (-.216,.041,.042), (-.178,.05,.049), (-.14,.045,.043), (.011,.057,.046),
        (.043,.098,.059), (.101,.109,.064), (.121,.105,.06), (.127,.089,.052)]],
        GOLD, sides=20, finish="alloy", bands=[BRONZE, GOLD, GRAPHITE, BRONZE, STEEL, GOLD, DARK])
    for z in (-.125, -.048, .002):
        band(m, z, .019, .057, GOLD if z != -.048 else BRONZE, .188)
    m.bar((0, .228, -.047), (0, .253, -.047), .041, GRAPHITE, finish="alloy")
    m.bar((0, .249, -.047), (0, .258, -.047), .04, GOLD, finish="alloy")
    with m.paint((433, 51), (144, -3), (0, 79), "end"):
        m.orb((0, .188, .126), (.09, .05, .012), AMBER, sides=20, rings=8, finish="signal")
    m.joint("Crystal", (0, .099, -.45))
    with m.paint((85, 58), (179, 65), (-6, 18)):
        band(m, -.717, .518, .036, AMBER, .10, True)
    for z in (-.653, -.48, -.296, -.222):
        band(m, z, .019, .055, BRONZE, .091)
        band(m, z, .006, .056, GOLD, .091)
    port(m, .052, -.775, AMBER, .037)
    m.save("flight-ferrite")

def petal(m, i):
    # The hinge axis is tangent to the cup. The swept centre rib and the
    # gilded edges stay attached as the two whorls fold into a closed bud.
    angle = tau * i / 10
    dx, dz = cos(angle), sin(angle)
    outer = i % 2 == 0
    width = 1.0 if outer else .78
    spread = 1.0 if outer else .62
    lift = 1.0 if outer else 1.15

    def point(r, h, u=0):
        r = .047 + r * spread
        return (r*dx - dz*u, .022 + h*lift, -.235 + r*dz + dx*u)

    m.joint("Petal%d" % i, point(0, 0))
    shape = [(0,.0,.02,.012), (.038,.021,.048,.021), (.067,.059,.079,.025),
             (.089,.104,.075,.02), (.113,.139,.044,.013), (.153,.166,.003,.003)]
    profile = [(1,0),(.75,.46),(0,1),(-.75,.46),(-1,0),(-.62,-.34),(0,-.55),(.62,-.34)]
    m.sweep([(*point(r,h),w*width,b) for r,h,w,b in shape], DARK,
            guide=(-dz,0,dx), profile=profile, finish="alloy",
            bands=["411732","872039","c73225" if outer else "ed6227","eb7432",GOLD])
    for side in (-1,1):
        m.sweep([(*point(r,h,w*width*side), .0045, .0045) for r,h,w,b in shape],
                GOLD, guide=(dx,0,dz), sides=5, finish="alloy")
    m.sweep([(*point(r+b*.72,h-b*.55), s, s) for (r,h,w,b), s in zip(shape,[.004,.006,.009,.007,.004,.001])],
            CORAL, guide=(-dz,0,dx), sides=6, finish="signal")
    m.sweep([(*point(r-b*.45,h+b*.39),b*.61,b*.23) for r,h,w,b in shape[1:]],
            "ffd262", guide=(-dz,0,dx), sides=5, finish="signal")


def cinder():
    m = Model()
    wine, brass = "702035", "efac55"
    case(m, 0, .008, -.34, .121, .058, .046, DARK)
    m.sweep([(0,y,z,w,h) for y,z,w,h in [(.015,-.318,.049,.044), (.023,-.23,.1,.071),
             (.031,-.152,.079,.057),(.054,-.096,.073,.054),(.062,.082,.062,.06),(.047,.147,.05,.046)]],
            wine, sides=16, finish="alloy", bands=[BRONZE,wine,GRAPHITE,DARK,BRONZE])
    band(m, -.119, .246, .061, "ff6818", .067, True)
    for z, length, r, dye in [(-.146,.029,.078,DARK), (-.115,.012,.082,brass), (-.103,.024,.076,wine),
                               (-.077,.009,.075,BRONZE),(.015,.012,.069,brass),(.037,.018,.077,DARK),
                               (.054,.042,.082,wine),(.09,.013,.081,brass),(.102,.029,.076,GRAPHITE),
                               (.126,.014,.074,BRONZE),(.139,.015,.069,GOLD),(.151,.016,.058,DARK)]:
        band(m, z, length, r, dye, .067)
    for i in range(5):
        band(m, -.064+i*.017, .007, .067, DARK, .067)
    # Petal-shaped flutes run from the dark stem into the gold calyx.
    for a in (0,pi/3,2*pi/3,pi):
        dx, dy = cos(a),sin(a)
        for size,offset,shade in [(1,0,wine),(.4,.013,brass)]:
            m.sweep([((r+offset)*dx,.067+(r+offset)*dy,z,w*size,h*size) for z,r,w,h in
                     [(-.179,.046,.01,.009),(-.136,.078,.036,.012),(-.062,.082,.024,.015),
                      (.006,.076,.009,.009),(.048,.071,.002,.002)]],shade,guide=(-dy,dx,0),
                    finish="alloy",sides=8)
    for side in (-1, 1):
        x = side*.088
        conduit(m, [(x*.75,.006,-.261),(x*1.12,.021,-.181),(x,.04,-.076),
                    (x,.06,.026),(x*.88,.085,.08),(x*.57,.082,.144)], .011, brass)
        for z in (-.152,.073):
            p=(x,.063,z)
            m.bar(p,(x*1.14,.063,z),.026,BRONZE,finish="alloy")
            m.bar((x*1.14,.063,z),(x*1.18,.063,z),.015,"ffb940",finish="signal")
    for i in range(7):
        a = pi*i/6.0
        m.bar((cos(a)*.075,.067+sin(a)*.075,.118),(cos(a)*.079,.067+sin(a)*.079,.118),
              .006,GOLD,sides=6,finish="alloy")
    m.orb((0,.067,.169),(.04,.04,.018), "ff9f25", rings=7, sides=12, finish="signal")
    for t in range(6):
        a = tau*t/6
        m.sweep([(r*cos(a),.067+r*sin(a),z,w,w) for r,z,w in
                 [(.053,.161,.015),(.041,.175,.011),(.024,.186,.002)]],
                GOLD, guide=(0,0,1), sides=6, finish="alloy")
    for i in range(10):
        a = i*tau/10
        dx, dz = cos(a),sin(a)
        m.sweep([(r*dx,y,-.235+r*dz,w,w) for r,y,w in
                 [(.029,-.04,.013),(.091,.001,.036),(.122,.037,.029),(.153,.048,.002)]],
                wine, guide=(-dz,0,dx), sides=6, finish="alloy", bands=[GRAPHITE,wine,brass])
    m.joint("Heart", (0,.157,-.235))
    m.orb((0,.157,-.235),(.083,.095,.083), CORAL, sides=20, rings=12, finish="magma")
    for i in range(7):
        a = i*tau/7
        dx,dz = cos(a),sin(a)
        crown = .186+.023*cos(3*a)
        m.sweep([(dx*r,y,-.235+dz*r,w,w) for r,y,w in
                 [(.033,.059,.012),(.086,.122,.009),(.093,crown,.004)]],
                GOLD, guide=(-dz,0,dx), sides=6, finish="alloy")
        m.orb((.093*dx,crown,-.235+.093*dz), (.009,.017,.009), "ffe27d", sides=7, rings=4, finish="signal")
    for i in range(10):
        petal(m,i)
    port(m, .151, -.348, CORAL, .014)
    m.save("flight-cinder")


def halo(m, r, thickness, z, dye, *, glow=False):
    # Local XY plane. The whole disc is tilted at the wrist in the field.
    rings = []
    for i in range(33):
        theta = i * tau / 32
        ring = []
        for j in range(8):
            a = j * tau / 8
            radius = r + thickness * cos(a)
            ring.append((radius * cos(theta), radius * sin(theta), z - thickness * sin(a)))
        rings.append(ring)
    m.loft(rings, dye, "signal" if glow else "alloy")


def neon():
    m = Relic()
    teal = "359c9c"
    case(m, 0, .016, -.342, .085, .065, .058, GRAPHITE)
    band(m, .016, .122, .093, GRAPHITE, .023)
    for z, length, r, color in [(.009,.032,.103,BRONZE), (.041,.065,.096,teal),
                                (.109,.032,.102,GRAPHITE), (.141,.012,.092,GOLD)]:
        band(m, z, length, r, color, .023)
    for i in range(10):
        a = pi*i/9
        m.bar((.097*cos(a), .023+.097*sin(a), .056), (.097*cos(a), .023+.097*sin(a), .087),
              .006, PINK, sides=6, finish="signal")
    with m.paint((447, 324), (113, -10), (4, 98), "end"):
        case(m, 0, .022, .15, .197, .078, .071, teal)
    for side in (-1, 1):
        x = side*.103
        conduit(m, [(x*.53, .064, -.138), (x, .082, -.031), (x*1.15, .045, .032),
                    (x*1.21, -.021, .104), (x*.58, -.018, .178)], .013)
    m.joint("Disc", (0, 0, 0))
    for r, thickness, z, dye in [(.197,.018,-.013,teal), (.206,.006,.001,GOLD),
                                  (.151,.024,.01,teal), (.167,.006,.027,BRONZE), (.129,.006,.02,GOLD)]:
        halo(m, r, thickness, z, dye)
    halo(m, .176, .005, -.011, PINK, glow=True)
    for i in range(8):
        a = i*pi/4
        dx, dy = cos(a), sin(a)
        m.bar((dx*.13, dy*.13, -.005), (dx*.211, dy*.211, -.005), .024, BRONZE, sides=8, finish="alloy")
        m.orb((dx*.194, dy*.194, .016), (.01, .01, .01), GOLD, sides=6, rings=4, finish="alloy")
    with m.paint((245, 128), (92, 0), (0, 92), "end"):
        m.orb((0, 0, .014), (.078, .078, .078), PINK, sides=20, rings=10, finish="signal")
    halo(m, .082, .009, .012, COPPER)
    m.joint("Orbit", (0, 0, 0))
    for i in range(6):
        angle = i*pi/3
        dx, dy = cos(angle), sin(angle)
        m.bar((dx*.146, dy*.146, .023), (dx*.146, dy*.146, .051), .029, COPPER, sides=8, finish="alloy")
        with m.paint((251, 4), (12, 0), (1, 34), "end"):
            m.sweep([(dx*r, dy*r, z, s, s) for r, z, s in
                     [(.146,.047,.013), (.149,.066,.025), (.159,.086,.019), (.17,.114,.002)]],
                    PINK, sides=5, flat=True, finish="signal")
        if i%2 == 0:
            conduit(m, [(dx*.072, dy*.072, .01), (dx*.092-dy*.033, dy*.092+dx*.033, .028),
                        (dx*.134, dy*.134, .01)], .009, GOLD)
    port(m, .015, -.356, PINK, .035)
    m.save("flight-neon", joint_parents={"Orbit": "Disc"})


if __name__ == "__main__":
    arc()
    ferrite()
    neon()
    cinder()
