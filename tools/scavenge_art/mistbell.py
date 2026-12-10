"""Mistbell: storm-cloud bells opening over a violet face and six parted, curling arms."""
import math
import numpy as np
from sculpt import Model, TAU, rgb
from woodland_shapes import oval, eyes, finish

m=Model()
def ionize(p,seed):
    x,y,z=p.T
    u=13*x+4*z+1.25*np.sin(14*y+seed)
    v=17*y-6*z+.91*np.sin(13*x+8*z)
    dist=np.minimum(abs(np.sin(u+v)),abs(np.sin(1.4*u-v+.5*seed)))
    vein=np.exp(-(dist/.28)**2)
    value=np.clip(.47+.22*np.sin(2.4*u-1.1*v)+.18*np.cos(u+v*2.7),0,1)
    color=rgb("57216d")+(rgb("cb66bc")-rgb("57216d"))*value[:,None]
    return color+(rgb("ffc8de")-color)*vein[:,None]*.87

def cloud(level,xr,zr,base,height,phase):
    def surf(t,a):
        p=t*math.pi/2
        j=np.sin(p)
        lobes=.038*np.cos(7*a+phase+1.4*np.cos(p*2.2))+.016*np.cos(12*a+.39*phase)
        shoulder=np.sin(t*math.pi)**1.6*.032*np.cos(5*a+phase-t*4)
        r=j*(1+lobes*2.7)+shoulder
        # The canopy lifts in front, letting its inhabitant peep out between lobes.
        lift=.077*(np.cos(a)*.5+.5)**7*j**5
        return np.array([xr*r*np.sin(a),base+height*np.cos(p)+.035*np.cos(7*a+phase)*j**3+lift,
                         -zr*r*np.cos(a)])
    angles=np.arange(88)*TAU/88
    rings=[[surf(t,a) for a in angles] for t in np.linspace(.004,1,33)]
    for t in np.linspace(.997,.005,11):
        rings.append([surf(t,a)*[.94,1,.94]-[0,.023,0] for a in angles])
    idx=len(m.parts["Body"]["lens"])
    m.loft(rings,"ab69ad",finish="lens")
    for p,n,c,_,_ in m.parts["Body"]["lens"][idx:]:
        c[:,:3]=ionize(p,level)
    line=[(*surf(1,a),.006,.006) for a in np.linspace(0,TAU,109)]
    m.sweep(line,"edacd3",sides=7,finish="lens")
cloud(1,.289,.271,.383,.170,.4)
cloud(2,.338,.309,.503,.206,2.2)
# The small crown of the storm wells upward in interconnected bubbles.
for j,(x,y,z,r) in enumerate([(-.069,.657,.052,.080),(.043,.694,.033,.069),
                              (.092,.644,-.024,.077),(-.033,.667,-.047,.060)]):
    oval(m,(x,y,z),(r,r*.66,r*.94),"ae73b4","lens",20,
         paint=lambda q,n:ionize(q*.10+[x,y,z],j))
# Intersected cushions follow the bell's shoulder like a bank of cumulus.
# Violet folds flow between the nodules, leaving the pink lower fringe continuous.
for j,a in enumerate(np.arange(10)*TAU/10):
    r=.072+.019*math.cos(1.8*j)
    p=np.array([.194*math.sin(a),.635+.017*math.sin(3*a),-.167*math.cos(a)])
    oval(m,p,(r*1.16,r*.70,r*.97),"b474bb","lens",22,
         paint=lambda q,n:ionize(q*r+p,j+.39))
m.joint("Head",(0,.445,-.118))
oval(m,(0,.452,-.163),(.188,.109,.139),"ba74b1",detail=30)
for s in [-1,1]:
    eyes(m,(s*.100,.463,-.273),(s*.50,.15,-.85),.043,.040,"ef79bd",pupil="a93c85",sclera="8c568e")
    oval(m,(s*.051,.422,-.288),(.035,.019,.015),"c582b8",detail=13)
oval(m,(0,.420,-.228),(.054,.038,.069),"ef77bd","signal",20)
for s in [-1,1]:
    oval(m,(s*.062,.437,-.271),(.010,.005,.008),"f39ac9","lens",10)
m.sweep([(-.022,.423,-.302,.003,.002),(0,.418,-.306,.003,.003),(.022,.423,-.302,.002,.002)],"784676",sides=7)
for j in range(6):
    a=(j+.50)*TAU/6;dx,dz=math.sin(a),math.cos(a)
    u=np.array([dz,0,-dx])
    root=np.array([dx*.124,.385,dz*.134])
    m.joint("Tendril"+str(j),root)
    path=[]
    for t in np.linspace(0,1,37):
        sign=(-1 if j%2 else 1)
        bow=.090*np.sin(t*2.25*math.pi+.23*j)*min(1,t*2.8)*sign
        length=.301+.057*(j%3)
        r=.052*(1-t**1.75)+.002
        y=-length*math.sin(t*math.pi*.54)+.081*t**6
        p=root+u*bow+np.array([dx,y,dz])*np.array([.112*t,1,.112*t])
        path.append((*p,r,r*.67))
    m.sweep(path,"b265ae",guide=u,sides=16)
    for p,n,c,_,_ in m.parts[m.group]["matte"]:
        c[:,:3]=ionize(p+root,j)*np.clip(.82+.2*n[:,1,None],.64,1)
finish(m,"mistbell")
