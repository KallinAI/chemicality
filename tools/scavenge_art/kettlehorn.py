"""Kettlehorn's first form: a mineral lamb with clouded fleece and budding ram horns."""
import math

import numpy as np

from field_finish import shade_recesses
from sculpt import Model, TAU, rgb

m = Model()


def orb(at, radii, color, finish="matte"):
    m.orb(at, radii, color, finish=finish, sides=24, rings=14)


def fleece(at, radii, curls, amplitude, seed):
    # A single closed coat; each curl swells at its crown and folds into the
    # next over a narrow warm seam. The underlying volume stays continuous.
    rings = []
    rng = np.random.default_rng(seed)
    sites = []
    for i in range(curls):
        y = (i+.5)*2/curls-1
        r = math.sqrt(1-y*y)
        angle = 2.399963*i+rng.uniform(-.08,.08)
        sites.append([r*math.cos(angle), y, r*math.sin(angle)])
    segments = 2*round(5.6*math.sqrt(curls))
    lon = np.arange(segments)*TAU/segments
    for lat in np.linspace(-1.565,1.565,segments//2):
        normals = np.column_stack([np.cos(lat)*np.cos(lon), np.full(segments,math.sin(lat)), -np.cos(lat)*np.sin(lon)])
        scores = np.sort(normals @ np.array(sites).T, axis=1)
        gap = np.clip((scores[:,-1]-scores[:,-2])*curls*.63,0,1)
        puff = np.sqrt(gap)*(1+.16*np.sin(normals[:,0]*29+normals[:,2]*19))
        rings.append(at + (radii + amplitude*puff[:,None])*normals)
    first = len(m.parts[m.group]["matte"])
    m.loft(rings,"edd0a3")
    for positions,_,colors,_,_ in m.parts[m.group]["matte"][first:]:
        v = (positions + m.joints[m.group] - at)/radii
        d = np.linalg.norm(v,axis=1)
        crown = np.clip((d-1)*min(radii)/amplitude*1.45,0,1)
        colors[:,:3] = rgb("d5a575")+(rgb("fff0cc")-rgb("d5a575"))*crown[:,None]


def lock(at, radii, curls, amplitude, seed):
    fleece(np.array(at), np.array(radii), curls, amplitude, seed)


lock((0,.435,.078),(.225,.216,.323),49,.035,8)
lock((0,.494,-.184),(.212,.230,.177),32,.045,15)
m.joint("Tail",(0,.43,.34))
lock((0,.465,.43),(.098,.096,.115),16,.026,7)
for s in [-1,1]:
    for rear in [0,1]:
        x=s*(.133 if rear else .142)
        z=.256 if rear else -.19
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.385,z))
        lock((x,.249,z),(.071,.139,.080),20,.016,19+rear)
        orb((x,.115,z-.007),(.069,.084,.070),"d7a978")
        for toe in [-1,1]:
            m.sweep([(x+toe*.031,.012,z-.021,.029,.054),(x+toe*.028,.032,z-.031,.037,.061),
                     (x+toe*.025,.071,z-.027,.036,.049),(x+toe*.018,.094,z-.012,.024,.035)],
                    "78503a",sides=14)

m.joint("Head",(0,.595,-.228))
orb((0,.693,-.265),(.199,.177,.188),"edc497")
orb((0,.655,-.391),(.139,.090,.094),"f6d6ad")
lock((0,.814,-.226),(.218,.112,.18),30,.034,14)
for s in [-1,1]:
    # Folded ears hang well outside the brow. Nested lips open the rosy bowls.
    outline=[(-.074,.014),(-.02,.048),(.075,.030),(.160,-.032),(.146,-.074),
             (.075,-.102),(.013,-.090),(-.047,-.047)]
    rings=[]
    for scale,depth in [(.07,.04),(.75,.03),(1,0),(.87,-.018),(.66,-.019),(.31,-.008),(.04,0)]:
        ring=[(s*(.193+.048+(x-.048)*scale),.730-.02+(y+.02)*scale,
               -.247+depth+.12*x) for x,y in outline]
        rings.append(ring if s==1 else ring[::-1])
    m.loft(rings,"e6ba8c",bands=["d6a070","e8bd87","f6d6a1","e3a285","c77a64","d99782"])
    # Two short, annulated buds behind the ears distinguish the juvenile ram.
    horn=[]
    for i in range(15):
        t=i/14
        a=-.92+t*2.64
        r=(.050+.006*math.cos(t*TAU*4))*(1-.83*t)
        horn.append((s*(.169+.058*t),.772+.068*math.cos(a),-.177+.072*math.sin(a),r,r))
    m.sweep(horn,"ab865c",sides=18,bands=["aa825c" if i%3==0 else "c49b68" for i in range(14)])
    # Almond sockets follow the front plane; dark pupils retain an amber lower rim.
    x=s*.109
    orb((x,.709,-.409),(.060,.066,.032),"a57754")
    orb((x,.711,-.427),(.050,.057,.026),"362a27","lens")
    orb((x,.706,-.445),(.037,.045,.012),"db9a39","lens")
    orb((x,.716,-.452),(.030,.033,.009),"362522","lens")
    orb((x-.010,.730,-.457),(.010,.011,.006),"fff5dc","lens")
    m.sweep([(0,.654,-.481,.004,.004),(s*.017,.642,-.478,.004,.005),
             (s*.042,.645,-.475,.004,.004),(s*.056,.652,-.473,.002,.002)],"955e4a",sides=8)
    brow=[]
    for a in np.linspace(.12,math.pi-.12,14):
        width=.002+.006*math.sin(a)
        brow.append((x+.047*math.cos(a),.711+.053*math.sin(a),
                     -.448+.013*math.cos(a)*s,width,width))
    m.sweep(brow,"bc8e62",sides=9)
    orb((s*.021,.668,-.479),(.023,.011,.011),"8f614e","lens")
    for j in range(3):
        orb((s*(.056+j*.012),.668-.005*j,-.476+.007*j),(.003,.003,.003),"b58967")

orb((0,.665,-.479),(.028,.015,.012),"8f614e","lens")

for finishes in m.parts.values():
    for finish,pieces in finishes.items():
        for _,_,_,uv,_ in pieces:
            uv[:,0]=.5 if finish=="lens" else .125
shade_recesses(m)
m.save("wild-kettlehorn")
