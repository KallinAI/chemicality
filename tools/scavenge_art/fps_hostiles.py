"""Author the FPS mineral organisms on the shipped rigid skeletons (stdlib only).

Run from the repository: python3 tools/scavenge_art/fps_hostiles.py
Metres, Y up, forward -Z. Original skeleton nodes and inverse binds are retained.
Vertex RGB is linear mineral pigment; alpha records fresh fracture exposure.
The brute's unskinned third mesh is a peristaltic foot lobe, instanced at runtime.
"""

import copy
import json
import math
import random
import struct
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "assets/art/scavenge"
TAU = math.tau
BASALT, SLATE, QUARTZ, SEAM = range(4)
DARK = "363c3a"
ROCK = "555e58"
SHALE = "72796d"
CHALK = "8e9382"
MICA = "b7b8a6"
# Pigment follows the layers through the limbs as well as the carapace.
STRATA = {
    "crawler": ("172b30", "235255", "468881", "88b8a3", "d4ead1"),
    "skitter": ("331e29", "723435", "b6472b", "e8a852", "fff1c4"),
    "brute": ("2a1e27", "5b3030", "974634", "dda567", "ffe1ad"),
    "titan": ("151928", "292844", "504767", "968497", "d0c5dc"),
}
VEINS = {"crawler": "ff9c38", "skitter": "ffdc67", "brute": "ff6336", "titan": "68eff0"}


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def mul(a, k):
    return tuple(x * k for x in a)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


def norm(a):
    return mul(a, 1 / max(math.sqrt(dot(a, a)), 1e-10))


def lerp(a, b, t):
    return add(a, mul(sub(b, a), t))


