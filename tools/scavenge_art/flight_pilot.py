"""The survivor's cracked pressure suit and the colony growing over its left side."""

from math import cos, sin

from sculpt import BEVEL, Model
from survey import axial, box

INK, SEAL, FABRIC, WEAVE = "11131b", "202431", "292f3d", "373b4c"
SHELL, SHADOW, METAL, RIM = "ded3ad", "575e6a", "a7aaad", "45424c"
COPPER, TAN, BRASS = "d76b33", "bd8154", "edb565"
DEEP, TIDE, ICE, PEARL = "24234b", "138d98", "4af8d8", "b1ffce"


def vein(m, points, r=.006):
    m.sweep([(*p, r * (1 - .58*i / (len(points)-1)), r) for i, p in enumerate(points)],
            ICE, sides=6, guide=(0, 0, 1), finish="vein")


def helmet(m):
    m.joint("Helmet", (0, 1.37, 0))
    m.sweep([(0, y, z, w, h) for y, z, w, h in [
        (1.379, -.012, .107, .132), (1.407, -.014, .142, .156), (1.448, -.019, .153, .161),
        (1.461, -.015, .155, .169), (1.539, -.023, .167, .184), (1.607, -.027, .158, .172),
        (1.625, -.026, .156, .168), (1.677, -.025, .135, .137), (1.716, -.032, .078, .088),
        (1.728, -.04, .015, .016)]], FABRIC, sides=24, finish="alloy",
        bands=[INK, SHADOW, COPPER, INK, SEAL, METAL, SHADOW, WEAVE, WEAVE])
    m.orb((0, 1.527, -.108), (.165, .117, .132), "ff8434", rings=10, sides=24, finish="visor")
    # A broken ceramic rail follows the shell from the brow to the neck seal.
    for sign in (-1, 1):
        x = sign*.082
        m.sweep([(x, 1.478, .123, .018, .013), (x, 1.566, .134, .026, .013),
                 (x, 1.643, .103, .028, .016), (x, 1.695, .042, .024, .013),
                 (x, 1.704, -.061, .024, .013), (x, 1.658, -.155, .018, .014)],
                SHELL, profile=BEVEL, flat=True, finish="alloy", bands=[SHADOW, SHELL, SHELL, SHADOW, SHELL])
        axial(m, (sign*.14, 1.519, -.019), (sign, 0, 0),
              [(0, .079), (.032, .072), (.037, .062), (.046, .057), (.052, .035), (.055, .03)],
              [INK, BRASS, RIM, SHADOW, INK], sides=16)
        m.bar((sign*.195, 1.519, -.019), (sign*.2, 1.519, -.019), .019, ICE, finish="vein")
        for j in range(3):
            box(m, (sign*.126, 1.476+j*.023, .089), (.017, .005, .016), INK, "alloy")
    box(m, (0, 1.536, .163), (.065, .056, .014), INK, "canvas")
    for i in range(3):
        box(m, (0, 1.512+.024*i, .179), (.042-i*.004, .005, .004), METAL, "alloy")
    m.sweep([(0,1.59,.151,.021,.005), (0,1.637,.141,.021,.006),
             (0,1.685,.111,.022,.006), (0,1.724,.055,.024,.006),
             (0,1.731,-.034,.024,.006), (0,1.716,-.096,.023,.005)],
            COPPER, profile=BEVEL, finish="canvas")


def collar(m):
    for y, w, height, dye in [(1.292,.193,.044,SEAL), (1.32,.186,.022,SHADOW),
                                (1.342,.177,.021,COPPER), (1.358,.153,.041,INK), (1.39,.16,.017,METAL)]:
        m.sweep([(0, y, 0, w, w*.88), (0, y+height, 0, w-.003, w*.88)], dye, sides=20, finish="alloy")
    for i in range(4):
        x = -.07+i*.042
        box(m, (x, 1.347, .159), (.013, .023, .012), RIM, "alloy")


