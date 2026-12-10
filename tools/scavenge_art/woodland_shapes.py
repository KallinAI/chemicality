"""Small anatomical details and pigment tools used in the woodland sculpts."""
import math
import numpy as np
from sculpt import TAU, rgb, unit
from field_finish import save_field_sculpt


def oval(m, center, radii, color, finish="matte", detail=24, paint=None):
    pieces = m.parts[m.group][finish]
    first = len(pieces)
    m.orb(center, radii, color, finish=finish, sides=detail, rings=max(10,detail//2))
    if paint:
        for p, normals, colors, _, _ in pieces[first:]:
            local = (p + m.joints[m.group] - center) / radii
            colors[:,:3] = paint(local, normals)


def blend(base, accent, factor):
    return base + (accent-base)*np.clip(factor,0,1)[:,None]


def lock(m, sections, color, **kwargs):
    m.sweep(sections, color, sides=kwargs.pop("sides",18), **kwargs)


def eyes(m, center, normal, width, height, iris, pupil="231927", sclera="5d4146", slit=.55):
    """Sculpt the eyelid rim and bowed cornea in the facial surface's tangent plane."""
    c, n = np.array(center), unit(normal)
    lateral = unit(np.cross((0,1,0), n))
    vertical = unit(np.cross(n, lateral))
    rings = []
    stages=[(1,.001,1),(.94,.007,1),(.84,.014,1),(.68,.020,1),(.54,.025,slit),(.02,.029,slit)]
    for scale,d,aspect in stages:
        ring=[]
        for a in np.linspace(0,TAU,40,endpoint=False):
            x=width*scale*math.cos(a)*aspect
            y=height*scale*math.sin(a)*(1-.19*abs(math.cos(a)))
            ring.append(c+n*d+lateral*x+vertical*y)
        rings.append(ring)
    m.loft(rings,pupil,finish="lens",bands=[sclera,pupil,iris,iris,pupil])
    oval(m,c+n*.031-lateral*width*.19+vertical*height*.32,(.011,.014,.010),"fff1e8","signal",14)


def ears(m, side, center, height, width, exterior, lining, trim, pointed=True):
    """Nested, concave shells with a dark rim and lighter folds near the base."""
    profile=[(-.94,-.08),(-1,.30),(-.66,.65),(.02,.96),(.37,1.03),(.64,.87),(.95,.47),(.90,.07),(.39,-.09)]
    if not pointed:
        profile=[(-.91,-.08),(-1,.31),(-.83,.69),(-.46,.93),(-.02,1.0),(.52,.91),(.92,.66),(1,.28),(.81,-.04)]
    cx,cy,cz=center
    rings=[]
    for scale,depth in [(.1,.066),(.74,.055),(1,.002),(.96,-.022),(.76,-.024),(.55,.003),(.10,.021)]:
        pts=[]
        for x,y in profile:
            dx=width*scale*x
            dy=height*(.43+(y-.43)*scale)
            pts.append((side*(cx+dx+.24*dy),cy+dy,cz+depth+.17*dy+.24*dx))
        rings.append(pts if side>0 else pts[::-1])
    m.loft(rings,exterior,bands=[exterior,exterior,trim,exterior,lining,lining])
    for j in range(3):
        x=side*(cx+(j-1)*width*.34)
        lock(m,[(x,cy+.02,cz-.018,.012,.013),(x+side*.008,cy+.07,cz-.023,.015,.011),
                (x+side*.015,cy+height*(.30+.08*j),cz+.003,.001,.002)],"e2c7cc",sides=8)


def paw(m,x,y,z,width,length,base,tip):
    oval(m,(x,y,z),(width,.052,length),base)
    for k in [-1,0,1]:
        oval(m,(x+k*width*.49,y-.018,z-length*.68+abs(k)*.009),(width*.32,.029,length*.42),tip,detail=16)


def cat_face(m,width,y,z,nose,cream):
    for s in [-1,1]:
        oval(m,(s*width*.53,y,z),(width*.69,.047,.057),cream)
        lock(m,[(0,y+.002,z-.050,.004,.004),(s*.015,y-.014,z-.053,.004,.004),
                (s*.039,y-.015,z-.048,.003,.003),(s*.055,y-.009,z-.043,.001,.001)],"49323b",sides=8)
        for j in range(3):
            m.sweep([(s*.056,y+.013-j*.008,z-.043+j*.004,.0016,.0017),
                     (s*.113,y+.017-j*.010,z-.042+j*.004,.0015,.0014),
                     (s*(.206-.019*j),y+.028-j*.015,z-.025+j*.004,.0005,.0005)],"d5c5cc",sides=6)
    lock(m,[(0,y+.012,z-.049,.014,.013),(0,y+.030,z-.054,.031,.021),
            (0,y+.041,z-.051,.028,.016),(0,y+.045,z-.045,.014,.010)],nose,finish="lens",sides=16)


def finish(m, name, joint_parents=None):
    save_field_sculpt(m, name, joint_parents=joint_parents, signal=.66)
