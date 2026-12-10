"""Mirrorpool's polished mercury mantle, single slit eye and articulated dripping streams."""
import math
import numpy as np
from sculpt import Model, TAU, rgb, unit
from woodland_shapes import finish

m=Model()
def polish(surfaces):
    # Reflected warm ground, dark horizon and lavender sky wrap across each local normal.
    for p,n,c,_,_ in surfaces:
        x,y,z=(p+m.joints[m.group]).T;nx,ny,nz=n.T
        sky=np.clip(.57+.35*ny+.10*nz+.12*np.sin(x*22+y*15),0,1)
        metal=rgb("514b65")+(rgb("daddf1")-rgb("514b65"))*sky[:,None]
        gold=np.exp(-((ny+.13+.38*np.sin(14*x-8*z))/.125)**2)
        metal+=(rgb("ddb987")-metal)*gold[:,None]*.90
        horizon=np.exp(-((ny+.30+.41*np.sin(15*z+12*x))/.11)**2)
        metal+=(rgb("4c3f52")-metal)*horizon[:,None]*.90
        highlight=np.exp(-((nx*.76+ny*.54+.32*nz-.75)/.15)**2)*.83
        c[:,:3]=metal+(rgb("f9eddc")-metal)*highlight[:,None]

def mantle(t,a):
    phi=t*1.61;s=math.sin(phi)
    wave=.030*math.cos(6*a+.24)+.012*math.sin(3*a+.7)
    front=max(0,math.cos(a))
    return np.array([s*(.307+wave*s**5)*math.sin(a),
                     .479+.235*math.cos(phi)+.027*math.cos(5*a)*s**6+.027*front*s**4,
                     -.015-(.339+.025*front)*s*math.cos(a)+.032*(1-s)])
angles=np.arange(72)*TAU/72
rings=[[mantle(t,a) for a in angles] for t in np.linspace(.005,1,37)]
rings += [[mantle(t,a)*[.935,1,.935]-[0,.013,0] for a in angles] for t in np.linspace(.994,.015,19)]
m.loft(rings,"b8b3c2",finish="alloy")
polish(m.parts["Body"]["alloy"])
# Two thin reflected horizon ribbons wrap asymmetrically across the dome.
for j,b in enumerate([.72,.83]):
    line=[]
    for a in np.linspace(-math.pi,math.pi,100):
        t=b+.052*math.sin(4*a+.23)+.031*math.cos(2*a+.25*j)
        p=mantle(t,a)
        da=mantle(t,a+.001)-mantle(t,a-.001);dt=mantle(t+.001,a)-mantle(t-.001,a)
        n=unit(np.cross(da,dt))
        r=.003+.0035*(.5+.5*math.cos(3*a+j))
        line.append((*(p+n*.0025),r,r*.75))
    m.sweep(line,["e0b687","655b72"][j],finish="alloy",sides=7)
# Ropy rolled lip and three silver gushes folded back over the mantle.
m.sweep([(*mantle(1,a),.013,.014) for a in np.linspace(0,TAU,104)],"c3afb3",sides=10,finish="alloy")
for a in [1.85,3.16,4.40]:
    path=[]
    for t in np.linspace(.17,1.0,21):
        twist=a+.31*math.sin(math.pi*t)
        p=mantle(t,twist);n=unit([math.sin(twist)*t,1-t,-math.cos(twist)*t])
        r=.007+.032*math.sin(math.pi*t)**.7
        path.append((*(p+n*(.010+.019*math.sin(t*math.pi))),r,r*.83))
    start=len(m.parts["Body"]["alloy"]);m.sweep(path,"c1b9c6",finish="alloy",sides=14)
    polish(m.parts["Body"]["alloy"][start:])

# Eye and eyelids follow the protruding brow with an elliptical cross section.
m.joint("Head",(0,.488,-.240))
p=np.array([0,.505,-.377]);n=unit([0,.07,-1])
u=np.array([-1,0,0]);v=np.cross(n,u)
rings=[]
for scale,depth in [(1.07,0),(.99,.010),(.90,.017),(.81,.019),(.61,.024),(.04,.027)]:
    ring=[]
    for a in np.arange(48)*TAU/48:
        x=math.cos(a);y=math.sin(a)*(1-.57*abs(x))
        ring.append(p+u*x*.153*scale+v*y*.061*scale+n*(depth-.079*x*x*scale*scale))
    rings.append(ring)
m.loft(rings,"2c2535",finish="lens",bands=["73616e","d5ba91","8b786f","292630","332f38"])
m.sweep([(0,.466,-.407,.002,.002),(0,.485,-.409,.011,.005),(0,.506,-.410,.016,.006),
         (0,.528,-.409,.010,.004),(0,.544,-.407,.002,.002)],"fff0c8",sides=8,finish="signal")
m.sweep([(0,.482,-.414,.001,.002),(0,.506,-.416,.005,.003),(0,.531,-.414,.001,.002)],"7f726b",sides=8)
# Curving strands broaden into drops at their ends; their circular and ribbon
# cross sections alternate to leave distinct open channels beneath the bell.
for j in range(9):
    a=(j+.38)*TAU/9
    root=mantle(.97,a)*[.82,1,.82]
    m.joint("Tendril"+str(j),root)
    radial=np.array([math.sin(a),0,-math.cos(a)])
    lateral=np.array([math.cos(a),0,math.sin(a)])
    length=[.247,.340,.387,.282,.360,.382,.284,.386,.222][j]
    path=[]
    for t in np.linspace(.006,.992,35):
        offset=.068*math.sin(t*1.95*math.pi+.46*j)*t
        swing=.083*math.sin(t*2.12*math.pi-.7)*math.sin(t*math.pi/2)*(1 if j%2 else -1)
        pos=root+radial*offset+lateral*swing+[0,-length*t,0]
        thickness=.055*(1-t)**1.52+.008+.033*math.exp(-((t-.87)/.115)**2)
        if t>.89:
            thickness*=max(.12,math.sqrt(max(0,1-((t-.89)/.110)**2)))
        path.append((*pos,thickness*(1.28 if j%3==1 else 1),thickness*.86))
    m.sweep(path,"bdb7c1",guide=lateral,finish="alloy",sides=18)
    polish(m.parts[m.group]["alloy"])
finish(m,"mirrorpool")