def symbiont(m):
    # The pressure unit retains the hull paint and three rescue marks. Only
    # the left strap has fused to the abalone on the shoulder.
    box(m, (.027,1.097,.153), (.146,.194,.063), SEAL, "canvas")
    m.sweep([(.042,y,z,w,d) for y,z,w,d in [
        (.893,.164,.087,.043),(.925,.181,.115,.063),(.972,.197,.119,.063),
        (1.183,.195,.12,.066),(1.236,.182,.115,.06),(1.267,.153,.091,.049)]],
        SHADOW, finish="alloy", flat=True, profile=BEVEL, bands=[INK,SHADOW,WEAVE,SHELL,SHADOW])
    box(m, (.037,1.104,.259), (.095,.084,.008), FABRIC, "canvas")
    for i in range(3):
        x = .009 + i*.037
        m.sweep([(x,1.067,.27,.011,.004),(x-.017,1.146,.27,.011,.004)],
                SHELL, profile=BEVEL, finish="canvas")
    for i in range(3):
        box(m, (.045,.953+i*.019,.262), (.067,.005,.003), INK, "canvas")
    for y, r, shade in [(.98,.015,TAN),(1.003,.008,BRASS),(1.189,.017,COPPER)]:
        box(m,(.043,y,.258),(.107,r,.011),shade,"canvas")
    m.sweep([(.168,.924,.127,.029,.026),(.197,.98,.141,.04,.039),
             (.197,1.166,.136,.041,.038),(.161,1.242,.11,.027,.026)],
            SHELL, sides=12, finish="alloy", bands=[SHADOW,SHELL,METAL])
    for y in (.994,1.132):
        m.bar((.197,y,.139),(.197,y+.025,.139),.044,SEAL,finish="canvas")
    m.sweep([(-.111,.918,.12,.024,.025), (-.142,.997,.165,.023,.029),
             (-.133,1.153,.179,.031,.031), (-.135,1.229,.156,.039,.028),
             (-.14,1.282,.128,.033,.02)], FABRIC, sides=10, finish="alloy",
            bands=[SHADOW,INK,SHADOW,BRASS])
    for y in (.981,1.011,1.041):
        box(m,(-.138,y,.184),(.028,.008,.011),TAN,"alloy")
    m.sweep([(-.104,1.06,.19,.015,.015), (-.111,1.113,.209,.042,.017),
             (-.138,1.22,.19,.06,.04),(-.18,1.277,.158,.066,.033),
             (-.205,1.314,.113,.041,.025)], TIDE, sides=16, finish="nacre",
            bands=[DEEP,TIDE,TIDE,PEARL])
    for width, height, depth, z, shade in [(.049,.071,.02,.223,BRASS),(.044,.066,.021,.23,INK)]:
        m.orb((-.129,1.175,z),(width,height,depth),shade,rings=7,sides=14,finish="alloy")
    m.sweep([(-.128,1.119,.244,.006,.005), (-.128,1.151,.244,.032,.024),
             (-.13,1.191,.244,.035,.029), (-.131,1.219,.244,.021,.02),
             (-.131,1.232,.243,.004,.004)], ICE, sides=7, flat=True, finish="vein",
            bands=[DEEP,TIDE,ICE,PEARL])


def shoulder(m, x):
    for i in range(3):
        y = 1.144+i*.063
        cx = x - .018 - .004*i
        scale = .96+.02*i
        m.sweep([(cx+dx,y+h,0,w*scale,d*scale) for dx,h,w,d in [
            (0,-.018,.097,.117),(-.002,-.006,.119,.142),(-.003,.006,.122,.147),
            (-.002,.015,.121,.146),(.004,.044,.114,.138),(.014,.067,.099,.124),
            (.023,.085,.063,.086),(.027,.089,.031,.036)]], TIDE, sides=20, finish="nacre",
            bands=[DEEP,DEEP,PEARL,TIDE,TIDE,TIDE,TIDE])
    # Shallow mother-of-pearl bands follow the rounded shoulder cap.
    for i, (y, w, d) in enumerate([(1.304,.115,.14),(1.328,.102,.128)]):
        m.sweep([(x-.02+w*cos(a*.16),y,d*sin(a*.16),.0035,.0035) for a in range(9,28)],
                PEARL if i else DEEP, guide=(0,1,0), sides=5, finish="nacre")
    for z in (-.031,0,.031):
        m.orb((x-.133,1.304,z),(.009,.006,.009),BRASS,rings=4,sides=8,finish="alloy")


