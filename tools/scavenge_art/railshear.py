"""Railshear loops in the air beneath a long silver-blue sabre crest."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from sculpt import TAU,unit,rgb
from faceted_scutes import PlateStudio
from woodland_shapes import finish
m=PlateStudio()
keys=np.array([[-.072,.144,-.18,.004],[-.23,.161,-.07,.026],[-.273,.195,.15,.062],
               [-.144,.224,.27,.088],[.040,.261,.194,.095],[.147,.305,.048,.096],
               [.126,.380,-.068,.091],[.057,.455,-.015,.083],[-.04,.495,.124,.077],
               [-.094,.556,.143,.072],[-.07,.615,.062,.068],[0,.644,-.110,.063]])
curve=PchipInterpolator(np.arange(len(keys)),keys)
def frame(t):
    p=curve(t);d=unit(curve.derivative()(t)[:3]);u=unit(np.cross(d,[0,1,.05]));return p[:3],p[3],u,np.cross(d,u)
def skin(lo,hi):
    rings=[]
    for t in np.linspace(lo,hi,1+round((hi-lo)*10)):
        p,r,u,v=frame(t)
        rings.append([p+r*(u*math.cos(a)+v*.72*math.sin(a)) for a in np.arange(34)*TAU/34])
    start=len(m.parts[m.group]["lens"]);m.loft(rings,"a39cb4",finish="lens")
    for p,n,c,_,_ in m.parts[m.group]["lens"][start:]:
        x,y,z=(p+m.joints[m.group]).T
        val=np.clip(.5+.23*np.sin(44*y+12*z+1.9*np.cos(22*x))+.19*n[:,1],0,1)
        c[:,:3]=rgb("786d96")+(rgb("e1daeb")-rgb("786d96"))*val[:,None]
    for k in [-1,1]:
        path=[]
        for t in np.linspace(lo,hi,50):
            p,r,u,v=frame(t)
            path.append((*(p+r*(u*k*.94+v*.22)),.002+r*.041,.002+r*.033))
        m.stroke(path,"86d8e3",sides=8,finish="lens")
skin(3.92,8.96)
m.joint("Tail",tuple(keys[4,:3]));skin(0,4.04)
m.joint("Neck",tuple(keys[9,:3]));skin(8.82,11)
m.joint("Head",(0,.644,-.105))
m.form([(-.361,.605,.009,.010),(-.306,.635,.043,.032),(-.227,.654,.076,.054),
        (-.154,.663,.101,.066),(-.078,.652,.083,.056),(-.030,.631,.040,.039)],"c2b4d0")
foil=("605a83","a79cbc","e5dbef","92dcea")
for s in [-1,1]:
    m.eye((s*.067,.664,-.218),(s*.75,.15,-.64),.033,.022,"53cce2","635a74")
    for j in range(3):
        p=np.array((s*(.045+.010*j),.679-.018*j,-.206+.023*j))
        m.scute(p,p+[s*.086,.059-.017*j,.237],.042,.023,(s*.7,.5,-.20),foil)
    m.stroke([(s*.025,.626,-.322,.003,.003),(s*.067,.631,-.245,.006,.005),
              (s*.086,.640,-.211,.002,.002)],"635975",sides=9)
# The central translucent dorsal blade tapers into a filament well behind the neck.
p=np.array([0,.683,-.160]);q=np.array([-.020,.895,.432])
for j in range(2):
    path=[]
    for t in np.linspace(.002,.998,30):
        w=.039*math.sin(math.pi*t)**.62
        c=p*(1-t)+q*t+[.010*j,.054*math.sin(math.pi*t),.011*j]
        path.append((*c,.006+.014*(1-t),.003+w*(1-.28*j)))
    m.stroke(path,"a8cce0" if j==0 else "cdc7e6",sides=9,finish="lens")
m.stroke([(*p,.003,.004),(*(p*.70+q*.3+[0,.054,0]),.006,.007),
          (*(p*.23+q*.77+[0,.041,0]),.004,.005),(*q,.001,.001)],"69d3e9",finish="signal")
finish(m,"railshear",{"Head":"Neck"})
