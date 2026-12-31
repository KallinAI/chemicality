"""Bake the pilot’s pistol with UV islands from its armory painting."""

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


if __name__ == "__main__":
    arc()
