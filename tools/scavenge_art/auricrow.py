"""Auricrow: a small coal-feathered corvid with swept-back gold crest and primaries."""
import numpy as np
from sculpt import TAU, unit, rgb
from field_forms import FieldSculpt, tint

bird = FieldSculpt()


def plume(start, end, broad, thick, outward, gold):
    """Asymmetric pointed vane, convex around a continuous central rachis."""
    start, end = np.array(start), np.array(end)
    along = unit(end - start)
    normal = unit(np.array(outward) - along * np.dot(along, outward))
    width = unit(np.cross(normal, along))
    profile = [(0,.05,.12),(.13,.65,.78),(.37,1,1),(.60,.88,.89),(.80,.60,.60),(.95,.16,.24),(1,.012,.01)]
    rings = []
    for u, w, h in profile:
        center = start + (end-start)*u + normal*np.sin(np.pi*u)*thick*.6
        ring = []
        for a in np.arange(20)*TAU/20:
            x = np.cos(a)
            ring.append(center + width*(x*broad*w*(1+.16*x))
                        + normal*np.sin(a)*thick*h*(1-.40*abs(x)))
        rings.append(ring)
    color = "dca744" if gold else "4c4758"
    finish = "lens" if gold else "matte"
    prev = len(bird.parts[bird.group][finish])
    bird.loft(rings, color, finish)
    for p, normals, pigment, _, _ in bird.parts[bird.group][finish][prev:]:
        rel = p + bird.joints[bird.group] - start
        x = rel @ width / broad
        u = np.clip(rel @ along / np.linalg.norm(end-start),0,1)
        rib = np.exp(-abs(x)*22)
        barbs = (.5+.5*np.sin(u*77 - abs(x)*8))**4
        if gold:
            pigment[:,:3] = tint("95622b","fbd478",.20+.30*u+.25*barbs+.36*rib)
        else:
            pigment[:,:3] = tint("302c3a","797386",.18+.36*u+.15*barbs+.22*rib)


bird.oval((0,.342,.021),(.211,.259,.239),"484251",sides=32)
for layer in range(4):
    top=.492-layer*.063
    bottom=top-.103
    for k in range(15):
        a=TAU*(k+.5*(layer%2))/15
        d=np.array([np.cos(a),0,np.sin(a)])
        def breast(y):
            section=np.sqrt(max(.01,1-((y-.342)/.259)**2))
            return np.array([d[0]*.211*section,y,.021+d[2]*.239*section])
        start=breast(top)+.004*d
        end=breast(bottom)+.019*d
        plume(start,end,.044-.003*layer,.016,d,False)
bird.joint("Tail",(0,.31,.170))
for i in range(-3,4):
    plume((i*.019,.313,.157),(i*.055,.235-.012*abs(i),.565-.052*abs(i)),.042,.024,(0,1,0),abs(i)==3)
for s in [-1,1]:
    bird.joint("WingL" if s<0 else "WingR",(s*.162,.431,.015))
    bird.oval((s*.166,.37,.082),(.080,.129,.167),"3b3746")
    for row in range(3):
        for j in range(5-row):
            y=.407+.048*row-.037*j
            z=.007+.05*j
            x=s*(.199+.014*row)
            plume((x,y,z),(x+s*(.024+.010*row),y-.105+.008*j,z+.281-.033*row-.018*j),
                  .048-.004*row,.019,(s,.24,0),row!=2 or j>0)
    bird.joint("Leg%s0"%("L" if s<0 else "R"),(s*.089,.148,.016))
    bird.filament([(s*.089,.17,.029,.026),(s*.087,.102,.032,.020),(s*.098,.057,.001,.015)],"ab7a37")
    for j in [-1,0,1,2]:
        toe = np.array([s*.097,.052,0])
        end = np.array([s*(.101+.052*(j if j!=2 else .2)),.020,.077 if j==2 else -.112+.013*abs(j)])
        mid = (toe+end)/2+[0,.011,0]
        bird.filament([(*toe,.016),(*mid,.015),(*end,.010),(*(end+[0,-.012,.012 if j==2 else -.018]),.002)],"ae8042")

bird.joint("Head",(0,.483,-.066))
bird.oval((0,.560,-.087),(.186,.167,.190),"494657",sides=32)
# Lower and upper bill meet along a nearly horizontal gape, ending in a dark hook.
bird.sweep([(0,.526,-.205,.103,.038),(0,.529,-.286,.088,.031),
            (0,.518,-.351,.048,.016),(0,.511,-.382,.004,.004)],"9c692e",finish="lens",sides=22)
bird.sweep([(0,.571,-.197,.087,.047),(0,.557,-.268,.091,.042),
            (0,.544,-.326,.067,.027),(0,.526,-.373,.023,.014),(0,.504,-.388,.004,.003)],
           "e2ad4d",finish="lens",sides=22)
for s in [-1,1]:
    bird.oval((s*.066,.577,-.286),(.011,.006,.009),"64472c")
    eye=np.array([s*.114,.594,-.195])
    n=np.array([s*.64,.10,-.76])
    for dist,sz,c,fin in [(0,(.067,.057,.053),"262330","matte"),(.022,(.052,.047,.046),"228daf","lens"),
                          (.035,(.038,.035,.032),"57cbe7","signal"),(.071,(.024,.029,.018),"1f3444","lens")]:
        bird.oval(eye+n*dist,sz,c,fin)
    bird.oval(eye+n*.083+[0,.012,0],(.008,.008,.008),"d2fafe","signal",14)
    bird.sweep([(s*.056,.642,-.224,.014,.011),(s*.106,.646,-.227,.026,.018),
                (s*.149,.642,-.193,.025,.019),(s*.180,.632,-.162,.011,.008)],
               "3d3949",sides=14)
    for i in range(3):
        plume((s*.095,.622-.026*i,-.204+.025*i),(s*(.213-.012*i),.614-.047*i,-.045+.028*i),
              .032,.012,(s,.25,-.1),False)
for i in range(-3,4):
    x=i*.043
    plume((x,.663-.010*abs(i),-.198+.012*abs(i)),
          (x*1.20,.793-.031*abs(i),.025+.028*abs(i)),.039,.018,(0,.9,-.44),True)
bird.bake("auricrow")
