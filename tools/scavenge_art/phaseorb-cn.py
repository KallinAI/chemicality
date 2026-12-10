"""Copernicium's small stellar core rotates inside an iridescent six-bladed wreath."""
import math
import numpy as np
from field_forms import FieldSculpt
from woodland_shapes import oval
from sculpt import TAU,rgb,unit

m=FieldSculpt(); cy=.422
def nebula(x,y,z,seed):
    clouds=np.sin(x*24+y*18+2*np.sin(z*18+seed))+np.cos(y*39-z*25)
    mist=np.clip(.45+.25*clouds+.18*np.sin(x*51-z*48+seed),0,1)
    base=rgb("534477")+(rgb("a38bc3")-rgb("534477"))*mist[:,None]
    fire=np.exp(-(np.sin(x*32+z*41+y*19+1.8*np.cos(y*29))*4.3)**2)*.57
    return base+(rgb("e9c9c9")-base)*fire[:,None]
m.oval((0,cy,0),(.220,.216,.132),"31535d","alloy",32)
for j in range(6):
    a=j*TAU/6+.12
    # Split each wrapping turquoise socket with a fine platinum channel.
    line=[]
    for t in np.linspace(0,1,19):
        b=a+.69*t;r=.171+.032*math.sin(math.pi*t)
        line.append((r*math.cos(b),cy+r*math.sin(b),-.085-.034*math.sin(math.pi*t),.005))
    m.filament(line,"65c6c1","signal",8)
def crescent(j,rear):
    a=j*TAU/6+.28*rear; radial=np.array([math.cos(a),math.sin(a),0]);side=np.array([-math.sin(a),math.cos(a),0])
    direction=1 if not rear else -1
    levels=[]
    for t in np.linspace(.003,.998,28):
        angle=.18+1.86*t
        p=np.array([0,cy,0])+radial*(.173+.112*math.sin(angle))+side*direction*(-.112+.243*t)
        p[2]=(.080 if rear else -.069)+(.057 if rear else -.057)*math.sin(math.pi*t)
        d=unit(radial*.112*1.86*math.cos(angle)+side*direction*.243)
        n=np.array([0,0,1 if rear else -1]);u=unit(np.cross(n,d))
        w=(.078+.024*math.sin(t*math.pi))*(1-t**1.5)*math.sin(t*math.pi)**.35
        # The concave cutting edge advances into the next socket while its convex
        # outer edge closes over the pod's waist.
        ring=[]
        for k in range(18):
            b=k*TAU/18;c=math.cos(b)
            ring.append(p+u*w*c+n*w*(.46*math.sin(b)+.18*c*c))
        levels.append(ring)
    start=len(m.parts["Body"]["lens"]);m.loft(levels,"a58bb8",finish="lens")
    for v,n,c,_,_ in m.parts["Body"]["lens"][start:]:
        x,y,z=v.T;c[:,:3]=nebula(x,y,z,j+rear)
    for k in [0,9]:
        m.filament([(*r[k],.0012+.0027*math.sin(i/(len(levels)-1)*math.pi)) for i,r in enumerate(levels)],
                   "c2a8c5","lens",6)
for rear in [0,1]:
    for j in range(6):crescent(j,rear)
# The aft side carries a smaller star map, framed by the same turquoise gimbal.
oval(m,(0,cy,.098),(.145,.142,.064),"7a6699","lens",36,
     paint=lambda v,n:nebula(v[:,0]*.15,v[:,1]*.14,v[:,2]*.09,3))
for j in range(3):
    a=j*TAU/3+.15
    line=[]
    for t in np.linspace(.01,.99,24):
        b=a+t*1.89;r=.133-.032*math.sin(t*math.pi)
        line.append((r*math.cos(b),cy+r*math.sin(b),.098+.065*math.sqrt(1-(r/.144)**2),.0025))
    m.filament(line,"90b4ca","alloy",8)
m.joint("Head",(0,cy,-.104))
oval(m,(0,cy,-.111),(.147,.144,.119),"9878b1","lens",42,
     paint=lambda v,n:nebula(v[:,0]*.15,v[:,1]*.14,v[:,2]*.12,2))
for s in [-1,1]:
    c=np.array([s*.077,cy-.009,-.208]);n=unit((s*.51,.03,-.86));u=unit(np.cross((0,1,0),n));v=np.cross(n,u)
    rings=[]
    for scale,depth in [(1.13,-.003),(1.04,.001),(.94,.003),(.77,.006),(.46,.008),(.03,.009)]:
        rings.append([c+u*math.cos(a)*.031*scale+v*math.sin(a)*.021*scale+n*depth
                      for a in np.arange(32)*TAU/32])
    m.loft(rings,"0f1027",finish="lens",bands=["956d9f","403045","111128","18203f","354664"])
    m.oval(c+n*.010-u*.007+v*.004,(.004,.004,.004),"9feafa","signal",12)
for j in range(22):
    a=j*2.39996;lat=.44+.54*math.sin(j*2.81)
    p=np.array([math.cos(lat)*math.sin(a),math.sin(lat),-math.cos(lat)*math.cos(a)])
    pos=np.array([0,cy,-.111])+p*[.149,.146,.121]
    r=.0017+.0012*(j%3)
    m.oval(pos,(r,r,r),"e6d7f5","signal",10)
m.bake("phaseorb-cn")
