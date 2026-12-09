"""A liquid indigo mantle carries a cyan nucleus inside a droplet-studded cage."""
import math
import numpy as np
from field_forms import FieldSculpt
from sculpt import TAU,rgb
from woodland_shapes import oval

m=FieldSculpt()
angles=np.arange(72)*TAU/72
def mantle(t,a):
    r=math.sin(t*math.pi*.51)
    curl=r**4*(.043*math.sin(6*a+4*t)+.018*math.cos(3*a-3*t))
    return np.array([(.306*r+curl)*math.sin(a),.092+.186*math.cos(t*1.53)+.035*r**3*math.cos(6*a+4*t)+.018*r**2*math.sin(4*a-7*t)
                     +.07*max(0,math.cos(a))**4*r,.01-(.375*r+curl)*math.cos(a)])
rings=[[mantle(t,a) for a in angles] for t in np.linspace(.004,1,29)]
rings += [[p*[.94,1,.94]-[0,.022,0] for p in rings[-1]]]
m.loft(rings,"9186b9",finish="lens")
for p,n,c,_,_ in m.parts["Body"]["lens"]:
    x,y,z=p.T
    v=.43+.21*np.sin(39*x+12*y+3*np.cos(20*z))+.22*n[:,1]
    c[:,:3]=rgb("4c4181")+(rgb("c9b5db")-rgb("4c4181"))*v[:,None]
# Ripples peel away from the mantle and curl into the skirt.
for j in range(11):
    a=j*TAU/11; rings=[]
    for t in np.linspace(.025,.995,24):
        v=.28+.71*t
        b=a+.69*t
        w=.125*math.sin(t*math.pi)**.67
        q=mantle(v,b); raised=.026*math.sin(t*math.pi)
        n=np.array([.65*math.sin(b),.76,-.65*math.cos(b)])
        rings.append([mantle(v,b+w),q+n*raised,mantle(v,b-w),q-n*.004])
    m.loft(rings,"a29bc6",finish="lens")
for j in range(8):
    a=j*TAU/8+.24
    p=mantle(.76,a)
    m.oval(p+[0,.008,0],(.010,.008,.014),"b3e9eb","signal",10)
m.joint("Head",(0,.321,0))
def plasma(p,n):
    x,y,z=p.T
    noise=np.sin(8*x+4*y+np.cos(7*z))+np.cos(7*y-6*z)
    w=.42+.29*n[:,1]+.16*np.cos(x*11-z*13)
    cool=rgb("24869c")+(rgb("91e6ef")-rgb("24869c"))*w[:,None]
    return cool+(rgb("dbffff")-cool)*np.exp(-(noise/.29)**2)[:,None]
oval(m,(0,.330,-.012),(.170,.158,.164),"67d7df","signal",40,plasma)
m.group="Body"
for j in range(8):
    a=j*TAU/8
    path=[]
    for t in np.linspace(0,1,36):
        phi=.16+2.40*t
        az=a+.93*t+.15*math.sin(t*TAU)
        p=(.227*math.sin(phi)*math.sin(az),.183+.393*t,-.222*math.sin(phi)*math.cos(az))
        radius=.005+.010*math.sin(math.pi*t)**.8
        path.append((*p,radius))
    m.filament(path,"ab94c6","lens")
    for k in [10+(j%3)*4,26+j%4]:
        p=path[k][:3]
        m.oval(p,(.020,.024,.020),"b6cae4","lens",16)
        m.oval(np.array(p)+[.004,.010,-.013],(.007,.008,.006),"bef7ee","signal",10)
# The arches meet at a raised liquid crown above the nucleus.
for j in range(4):
    a=j*TAU/4;path=[]
    for t in np.linspace(0,1,21):
        ang=a+.93+t*math.pi/2
        path.append((.122*math.sin(ang),.576+.046*math.sin(math.pi*t),-.122*math.cos(ang),.008))
    m.filament(path,"bbacdf","lens")
m.bake("heavygleam")
