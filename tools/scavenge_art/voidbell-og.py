"""Voidbell's midnight hood shelters a triangular constellation of eyes and eight luminous veils."""
import math
import numpy as np
from field_forms import FieldSculpt
from sculpt import TAU,rgb,unit

m=FieldSculpt()
def night(p,seed):
    x,y,z=p.T
    u=19*x+13*y+1.7*np.sin(z*28+seed);v=21*z-14*y+1.3*np.cos(x*21)
    hot=np.exp(-np.square(np.sin(u+v)*3.1))*.57
    val=.48+.23*np.cos(u-v)+.20*np.sin(1.6*v+.7*u)
    base=rgb("43245e")+(rgb("ac4eac")-rgb("43245e"))*val[:,None]
    return base+(rgb("ec94d8")-base)*hot[:,None]

def hood(t,a,upper):
    phi=1.54*t;edge=math.sin(phi)
    r=edge*((.245 if upper else .331)+.025*edge**5*math.cos(7*a+1.4*upper))
    lift=.057*max(0,math.cos(a))**4*edge**4
    return np.array([r*math.sin(a),(.586 if upper else .466)+(.136 if upper else .164)*math.cos(phi)
                     +lift+.030*edge**5*math.cos(7*a+upper),-.91*r*math.cos(a)])

for upper in [False,True]:
    angles=np.arange(84)*TAU/84
    rings=[[hood(t,a,upper) for a in angles] for t in np.linspace(.004,1,30)]
    rings.extend([[hood(t,a,upper)*[.96,1,.96]-[0,.018,0] for a in angles] for t in np.linspace(.996,.005,15)])
    first=len(m.parts["Body"]["lens"]);m.loft(rings,"995ca3",finish="lens")
    for p,n,c,_,_ in m.parts["Body"]["lens"][first:]:
        c[:,:3]=night(p,int(upper))*(.66 if upper else .99)
    m.filament([(*hood(1,a,upper),.006) for a in np.linspace(0,TAU,114)],"cc72bc","lens")
m.joint("Head",(0,.612,-.140))
m.oval((0,.617,-.174),(.160,.057,.094),"562650","lens",32)
for x,y,r in [(-.074,.610,.027),(0,.636,.034),(.074,.610,.027)]:
    n=unit([x*3,.10,-1]); u=unit(np.cross([0,1,0],n));v=np.cross(n,u)
    p=np.array([x,y,-.267+.24*abs(x)])
    rings=[]
    for size,h in [(1.4,0),(1.08,.004),(.88,.009),(.61,.013),(.32,.016),(.03,.018)]:
        rings.append([p+u*r*size*math.cos(a)+v*r*.81*size*math.sin(a)+n*h for a in np.arange(28)*TAU/28])
    m.loft(rings,"9d4388",finish="signal",bands=["552751","b34890","f07fca","f8c7e7","983475"])
for j in range(8):
    a=(j+.5)*TAU/8; dx,dz=math.sin(a),math.cos(a);u=np.array([dz,0,-dx])
    p=np.array([dx*.118,.488,dz*.122]);m.joint("Tendril"+str(j),p)
    path=[]
    for t in np.linspace(0,1,40):
        wave=.094*math.sin(t*TAU*1.13+.66*j)*math.sin(t*math.pi*.78)
        length=.357+.062*math.sin(j*2.5)
        q=p+u*wave+[dx*(.099*t+.036*math.sin(t*math.pi)),-length*t+.058*t**6,dz*.128*t]
        w=.061*(1-t**1.6)+.002
        path.append((*q,w,w*(.37+.14*math.sin(t*5+j))))
    m.sweep(path,"a84dad",guide=u,sides=20)
    for pts,n,c,_,_ in m.parts[m.group]["matte"]:
        c[:,:3]=night(pts+p,j)
    m.filament([(*(np.array(pt[:3])+u*pt[3]*.87),.0025*(1-k/40)+.0007) for k,pt in enumerate(path)],
               "dd7bc8","lens",7)
m.bake("voidbell-og")
