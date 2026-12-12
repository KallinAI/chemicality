"""Bake distance-driven TD mineral locomotion; Python 3 + Pillow, no runtime meshes.

Run from anywhere: python3 tools/art/td_mineral_hostiles.py
The 96px cells include an 8px gutter; the centered 80px body is forward +Y.
All frames share geometry seeds, lighting, and bounds so no texture or pivot swims.
"""

import hashlib
import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "assets/art/expedition/td-mineral-hostiles-v1.png"
KINDS = ("crawler", "skitter", "brute", "titan", "warden", "behemoth", "colossus")
CELL, BODY, FRAMES, AA = 96, 80, 16, 3
# Match the former tight cutouts, including the narrow behemoth and broad colossus.
ASPECTS = (432 / 400, 291 / 360, 274 / 360, 1118 / 1141, 488 / 490, 378 / 626, 596 / 517)
DARK, ROCK, SHALE, CHALK, MICA = "353e40", "68746c", "929b87", "bac1a4", "e2ddbb"


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def normal(a, b, c):
    u, v = [y - x for x, y in zip(a, b)], [y - x for x, y in zip(a, c)]
    n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
    length = math.sqrt(sum(x * x for x in n))
    return tuple(x / max(length, .00001) for x in n)


class Lithology:
    def __init__(self, kind, phase):
        self.rng = random.Random(821 + KINDS.index(kind))
        self.phase = phase
        self.faces = []

    def face(self, points, color, glow=False):
        n = normal(*points[:3])
        if n[2] < 0:
            points = list(reversed(points))
            n = tuple(-x for x in n)
        light = max(0, sum(a * b for a, b in zip(n, (-.42, -.54, .73))))
        shade = 1.05 if glow else .49 + .62 * light
        pigment = tuple(min(255, round(int(color[i:i + 2], 16) * shade)) for i in (0, 2, 4))
        self.faces.append((points, pigment))

    def stone(self, center, size, color=ROCK, yaw=0, sides=7, lean=.12):
        """Correlated cleavage rings produce large planes that survive a 14px body."""
        angles = [i * math.tau / sides + self.rng.uniform(-.16, .16) for i in range(sides)]
        lobes = [self.rng.uniform(.83, 1.08) for _ in angles]
        rings = []
        for radius, height in ((.74, -.42), (1, -.05), (.72, .65)):
            ring = []
            for a, lobe in zip(angles, lobes):
                x = size[0] * (math.cos(a) * radius * lobe + lean * height)
                y = size[1] * (math.sin(a) * radius * lobe - .12 * height)
                ring.append(add(center, (x * math.cos(yaw) - y * math.sin(yaw),
                                         x * math.sin(yaw) + y * math.cos(yaw), height * size[2])))
            rings.append(ring)
        for bottom, top in zip(rings, rings[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                self.face([bottom[i], bottom[j], top[j], top[i]], color)
        cap = add(center, (-size[0] * .13, -size[1] * .13, size[2] * .85))
        for i in range(sides):
            self.face([rings[-1][i], rings[-1][(i + 1) % sides], cap], color)

    def ligament(self, a, b, width, color=ROCK):
        midpoint = mix(a, b, .5)
        length = math.hypot(b[0] - a[0], b[1] - a[1])
        self.stone(midpoint, (width, length * .60, width * .75), color,
                   math.atan2(b[1] - a[1], b[0] - a[0]) - math.pi / 2, sides=6)

    def seam(self, points, width=.018, color="a4d6c2"):
        for a, b in zip(points, points[1:]):
            self.face([(a[0] - width, a[1], a[2]), (b[0] - width, b[1], b[2]),
                       (b[0] + width, b[1], b[2]), (a[0] + width, a[1], a[2])], color, True)

    def scute(self, center, size, color=SHALE, yaw=0):
        self.stone(add(center, (.015, .045, -.025)), (size[0] * 1.05, size[1], size[2] * .7), DARK, yaw)
        self.stone(center, size, color, yaw, sides=8)

    def leg(self, hip, knee, foot, phase, width=.06, heavy=False):
        cycle = (self.phase / math.tau + phase) % 1
        # Most of the cycle is a planted foot travelling backwards under the body.
        if cycle < .625:
            travel, lift = .5 - cycle / .625, 0
        else:
            swing = (cycle - .625) / .375
            travel, lift = -.5 + (3 * swing * swing - 2 * swing ** 3), math.sin(swing * math.pi)
        sign = -1 if foot[0] < 0 else 1
        foot = add(foot, (-sign * lift * .035, travel * (.12 if heavy else .19), lift * .04))
        knee = add(knee, (-sign * lift * .025, travel * .055, lift * .02))
        self.ligament(hip, knee, width * .5, DARK)
        self.ligament(knee, foot, width * .48, DARK)
        self.stone(foot, (width * 1.3, width * 1.6, width * .48), SHALE, sign * -.2)
        self.ligament(knee, foot, width * .80, ROCK)
        self.ligament(hip, knee, width, SHALE)
        self.stone(knee, (width * 1.12, width * 1.07, width * .75), CHALK if heavy else SHALE)


def crawler(m):
    for side in (-1, 1):
        for i, y in enumerate((-.24, .02, .29)):
            m.leg((side * .17, y, .12), (side * .36, y - .055, .08),
                  (side * .47, y + (.10 if i == 2 else -.05), .02), (i % 2 + (side > 0)) * .5, .052)
    m.stone((0, 0, .13), (.23, .41, .12), DARK)
    for i, y in enumerate((-.27, -.09, .10, .28)):
        m.scute(((-1) ** i * .023, y, .23 + i * .014), (.22 - .025 * abs(i - 1), .17, .09),
                (ROCK, SHALE, CHALK, SHALE)[i], -.10)
    m.scute((-.09, .38, .25), (.105, .12, .06), CHALK, -.2)
    m.scute((.09, .39, .25), (.085, .10, .06), ROCK, .2)
    m.seam([(-.065, .431, .32), (0, .448, .32), (.052, .432, .32)], .012)


def skitter(m):
    for i, (hip, knee, foot) in enumerate([
        ((-.08, .04, .14), (-.28, .20, .06), (-.41, .34, .02)),
        ((.07, -.03, .13), (.30, -.02, .06), (.38, .31, .02)),
        ((.01, -.18, .11), (.20, -.30, .06), (.27, -.47, .02)),
    ]):
        m.leg(hip, knee, foot, i / 3, .045)
    m.stone((-.02, -.02, .16), (.12, .30, .12), DARK, -.12)
    m.scute((-.055, -.02, .23), (.11, .31, .10), CHALK, -.20)
    m.scute((.045, .07, .23), (.065, .18, .07), ROCK, .16)
    m.scute((-.095, -.23, .27), (.09, .22, .06), SHALE, -.38 + math.sin(m.phase) * .08)
    m.stone((-.01, .29, .19), (.065, .12, .07), CHALK)
    m.seam([(-.043, .34, .26), (.0, .365, .26), (.02, .35, .26)], .011)


def brute(m):
    for side in (-1, 1):
        for i, y in enumerate((-.29, -.04, .21)):
            pulse = math.sin(m.phase + i * 1.6 + (side > 0) * math.pi)
            m.stone((side * (.28 + .027 * pulse), y + pulse * .04, .055), (.135, .13, .065), ROCK)
    m.stone((0, -.02, .18), (.33, .40, .20), DARK, sides=10)
    for side in (-1, 1):
        for i, y in enumerate((-.25, -.02, .20)):
            m.scute((side * .19, y, .29), (.18, .20, .13), ROCK if i == 1 else SHALE, side * .2)
        m.scute((side * .18, .36 + .024 * math.sin(m.phase), .15), (.17, .20, .085), CHALK, -side * .24)
    m.scute((-.035, -.12, .44), (.24, .29, .08), CHALK, -.12)
    m.scute((.035, .14, .43), (.19, .18, .07), SHALE, .17)
    m.seam([(-.11, .30, .45), (-.025, .34, .45), (.03, .31, .45), (.10, .325, .45)], .014)


def titan(m):
    for side in (-1, 1):
        for i, y in enumerate((-.22, .20)):
            m.leg((side * .19, y, .25), (side * .35, y + .04, .11),
                  (side * .43, y + .16, .02), i * .5 + (side > 0) * .5, .09, True)
    for side in (-1, 1):
        m.scute((side * .16, -.05, .37), (.19, .37, .18), SHALE if side < 0 else ROCK, side * .18)
    m.scute((-.06, -.26, .53), (.25, .18, .10), CHALK, -.22)
    m.scute((-.12, .08, .54), (.16, .24, .12), SHALE, -.36)
    m.scute((.19, .19, .43), (.095, .20, .11), CHALK, .3)
    m.stone((.04, .12, .35), (.075, .16, .08), DARK)
    m.seam([(.02, .02, .49), (.07, .09, .49), (.045, .18, .49), (.10, .24, .49)], .017)


def warden(m):
    brace = (1 + math.cos(m.phase)) * .5
    for side in (-1, 1):
        for i in range(2):
            m.leg((side * .10, -.12 + i * .25, .13), (side * .23, -.12 + i * .27, .08),
                  (side * .28, -.05 + i * .30, .02), i * .5 + (side > 0) * .5, .052, True)
    m.scute((0, -.20, .25), (.32, .24, .11), ROCK)
    m.scute((0, .07, .30), (.23, .30, .11), SHALE)
    m.scute((.015, .30, .27), (.105, .20, .08), CHALK)
    for side in (-1, 1):
        yaw = side * (.25 + brace * .12)
        m.scute((side * (.29 + brace * .025), -.04, .34), (.14, .40, .08), SHALE, yaw)
        m.scute((side * .21, -.23, .44), (.20, .18, .07), CHALK, -side * .28)
        m.seam([(side * .24, -.15, .48), (side * .19, .0, .47), (side * .12, .17, .45)], .012, "a6dcd3")


def behemoth(m):
    pulse = (1 + math.sin(m.phase)) * .5
    for side in (-1, 1):
        for i in range(3):
            m.stone((side * (.27 + .02 * math.sin(m.phase + i * 2)), -.28 + i * .18, .06),
                    (.12, .13, .065), ROCK)
    m.stone((0, -.13, .20), (.32, .34, .19), DARK, sides=9)
    for i in range(3):
        m.scute(((-1) ** i * .035, -.31 + i * .18, .34), (.32 - i * .045, .18, .11),
                (ROCK, SHALE, CHALK)[i], (i - 1) * .12)
    for side in (-1, 1):
        m.scute((side * .12, .22 + pulse * .025, .23), (.13, .19, .12), ROCK, side * .20)
        m.scute((side * .062, .37 + pulse * .035, .23), (.08, .17, .08), CHALK, -side * .18)
    m.seam([(-.035, .20, .36), (.02, .29, .36), (-.01, .38, .36)], .012, "dcd6ad")


def colossus(m):
    for side in (-1, 1):
        for i, y in enumerate((-.22, .21)):
            m.leg((side * .22, y, .22), (side * .39, y, .12),
                  (side * .48, y + .12, .02), i * .25 + (side > 0) * .5, .105, True)
    m.stone((0, -.01, .26), (.39, .38, .21), DARK, sides=11)
    for i, (x, y, yaw) in enumerate(((-.24, -.12, -.3), (.18, -.23, .3), (.25, .13, -.2), (-.12, .27, .25))):
        m.scute((x, y, .44), (.19, .25, .12), SHALE if i % 2 else CHALK, yaw)
        m.scute((x * 1.10, y * 1.08, .36), (.20, .24, .07), ROCK, yaw)
    m.stone((-.015, .015, .37), (.115, .17, .05), DARK, -.32)
    m.seam([(-.06, -.12, .47), (.02, -.045, .47), (-.025, .045, .47), (.07, .12, .47)], .021, "c6d6b0")
    m.scute((-.17, -.24, .57), (.21, .16, .08), CHALK, -.32)


BUILDERS = (crawler, skitter, brute, titan, warden, behemoth, colossus)


def render(faces, scale):
    image = Image.new("RGBA", (CELL * AA, CELL * AA))
    pen = ImageDraw.Draw(image)
    for points, pigment in sorted(faces, key=lambda face: sum(p[2] for p in face[0]) / len(face[0])):
        polygon = [((CELL * .5 + p[0] * scale) * AA, (CELL * .5 + p[1] * scale) * AA) for p in points]
        pen.polygon(polygon, fill=(*pigment, 255))
    return image.resize((CELL, CELL), Image.Resampling.LANCZOS)


def main():
    atlas = Image.new("RGBA", (CELL * FRAMES, CELL * len(KINDS)))
    report = []
    for row, (kind, build, aspect) in enumerate(zip(KINDS, BUILDERS, ASPECTS)):
        poses = []
        for frame in range(FRAMES):
            geometry = Lithology(kind, frame * math.tau / FRAMES)
            build(geometry)
            poses.append(geometry.faces)
        # Normalize the entire cycle once. Frame-wise fitting makes planted feet slide.
        points = [p for faces in poses for polygon, _ in faces for p in polygon]
        extent = max(max(abs(p[0]) for p in points) / min(1, aspect),
                     max(abs(p[1]) for p in points) / min(1, 1 / aspect))
        scale = BODY * .5 / extent
        bounds, hashes = [], []
        for frame, faces in enumerate(poses):
            image = render(faces, scale)
            bounds.append(image.getchannel("A").point(lambda a: 255 if a > 16 else 0).getbbox())
            assert all(5 <= v <= CELL - 5 for v in bounds[-1]), (kind, frame, bounds[-1])
            hashes.append(hashlib.sha256(image.tobytes()).hexdigest())
            atlas.paste(image, (frame * CELL, row * CELL))
        assert len(set(hashes)) == FRAMES, f"{kind}: repeated locomotion poses"
        report.append({"kind": kind, "bounds": bounds, "unique_poses": len(set(hashes))})
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(OUTPUT, optimize=True)
    print(json.dumps({"atlas": str(OUTPUT.relative_to(ROOT)), "size": atlas.size,
                      "bytes": OUTPUT.stat().st_size, "sha256": hashlib.sha256(OUTPUT.read_bytes()).hexdigest(),
                      "species": report}, indent=2))


if __name__ == "__main__":
    main()