def limb(m, s, name):
    x = s * .113
    m.joint(name + "Thigh", (x, .833, 0))
    m.sweep([(x, .443, 0, .082, .086), (x, .51, 0, .094, .1), (x, .687, 0, .114, .115),
             (x, .825, 0, .11, .11)], FABRIC, sides=12, finish="canvas", bands=[SEAL, FABRIC, WEAVE])
    box(m, (x + s * .085, .65, .013), (.038, .077, .064), RIM, "alloy")
    m.joint(name + "Shin", (x, .47, 0))
    m.sweep([(x, .112, 0, .07, .073), (x, .211, 0, .075, .073), (x, .24, 0, .082, .087),
             (x, .39, .007, .094, .093), (x, .47, 0, .078, .078)], FABRIC, sides=12,
            finish="alloy", bands=[SEAL, TAN, WEAVE, INK])
    m.orb((x, .467, -.06), (.082, .092, .058), SHELL, sides=10, rings=5, finish="alloy")
    m.joint(name + "Boot", (x, .107, 0))
    m.sweep([(x, .006, -.047, .084, .143), (x, .049, -.047, .09, .146),
             (x, .1, -.04, .085, .13), (x, .167, 0, .073, .09)],
            SEAL, sides=12, bands=[INK, RIM, SEAL])
    x = .253 * s
    m.joint(name + "Arm", (x, 1.255, 0))
    m.sweep([(x, .94, 0, .069, .072), (x, 1.077, 0, .077, .088),
             (x, 1.107, 0, .087, .094), (x, 1.276, 0, .095, .103)],
            FABRIC, sides=12, finish="canvas", bands=[SEAL, TAN, FABRIC])
    m.sweep([(x, 1.182, 0, .104, .107), (x, 1.227, 0, .118, .126),
             (x, 1.3, 0, .105, .113), (x, 1.343, 0, .069, .072)], SHELL, sides=12,
            finish="alloy", bands=[SEAL, DEEP if s > 0 else SHADOW, TIDE if s > 0 else SHELL])
    if s < 0:
        shoulder(m, x)
        m.sweep([(x, 1.21, 0, .122, .13), (x, 1.237, 0, .123, .13)],
                COPPER, sides=12, finish="canvas")
        for i in (-1, 1):
            m.bar((x - .093, 1.275, i * .037), (x - .112, 1.275, i * .037), .012, BRASS, sides=6)
    for i in range(4):
        m.bar((x, .974+i*.026, 0), (x, .987+i*.026, 0), .083, INK, sides=10, finish="alloy")
    m.joint(name + "Glove", (x, .964, 0))
    m.sweep([(x, .964, .038, .067, .07), (x, .964, -.059, .075, .081),
             (x, .964, -.18, .066, .065), (x, .964, -.215, .057, .059),
             (x, .964, -.24, .054, .051)], SHADOW, finish="alloy", bands=[INK, RIM, TAN, SHADOW])
    for z in (-.208, -.179):
        m.bar((x, .964, z), (x, .964, z+.017), .069, SEAL, sides=12, finish="canvas")
    m.orb((x, .965, -.283), (.058, .065, .077), SEAL, sides=10, rings=6, finish="canvas")
    for i in range(4):
        z = -.324 + i*.026
        m.bar((x+s*.042, .969, z), (x+s*.045, 1.003, z), .015, RIM, sides=7, finish="canvas")
    if s < 0:
        box(m, (x-.068, .974, -.134), (.012, .034, .048), SHADOW, "alloy")
        box(m, (x-.081, .974, -.134), (.004, .021, .035), INK, "canvas")
        for i in range(3):
            box(m, (x-.086, .974, -.158+i*.021), (.002, .013, .006), ICE, "vein")
        vein(m, [(x-.059,.973,-.011),(x-.079,.991,-.054),(x-.068,1.017,-.098),(x-.052,1.01,-.19)], .004)


def pilot():
    m = Model()
    m.orb((0, .831, 0), (.214, .104, .146), SEAL, finish="canvas")
    m.joint("Torso", (0, .864, 0))
    m.sweep([(0, .861, 0, .21, .154), (0, .929, 0, .205, .145), (0, 1.056, 0, .182, .14),
             (0, 1.208, 0, .234, .16), (0, 1.286, 0, .24, .153), (0, 1.345, 0, .154, .125)],
            WEAVE, sides=16, finish="canvas", bands=[INK, FABRIC, WEAVE, SEAL, SHADOW])
    for s in (-1, 1):
        box(m, (s * .189, .91, .045), (.056, .058, .079), SEAL, "canvas")
        box(m, (s * .189, .931, .127), (.048, .017, .007), SHADOW, "alloy")
    collar(m)
    symbiont(m)
    helmet(m)
    parents = {"Helmet": "Torso"}
    for s, name in [(-1, "Left"), (1, "Right")]:
        limb(m, s, name)
        parents[name + "Arm"] = "Torso"
        parents[name + "Glove"] = name + "Arm"
        parents[name + "Shin"] = name + "Thigh"
        parents[name + "Boot"] = name + "Shin"
    m.save("flight-pilot", joint_parents=parents)


if __name__ == "__main__":
    pilot()
