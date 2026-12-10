"""Mossrelay's violet mantle folds around a hollow garden of luminous honey mushrooms."""
import math
import numpy as np
from sculpt import TAU, rgb
from terrestrial_studio import Studio

m=Studio()
def mantle(t,a):
    dx,dz=math.sin(a),math.cos(a)
    k=math.sin(1.55*t)
    lip=k**5
    wave=math.sin(8*a+1.7*t)
    return np.array([(.268+.036*lip*wave)*k*dx,.118+.209*math.cos(t*1.55)+.034*lip*wave,
                     .046+(.357+.030*lip*wave)*k*dz])
angles=np.arange(72)*TAU/72
for layer in range(2):
    rings=[]
    for t in np.linspace(.002,1,24):
        ring=[mantle(t,a+layer*.10)*[1-.12*layer,1,1-.12*layer]+[0,.054*layer,0] for a in angles]
        rings.append(ring[::-1])
    rim=rings[-1]
    rings.append([p*[.88,1,.88]-[0,.019,0] for p in rim])
    start=len(m.parts["Body"]["matte"])
    m.loft(rings,"946296")
    for p,n,c,_,_ in m.parts["Body"]["matte"][start:]:
        x,y,z=p.T
        fleck=.43+.19*np.cos(57*x+z*41)+.13*np.cos(39*z+22*y)+.18*n[:,1]
        c[:,:3]=rgb("79436f")+(rgb("c58ebd")-rgb("79436f"))*fleck[:,None]
    m.stroke([(*p,.005,.004) for p in rim+[rim[0]]],"deacba",sides=6)
m.joint("Head",(0,.156,-.179))
m.form([(-.405,.143,.037,.024),(-.369,.151,.092,.043),(-.314,.171,.126,.076),
        (-.240,.177,.142,.089),(-.157,.174,.103,.071)],"ab76a6")
for s in [-1,1]:
    m.eye((s*.095,.183,-.323),(s*.72,.16,-.68),.040,.029,"edaa38","6c465b")
    m.stroke([(s*.037,.195,-.359,.006,.005),(s*.089,.222,-.329,.014,.011),
              (s*.123,.219,-.294,.010,.010),(s*.125,.203,-.270,.004,.004)],"bd84ac")
    for j in range(7):
        z=-.297+.016*j
        m.oval((s*(.122+.012*math.sin(j)),.172+.011*math.cos(j),z),(.009,.006,.007),"d8aaa7",detail=10)

m.joint("Cap",(0,.274,.04))
# Three colonies emerge from beds of ochre moss, each with stems of different heights.
for patch,(x,z,y,count) in enumerate([(-.113,.088,.333,11),(.120,-.103,.312,9),(.057,.213,.271,8)]):
    m.oval((x,y,z),(.090,.031,.084),"807651")
    for j in range(count):
        a=j*2.39996;radius=.069*math.sqrt(j/count)
        dx,dz=radius*math.cos(a),radius*math.sin(a)
        h=.042+.080*(1-j/count)+.020*math.sin(j*3)
        cx,cz=x+dx*1.18,z+dz*1.2
        m.stroke([(x+dx,y+.006,z+dz,.009,.009),(x+dx*1.05,y+.40*h,z+dz,.008,.007),
                  (cx,y+h,cz,.006,.006)],"cd9d42",sides=8)
        width=.016+.023*(1-j/count)
        m.stroke([(cx,y+h-.004,cz,width*.64,width*.64),(cx,y+h,cz,width,width),
                  (cx,y+h+.010,cz,width*.85,width*.85),(cx,y+h+.018,cz,.003,.003)],
                 "e2ac43",sides=16,bands=["ac752e","e8b640","ffe38c"],finish="signal")
m.write("mossrelay")
