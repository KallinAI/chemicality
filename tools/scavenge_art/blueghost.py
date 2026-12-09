"""Blueghost's smoked-glass bell, softly glowing chartreuse margin and curled oral arms."""
import math
import numpy as np
from field_forms import FieldSculpt
from sculpt import TAU, rgb, unit

m=FieldSculpt()
angles=np.arange(86)*TAU/86


def bell(t,a):
    phi=t*1.53
    k=math.sin(phi)
    flare=k**8*(.044*math.cos(7*a+.55)+.036)
    r=.266*k+flare
    return np.array([r*math.sin(a),.337+.292*math.cos(phi)+.034*k**7*math.cos(7*a+.55),
                     -.94*r*math.cos(a)])


def outward(t,a):
    return unit(np.cross(bell(t,a+.002)-bell(t,a-.002),bell(t+.002,a)-bell(t-.002,a)))

rings=[[bell(t,a) for a in angles] for t in np.linspace(.004,1,35)]
rings += [[bell(t,a)*[.958,1,.958]-[0,.014,0] for a in angles] for t in np.linspace(.993,.006,22)]
m.loft(rings,"4a6673",finish="lens")
for p,n,c,_,_ in m.parts["Body"]["lens"]:
    x,y,z=p.T
    val=.48+.15*np.sin(x*29+z*9)+.17*np.cos(y*37-z*19)+.11*n[:,1]
    slate=rgb("233242")+(rgb("65828b")-rgb("233242"))*val[:,None]
    rim=np.clip((.438-y)*8,0,1)
    c[:,:3]=slate+(rgb("c1dc79")-slate)*rim[:,None]
# The translucent dome has an irregular network of broad hexagonal cells.
for row,(t0,count,dt) in enumerate([(.27,6,.185),(.54,9,.158),(.79,12,.133)]):
    for j in range(count):
        a0=TAU*(j+.37*row)/count
        panel=[]
        for radius,h in [(1,.001),(.93,.004),(.55,.006),(.03,.007)]:
            ring=[]
            for dx,dy in [(-.96,-.17),(-.65,-.85),(.26,-.95),(.96,-.16),(.76,.65),(-.24,.95)]:
                t=t0+dy*dt*radius;a=a0+dx*.50*TAU/count*radius
                ring.append(bell(t,a)+outward(t,a)*h)
            panel.append(ring)
        color=["405d69","516c74","465866","526676"][(j+row)%4]
        m.loft(panel,color,finish="lens",bands=["819a9b",color,color])
for j in range(20):
    a=(j+.5)*TAU/20
    line=[]
    for t in np.linspace(.81,.99,12):
        phase=(t-.81)/.18
        point=bell(t,a+.035*math.sin(phase*math.pi))+outward(t,a)*.003
        rr=.0016+.0027*math.sin(phase*math.pi)
        line.append((*point,rr))
    m.filament(line,"c3dd84","lens",7)
m.filament([(*bell(1,a),.0085) for a in np.linspace(0,TAU,122)],"c6ef6a","signal",9)
# Paired button eyes sit within the dome instead of hanging underneath the bell.
for s in [-1,1]:
    t,a=.73,s*.53; p=bell(t,a);n=outward(t,a)
    u=unit(np.cross((0,1,0),n)); v=unit(np.cross(n,u));rings=[]
    for radius,h in [(1,-.002),(.94,.006),(.77,.013),(.62,.017),(.40,.022),(.05,.025)]:
        rings.append([p+u*radius*.040*math.cos(b)+v*radius*.055*math.sin(b)+n*h for b in np.arange(28)*TAU/28])
    m.loft(rings,"76855a",bands=["243541","26373b","758732","d3dc3f","ecf969"],finish="lens")
    m.oval(p+n*.025,(.013,.018,.014),"edff79","signal",14)
for j in range(5):
    a=(j+.30)*TAU/5
    dx,dz=math.sin(a),math.cos(a)
    side=np.array((dz,0,-dx))
    p=np.array((.142*dx,.348,.145*dz))
    m.joint("Tendril%d"%j,p)
    path=[]
    for t in np.linspace(0,1,32):
        rad=.068*t+.042*math.sin(t*math.pi)
        curl=.074*math.sin(t*TAU*1.15-.8)*math.sin(math.pi*.80*t)
        y=-(.260+.024*math.sin(j*2))*math.sin(t*math.pi*.57)+.060*t**5
        center=p+[dx*rad,y,dz*rad]+side*curl
        w=(.037+.019*math.sin(math.pi*t))*(1-t**2)+.002
        path.append((*center,w,w*.71))
    m.sweep(path,"9fbb58",guide=side,sides=18)
    for pts,n,c,_,_ in m.parts[m.group]["matte"]:
        y=pts[:,1]
        yellow=np.clip(-y*4+.19*n[:,1]+.13*np.sin(pts[:,0]*51),0,1)
        c[:,:3]=rgb("58784b")+(rgb("d6e96d")-rgb("58784b"))*yellow[:,None]
m.bake("blueghost")