def linear(hex_color):
    rgb = [int(hex_color[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return tuple(v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in rgb)


def load_glb(path):
    data = path.read_bytes()
    size = struct.unpack_from("<I", data, 12)[0]
    return json.loads(data[20:20+size]), data[28+size:]


class Organism:
    def __init__(self, kind):
        self.kind = kind
        self.palette = dict(zip((DARK, ROCK, SHALE, CHALK, MICA), STRATA[kind]))
        version = 2 if kind == "crawler" else 3
        self.original, self.source_buffer = load_glb(ART / f"{kind}-v{version}.glb")
        self.joints = self.original["skins"][0]["joints"]
        self.bones = {self.original["nodes"][n]["name"]: i for i, n in enumerate(self.joints)}
        self.parts = defaultdict(list)
        self.bone = "Shell" if kind == "crawler" else "Chassis"
        self.body = self.bone
        self.mesh = 0
        self.rng = random.Random(671 + ["crawler", "skitter", "brute", "titan"].index(kind))

    def at(self, bone):
        p = self.original["nodes"][self.joints[self.bones[bone]]].get("translation", (0, 0, 0))
        return (p[0], p[2], -p[1])

    def face(self, points, color, material=BASALT, exposure=0.0, outward=None, softness=0.0, center=None):
        normal = norm(cross(sub(points[1], points[0]), sub(points[2], points[0])))
        if outward is not None and dot(normal, outward) < 0:
            points = list(reversed(points))
            normal = mul(normal, -1)
        normals = [norm(lerp(normal, norm(sub(p, center)), softness)) if center is not None else normal for p in points]
        pigment = mul(linear(self.palette.get(color, color)), self.rng.uniform(.92, 1.04))
        self.parts[self.mesh, material].append((points, normals, (*pigment, exposure), self.bones[self.bone]))

    def stone(self, center, half, color=ROCK, material=BASALT, axis=(0, 1, 0), lean=.0, sides=11, layers=6, cleft=.0):
        """Eroded cleavage planes with correlated distortion, not independent triangle noise."""
        up = norm(axis)
        right = norm(cross(up, (0, 0, 1) if abs(up[2]) < .9 else (1, 0, 0)))
        front = cross(right, up)
        phase = self.rng.uniform(0, TAU)
        angles = [i*TAU/sides + self.rng.uniform(-.10, .10) for i in range(sides)]
        lobes = [1 + .17*math.sin(a*3+phase) + .085*math.sin(a*5-phase) for a in angles]
        rings = []
        for j in range(layers+1):
            t = j/layers
            h = 2*t-1
            radius = max(.09, math.sin(math.pi*t)**.52)
            # A step across a bedding plane makes a real ledge and recessed shadow.
            radius *= 1 - cleft if j == layers//2 else 1
            ring = []
            for i, a in enumerate(angles):
                radial = radius * lobes[i] * (1 + .06*math.sin(j*1.7+i*2.3+phase))
                x = half[0]*(min(.72, math.cos(a)*radial) + lean*h)
                z = half[2]*(max(-.80, math.sin(a)*radial) + .13*math.sin(h*2+phase))
                y = half[1]*(h + .085*math.sin(a*2+phase)*math.sin(math.pi*t))
                ring.append(add(center, add(mul(up,y), add(mul(right,x), mul(front,z)))))
            rings.append(ring)
        for j in range(layers):
            for i in range(sides):
                quad = [rings[j][i], rings[j][(i+1)%sides], rings[j+1][(i+1)%sides], rings[j+1][i]]
                mid = mul(tuple(map(sum, zip(*quad))), .25)
                exposure = .45 if j in (1, layers-2) else .08
                self.face(quad, color, material, exposure, sub(mid,center), .16, center)
        for ring in (rings[0], rings[-1]):
            mid = mul(tuple(map(sum, zip(*ring))), 1/sides)
            self.face(ring,color,material,.25,sub(mid,center))

    def fiber(self, points, radius, color=DARK, material=BASALT, sides=7):
        """Fibrous mineral ligaments bow between contacts and taper into the shell."""
        rings = []
        for j, p in enumerate(points):
            axis = norm(sub(points[min(j+1,len(points)-1)], points[max(0,j-1)]))
            right = norm(cross(axis, (0,1,0) if abs(axis[1]) < .9 else (1,0,0)))
            front = cross(axis,right)
            r = radius*(.62+.38*math.sin(math.pi*j/(len(points)-1)))
            rings.append([add(p,add(mul(right,math.cos(i*TAU/sides)*r),mul(front,math.sin(i*TAU/sides)*r*.73))) for i in range(sides)])
        for j in range(len(rings)-1):
            center = lerp(points[j],points[j+1],.5)
            for i in range(sides):
                q = [rings[j][i],rings[j][(i+1)%sides],rings[j+1][(i+1)%sides],rings[j+1][i]]
                self.face(q,color,material,.12,sub(lerp(q[0],q[2],.5),center),.26,center)
        self.face(rings[0],color,material,outward=sub(points[0],points[1]))
        self.face(rings[-1],color,material,outward=sub(points[-1],points[-2]))

    def seam(self, points, width=.006):
        previous = self.mesh
        self.mesh = 1
        self.fiber(points, width, "ffecd1", SEAM, 5)
        self.mesh = previous

    def lamina(self, center, half, color=SHALE, tilt=(0,1,0), layers=3):
        self.stone(center,half,color,SLATE,tilt,.27,13,6,.10)
        # Smaller off-axis flakes break the cleavage lip without stacking concentric discs.
        for i in range(layers-1):
            offset = (half[0]*(.24 if i%2 else -.30), -half[1]*(.34+i*.20), half[2]*(.18-i*.28))
            size = (half[0]*.72,half[1]*.31,half[2]*.76)
            self.stone(add(center,offset),size,ROCK,SLATE,tilt,-.12,9,4,.0)

    def inclusions(self, center, count, spread, scale=.02):
        for _ in range(count):
            p = add(center, tuple(self.rng.uniform(-s,s) for s in spread))
            self.stone(p, (scale*self.rng.uniform(.6,1.5),scale*.22,scale*self.rng.uniform(.8,2)),
                       MICA,QUARTZ,axis=(.3,1,.2),sides=5,layers=3)

    def leg(self, index, scale=1.0, heavy=False):
        names = [f"Leg{index}{part}" for part in ["Upper","Lower","Foot"]]
        a,b,c = [self.at(n) for n in names]
        side = -1 if a[0] < 0 else 1
        self.bone = names[0]
        for i in range(3):
            offset = (side*(i-1)*.015*scale,.013*scale,0)
            self.fiber([add(a,offset),add(lerp(a,b,.46),add(offset,(side*.028*scale,.026*scale,.01))),add(b,offset)],.015*scale,ROCK)
        self.stone(lerp(a,b,.43),(.059*scale,math.sqrt(dot(sub(b,a),sub(b,a)))*.49,.044*scale),SHALE,SLATE,sub(b,a),.26,9,5)
        self.stone(add(b,(side*.009*scale,.0,.0)),(.054*scale,.064*scale,.049*scale),ROCK,axis=sub(b,a),sides=9,layers=5,lean=.3)
        self.bone = names[1]
        axis = sub(c,b)
        midpoint = add(lerp(b,c,.48),(side*.031*scale,0,-.016*scale))
        self.fiber([b,midpoint,c],.037*scale,ROCK)
        length = math.sqrt(dot(axis,axis))
        self.stone(lerp(b,c,.47),(.055*scale,length*.52,.049*scale),ROCK,SLATE,axis,.26,11,7,.06)
        self.stone(add(lerp(b,c,.29),(side*.032*scale,0,-.022*scale)),
                   (.046*scale,length*.28,.042*scale),SHALE,SLATE,axis,-.25,9,5,.10)
        for i in range(2):
            offset=(side*.042*scale,0,(i-.5)*.026*scale)
            self.fiber([add(b,offset),add(midpoint,offset),add(c,mul(offset,.3))],.009*scale,SHALE)
        self.bone = names[2]
        # The pad remains centered on the original contact, with its underside at ground level.
        pad_height = min(c[1]*.78,.045*scale)
        self.stone(add(c,(0,-c[1]+pad_height,.0)),(.080*scale,pad_height,.096*scale),ROCK,sides=10,layers=4)
        for s in [-1,1]:
            self.stone(add(c,(s*.043*scale,-c[1]+pad_height*.8,-.063*scale)),(.028*scale,pad_height*.8,.070*scale),SHALE,SLATE,axis=(s*.25,1,-.2),sides=7,layers=4)
        self.bone = self.body

    def export(self):
        doc = {"asset":{"version":"2.0","generator":"Chemicality living lithology FPS author"},
               "scenes":copy.deepcopy(self.original["scenes"]),"scene":0,"nodes":copy.deepcopy(self.original["nodes"]),
               "skins":copy.deepcopy(self.original["skins"]),"meshes":[],"materials":[],"bufferViews":[],"accessors":[]}
        binary = bytearray()

        def accessor(rows,component,kind,bounds=False,normalized=False):
            while len(binary)%4: binary.append(0)
            count = len(rows)
            flat = [v for row in rows for v in row] if kind != "SCALAR" else rows
            packed = struct.pack("<"+str(len(flat))+{5126:"f",5123:"H",5121:"B"}[component],*flat)
            view = len(doc["bufferViews"])
            doc["bufferViews"].append({"buffer":0,"byteOffset":len(binary),"byteLength":len(packed)})
            binary.extend(packed)
            a = {"bufferView":view,"componentType":component,"count":count,"type":kind}
            if normalized:
                a["normalized"] = True
            if bounds:
                a["min"] = list(map(min,zip(*rows)))
                a["max"] = list(map(max,zip(*rows)))
            doc["accessors"].append(a)
            return len(doc["accessors"])-1

        for name, rough in [("FPS basalt mineral", .88), ("FPS cleaved slate mineral", .79),
                            ("FPS quartz inclusion mineral", .47), ("FPS stress seam", .63)]:
            material = {"name": name, "pbrMetallicRoughness": {
                "baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": rough}}
            if "seam" in name:
                material["emissiveFactor"] = list(linear(VEINS[self.kind]))
                material["pbrMetallicRoughness"]["baseColorFactor"] = [*linear(VEINS[self.kind]), 1]
            doc["materials"].append(material)
        mesh_count = 3 if self.kind == "brute" else 2
        statistics=[]
        for mesh_index in range(mesh_count):
            primitives=[]
            for (mesh,material),faces in sorted(self.parts.items()):
                if mesh != mesh_index: continue
                positions,normals,colors,joints,weights,indices = [],[],[],[],[],[]
                for points,face_normals,color,bone in faces:
                    start=len(positions)
                    for p,normal in zip(points,face_normals):
                        positions.append(p); normals.append(normal)
                        colors.append(tuple(round(min(v, 1) * 65535) for v in color))
                        joints.append((bone,0,0,0)); weights.append((255,0,0,0))
                    for i in range(1,len(points)-1): indices.extend((start,start+i,start+i+1))
                attributes={"POSITION":accessor(positions,5126,"VEC3",True),"NORMAL":accessor(normals,5126,"VEC3"),"COLOR_0":accessor(colors,5123,"VEC4",normalized=True)}
                if mesh < 2:
                    attributes["JOINTS_0"]=accessor(joints,5121,"VEC4")
                    attributes["WEIGHTS_0"]=accessor(weights,5121,"VEC4",normalized=True)
                primitives.append({"attributes":attributes,"indices":accessor(indices,5123,"SCALAR"),"material":material})
                statistics.append({"mesh":mesh,"material":material,"triangles":len(indices)//3,"vertices":len(positions)})
            doc["meshes"].append({"name":["Lithic organism", "Living stress seams", "Locomotor lobe"][mesh_index],"primitives":primitives})
        original_accessor=self.original["accessors"][self.original["skins"][0]["inverseBindMatrices"]]
        original_view=self.original["bufferViews"][original_accessor["bufferView"]]
        offset=original_view.get("byteOffset",0)+original_accessor.get("byteOffset",0)
        matrices=[struct.unpack_from("<16f",self.source_buffer,offset+i*64) for i in range(len(self.joints))]
        doc["skins"][0]["inverseBindMatrices"]=accessor(matrices,5126,"MAT4")
        while len(binary)%4: binary.append(0)
        doc["buffers"]=[{"byteLength":len(binary)}]
        encoded=json.dumps(doc,separators=(",",":")).encode()
        encoded+=b" "*((-len(encoded))%4)
        output=struct.pack("<4sII",b"glTF",2,28+len(encoded)+len(binary))+struct.pack("<I4s",len(encoded),b"JSON")+encoded+struct.pack("<I4s",len(binary),b"BIN\0")+binary
        path=ART/f"fps-{self.kind}-v1.glb"
        path.write_bytes(output)
        return {"kind":self.kind,"bytes":len(output),"triangles":sum(s["triangles"] for s in statistics),"surfaces":len(statistics),"bones":len(self.joints),"parts":statistics}


def crawler():
    m = Organism("crawler")
    m.stone((0,.46,.03),(.29,.11,.40),DARK,sides=13)
    # Offset shale scales overlap tailward; the split prow opens around the spit aperture.
    for i,(z,w,y) in enumerate([(.28,.24,.53),(.12,.29,.60),(-.05,.28,.63),(-.22,.23,.61)]):
        m.lamina(((-1)**i*.025,y,z),(w,.072,.19),[ROCK,SHALE,CHALK,SHALE][i],(.10,1,.18),3)
    m.lamina((-.087,.565,-.38),(.145,.064,.20),SHALE,(-.25,1,-.25),3)
    m.lamina((.11,.548,-.40),(.12,.056,.18),ROCK,(.35,1,-.16),2)
    m.stone((-.015,.50,-.43),(.089,.047,.105),DARK,sides=9,layers=4)
    # Branching amber pores trace the split where the spitting sac opens.
    for s in [-1,1]:
        m.stone((s*.095,.535,-.54),(.09,.066,.059),DARK,axis=(s*.24,1,.12),sides=8,layers=4)
        m.seam([(s*.024,.523,-.58),(s*.078,.554,-.598),(s*.138,.558,-.581)],.026)
        m.seam([(s*.052,.53,-.58),(s*.058,.499,-.587),(s*.085,.485,-.572)],.012)
        for i in range(3):
            z = -.25 + i*.165
            m.stone((s*(.19+i*.03),.59,z),(.058,.135,.069),CHALK if i==0 else SHALE,SLATE,
                    (s*.6,1,1.3),sides=7,layers=4,cleft=.09)
            m.seam([(s*.08,.66,z-.055),(s*.175,.659,z),(s*.23,.606,z+.03)],.010)
    m.seam([(-.04,.64,-.42),(-.012,.69,-.28),(.03,.712,-.09),(.002,.68,.105)],.012)
    m.inclusions((.02,.671,-.03),7,(.17,.012,.10),.014)
    for s in [-1,1]:
        for i in range(4):
            m.fiber([(s*.23,.43,.20-i*.12),(s*.32,.46,.15-i*.12),(s*.34,.40,.10-i*.12)],.013,ROCK)
    for i in range(6):
        m.leg(i,1.0)
    return m


def skitter():
    m = Organism("skitter")
    m.stone((.015,.345,.01),(.14,.085,.30),DARK,sides=11)
    m.lamina((-.05,.425,-.095),(.115,.084,.29),CHALK,(-.36,1,-.12),3)
    m.lamina((.073,.386,.035),(.082,.056,.23),ROCK,(.45,1,.20),2)
    m.stone((-.022,.423,-.30),(.076,.071,.103),SHALE,SLATE,(-.35,1,-.3),.34,sides=9,layers=5)
    for s in [-1,1]:
        # Forked sensory whiskers cup the ground on each stride.
        m.fiber([(s*.045,.45,-.325),(s*.15,.51,-.34),(s*.235,.58,-.24)],.022,DARK)
        m.seam([(s*.108,.5,-.35),(s*.161,.535,-.332),(s*.24,.59,-.233)],.014)
        m.seam([(s*.012,.451,-.402),(s*.065,.446,-.386),(s*.085,.414,-.351)],.019)
    for i in range(3):
        m.leg(i,.84 if i==2 else 1.02)
    m.bone = "Dorsal"
    # A lopsided split fin flexes with the banking bone, without a vertical crystal crown.
    m.lamina((-.058,.52,.14),(.066,.055,.245),SHALE,(-.68,1,.50),3)
    m.lamina((-.104,.583,.22),(.047,.032,.145),CHALK,(-.78,1,.63),2)
    m.fiber([(.02,.425,.15),(-.05,.49,.24),(-.10,.59,.31)],.018,ROCK)
    for s in [-1,1]:
        m.stone((s*.106,.531,.074),(.049,.242,.078),SHALE,SLATE,(s*.43,.78,1),sides=8,layers=5)
        m.stone((s*.154,.602,.177),(.041,.124,.06),"ffdc99",QUARTZ,(s*.44,.8,1),sides=7,layers=4)
        m.seam([(s*.126,.54,.01),(s*.16,.612,.095),(s*.19,.664,.188)],.011)
    m.inclusions((-.08,.59,.17),4,(.027,.012,.07),.011)
    return m


def brute():
    m = Organism("brute")
    m.stone((0,.49,.03),(.42,.23,.54),DARK,sides=14,layers=7)
    for s in [-1,1]:
        m.stone((s*.32,.50,.05),(.25,.27,.50),ROCK,lean=s*.15,sides=13,layers=7,cleft=.07)
        for i in range(4):
            m.lamina((s*(.27+.025*math.sin(i)),.65+.03*math.sin(i),.37-i*.24),(.25,.09,.23),SHALE if i%2 else ROCK,(s*.32,1,.1),2)
    m.lamina((-.025,.79,.16),(.32,.10,.37),CHALK,(.14,1,.18),3)
    m.lamina((.055,.84,-.12),(.24,.075,.25),SHALE,(-.17,1,-.2),2)
    # Feeding lobes are low cleaved roots; their pivots preserve the existing charge brace.
    for s in [-1,1]:
        m.bone = "PlowL" if s<0 else "PlowR"
        m.stone((s*.28,.39,-.54),(.23,.21,.25),ROCK,axis=(s*.35,1,.35),sides=12,layers=6,cleft=.09)
        m.stone((s*.318,.49,-.70),(.172,.112,.154),SHALE,SLATE,(s*.68,1,-.28),sides=11,layers=5)
        m.stone((s*.42,.426,-.74),(.081,.222,.085),MICA,QUARTZ,(s*.62,1,.1),sides=8,layers=5,cleft=.13)
        m.seam([(s*.105,.49,-.67),(s*.21,.52,-.827),(s*.314,.50,-.863),(s*.40,.451,-.81)],.022)
        m.lamina((s*.30,.265,-.66),(.23,.092,.20),CHALK,(s*.2,1,-.55),3)
        for j in range(3):
            m.stone((s*(.18+j*.095),.15,-.68-j*.02),(.065,.073,.12),SHALE,SLATE,axis=(s*.25,1,-.3),sides=8,layers=4)
    m.bone = m.body
    for s in [-1,1]:
        m.stone((s*.188,.65,-.466),(.202,.135,.16),CHALK,SLATE,(s*.41,1,-.22),sides=11,layers=5)
        m.seam([(s*.015,.567,-.597),(s*.108,.60,-.626),(s*.188,.596,-.629),(s*.33,.656,-.58)],.027)
        m.seam([(s*.22,.72,-.471),(s*.295,.782,-.31),(s*.373,.75,-.21)],.016)
    m.inclusions((-.025,.861,.05),8,(.22,.02,.23),.022)
    m.mesh = 2
    m.stone((0,.035,0),(.158,.079,.122),ROCK,sides=10,layers=5,cleft=.10)
    m.lamina((.018,.080,-.025),(.126,.029,.102),SHALE,(.27,1,-.1),2)
    return m


def titan():
    m = Organism("titan")
    # The hollow carapace overhangs the limbs, with a fracture offset from the body axis.
    for side in [-1,1]:
        m.stone((side*.28,1.51,.29),(.30,.36,.52),DARK,axis=(side*.20,1,.35),sides=15,layers=8,cleft=.08)
        for j in range(3):
            z = -.14+j*.29
            m.lamina((side*(.28+.05*math.sin(j)),1.73+.08*math.sin(j),z),(.29,.16,.34),
                     ROCK if j%2 else SHALE,(side*.64,1,.28),3)
    m.lamina((-.12,1.98,.12),(.42,.16,.51),CHALK,(-.25,1,.25),3)
    m.lamina((.16,1.91,.40),(.30,.12,.39),ROCK,(.45,1,.45),2)
    # Cleavage crosses the front diagonally; there is no symmetric brow, mouth, or jaw.
    m.lamina((-.19,1.67,-.31),(.33,.25,.24),SHALE,(-.65,1,-.2),3)
    m.lamina((-.27,1.43,-.29),(.23,.17,.25),ROCK,(-.25,1,-.3),2)
    m.lamina((.32,1.55,-.25),(.17,.24,.22),ROCK,(.55,1,-.15),2)
    m.stone((.045,1.56,.12),(.20,.30,.15),DARK,sides=12,layers=7,cleft=.12)
    m.fiber([(-.12,1.23,-.10),(-.09,1.43,-.08),(.08,1.64,-.06),(.12,1.76,.02)],.019,ROCK)
    m.fiber([(.25,1.24,-.03),(.18,1.41,-.09),(.08,1.50,-.04)],.017,ROCK)
    # The fault carries light diagonally up through the overhanging plates.
    m.seam([(-.17,1.258,-.34),(-.034,1.414,-.502),(.103,1.542,-.523),
            (.145,1.705,-.521),(.251,1.843,-.356),(.324,1.93,-.208)],.043)
    m.seam([(.104,1.54,-.535),(.201,1.601,-.499),(.334,1.612,-.496),(.443,1.71,-.405)],.022)
    m.seam([(-.042,1.418,-.518),(-.203,1.527,-.539),(-.31,1.561,-.56),(-.42,1.686,-.481)],.023)
    for s in [-1,1]:
        for i in range(3):
            x, y, z = s*(.405+.029*i), 1.69+.062*i, -.085+.279*i
            m.stone((x,y,z),(.112,.307,.161),SHALE if i!=1 else CHALK,SLATE,
                    (s*.58,1,.42),sides=8,layers=5,cleft=.13)
            m.seam([(x+s*.09,y,z-.104),(x+s*.14,y+.126,z-.052),(x+s*.135,y+.205,z+.021)],.017)
    m.inclusions((-.12,2.09,.04),8,(.23,.015,.27),.021)
    for i in range(4):
        m.leg(i,2.25 if i<2 else 1.9,True)
    m.bone = "Exhaust"
    # The rear shell fold keeps the original appendage's articulated stress response.
    m.lamina((.015,1.73,.67),(.30,.17,.29),SHALE,(.13,1,.65),3)
    m.lamina((-.10,1.84,.65),(.20,.10,.25),ROCK,(-.25,1,.65),2)
    m.seam([(-.05,1.71,.89),(.0,1.73,.92),(.035,1.70,.91)],.005)
    return m


if __name__ == "__main__":
    print(json.dumps([build().export() for build in [crawler,skitter,brute,titan]],indent=2))
