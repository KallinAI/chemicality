"""Lanternray's rose mantle, scalloped fins and pendant lantern. Nose faces -Z."""
import math
import numpy as np

from field_finish import shade_recesses
from sculpt import Model, TAU, rgb

m = Model()
# Span, front, rear, midline elevation and half-thickness of the disc.
profile = np.array([
    (0, -.34, .39, .49, .20), (.15, -.33, .35, .48, .175),
    (.28, -.285, .25, .47, .134), (.405, -.21, .20, .49, .088),
    (.53, -.12, .17, .50, .052), (.68, -.020, .17, .49, .038),
    (.79, .082, .18, .465, .025), (.86, .173, .183, .447, .005),
])


def section(x):
    return [np.interp(abs(x), profile[:, 0], profile[:, i]) for i in range(1, 5)]


def mantle(x, a):
    front, back, mid, thickness = section(x)
    return (x, mid + thickness * math.cos(a), (front+back)/2 + (back-front)/2 * math.sin(a))


# A single continuous oval-section mantle. Its edge remains closed throughout
# the swimming stroke. Pigment and light follow the surface around both sides.
rings = []
angles = np.arange(64) * TAU/64
for x in np.linspace(-.86, .86, 113):
    rings.append([mantle(x, a) for a in angles])
m.loft(rings, "b34698")
for points, _, colors, uv, _ in m.parts["Body"]["matte"]:
    x, y, z = points.T
    span = np.abs(x)
    front, back, mid, thickness = [np.interp(span, profile[:, 0], profile[:, i]) for i in range(1, 5)]
    top = (y-mid)/thickness
    chord = (z-front)/(back-front)
    belly = np.clip(.74-top*.82, 0, 1)
    colors[:, :3] = rgb("9a367e") + (rgb("f2a1cc")-rgb("9a367e"))*belly[:, None]
    # Each arc forks toward the leading edge. Darker freckles show through the light.
    band = .40 + .16*np.cos(span*27) + .06*np.sin(span*53)
    ray = np.exp(-((chord-band)/.045)**2) + .6*np.exp(-((chord-band*.47)/.030)**2)
    signal = np.clip(ray * np.clip((span-.19)*9, 0, 1) * np.clip(top+.15, 0, 1), 0, 1)
    colors[:, :3] += (rgb("ffdaad")-colors[:, :3])*signal[:, None]
    spots = np.clip(np.sin(span*129 + z*21)*np.cos(z*113 + span*31)-.42,0,.55)
    colors[:, :3] *= 1 - (.4*spots*np.maximum(0,top))[:,None]
    uv[:,0] = .125
    uv[:,1] = signal*.80


def sweep(path, shade, finish="matte"):
    m.sweep(path, shade, sides=20, finish=finish)


def oval(at, size, shade, finish="matte"):
    m.orb(at, size, shade, sides=28, rings=16, finish=finish)


for side in [-1, 1]:
    x = side*.142
    # Rounded sockets sit well forward of the fin roots. The irises pick up the lamp.
    oval((x,.534,-.291),(.072,.075,.054),"753563")
    oval((x,.538,-.319),(.059,.062,.045),"341831","lens")
    oval((x,.530,-.347),(.045,.046,.021),"ac4787","lens")
    oval((x,.541,-.361),(.035,.040,.014),"331530","lens")
    oval((x-.012,.557,-.372),(.012,.014,.006),"fff0db","signal")
    for j in range(4):
        x = side*(.18 + .009*j)
        z = -.085+j*.05
        sweep([(x,.345,z-.016,.002,.002),(x+side*.025,.346,z,.005,.005),
               (x+side*.043,.358,z+.02,.002,.002)],"a65386")

sweep([(-.055,.467,-.338,.002,.002),(-.030,.452,-.338,.005,.005),
       (0,.459,-.341,.004,.004),(.026,.451,-.339,.005,.005),
       (.052,.466,-.337,.002,.002)],"67204f")

m.joint("Tail", (0,.425,.25))
sweep([(0,.435,.215,.109,.084),(.016,.385,.327,.094,.073),
       (.065,.30,.406,.069,.062),(.106,.217,.303,.055,.047),
       (.116,.149,.15,.044,.039),(.080,.137,.012,.040,.031),
       (.003,.157,-.115,.032,.027),(-.064,.190,-.17,.021,.016),
       (-.103,.212,-.146,.010,.009),(-.099,.206,-.108,.002,.002)],"db88bc")

m.joint("Lure", (0,.61,-.02))
sweep([(0,.593,.010,.070,.072),(-.016,.716,.025,.056,.055),
       (-.060,.845,.019,.040,.042),(-.061,.94,-.032,.032,.033),
       (-.014,1.002,-.11,.028,.029),(.056,1.017,-.185,.026,.026),
       (.110,.992,-.246,.024,.022),(.145,.944,-.280,.021,.022),
       (.151,.907,-.281,.016,.016)],"9b457f")
bulb = np.array([.151,.835,-.281])
oval(bulb,(.071,.084,.070),"ffcf99","signal")
# Six raised petals cup the light, leaving the warm core exposed below.
for i in range(6):
    a = TAU*i/6
    dx, dz = math.cos(a), math.sin(a)
    path = []
    for y, radius, width, depth in [(.091,.008,.017,.015),(.070,.039,.032,.021),
                                    (.030,.066,.033,.019),(-.014,.071,.025,.014),
                                    (-.050,.060,.007,.005)]:
        path.append((bulb[0]+radius*dx,bulb[1]+y,bulb[2]+radius*dz,width,depth))
    m.sweep(path,"eb83b2",guide=(-dz,0,dx),sides=16)
for finishes in m.parts.values():
    for finish,pieces in finishes.items():
        for _, _, _, uv, _ in pieces:
            uv[:,0] = {"matte":.125, "lens":.5, "signal":.875}[finish]
            if finish == "signal":
                uv[:,1] = .95
shade_recesses(m)
m.save("wild-lanternray")
