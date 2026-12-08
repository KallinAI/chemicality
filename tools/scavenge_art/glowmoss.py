"""Glowmoss's young form, a gold-spotted salamander with paddle toes and a curled luminous tail."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from sculpt import Model, TAU, rgb
from woodland_shapes import oval, lock, eyes, blend, finish

m=Model()
def olive(p,n):
    x,y,z=p.T
    mottling=.46+.18*np.sin(x*7+y*3)+.20*np.cos(z*9-y*2)
    base=blend(rgb("777143"),rgb("bab652"),mottling)
    return blend(base,rgb("d8b878"),np.clip((-y-.32)*1.8,0,1))

oval(m,(0,.304,.064),(.202,.165,.348),"969046",detail=50,paint=olive)
# Inset photophores form a broken trail on the back rather than raised beads.
def lamps(center,radii,target,seed):
    rng=np.random.default_rng(seed)
    points=[]
    for i in range(target):
        az=rng.uniform(-math.pi,math.pi)
        h=rng.uniform(.20,1);rad=math.sqrt(1-h*h)
        normal=np.array([math.cos(az)*rad,h,math.sin(az)*rad]);p=center+radii*normal
        if any(np.linalg.norm(p-other)<.032 for other in points):continue
        points.append(p)
        up=normal/radii;up/=np.linalg.norm(up)
        across=np.cross(up,(.13,.33,.96));across/=np.linalg.norm(across)
        vertical=np.cross(up,across)
        w=rng.uniform(.009,.026)
        rings=[]
        for radius,height in [(1,-.002),(.82,.002),(.48,.003),(.04,.0035)]:
            rings.append([p+w*radius*(math.cos(a)*across+math.sin(a)*vertical*.79)+up*height for a in np.arange(12)*TAU/12])
        m.loft(rings,"f3d842",finish="signal",bands=["ac9b37","d8c839","f5e75a"])
lamps(np.array([0,.304,.064]),np.array([.202,.165,.348]),60,18)
for s in [-1,1]:
    for rear in [0,1]:
        x=s*.144; z=.205 if rear else -.156
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.284,z))
        lift=.04 if rear else 0
        lock(m,[(x,.291,z,.078,.068),(s*.221,.244+lift,z+.044*rear,.069,.073),
                (s*.254,.185,z+.060*rear,.061,.064),(s*.239,.114,z-.033,.043,.045),
                (s*.268,.074,z-.066,.050,.042)],"959047",bands=["8b8547","a19a47","928c41","aaa044"])
        oval(m,(s*.269,.069,z-.088),(.062,.046,.066),"b7af47")
        for j in range(4):
            a=-.57+j*.41
            dx=s*math.sin(a);dz=-math.cos(a)
            x0=s*.268+s*(j-1.5)*.017;z0=z-.107
            tip=(x0+dx*.065,.033,z0+dz*.061)
            lock(m,[(x0,.058,z0,.020,.019),(x0+dx*.026,.040,z0+dz*.030,.016,.014),(*tip,.010,.009)],"b9aa40",sides=12)
            oval(m,tip,(.023,.016,.026),"e8ce37","signal",14)
m.joint("Head",(0,.321,-.163))
# The upper rostrum arches over a distinct soft lower jaw and pink tongue.
oval(m,(0,.378,-.262),(.241,.147,.202),"aaa44c",detail=56,paint=olive)
oval(m,(0,.309,-.333),(.212,.058,.145),"917844",detail=36)
oval(m,(0,.277,-.347),(.190,.047,.143),"68413d",detail=32)
oval(m,(0,.235,-.328),(.208,.041,.152),"dac08c",detail=36)
oval(m,(0,.259,-.421),(.101,.019,.059),"db9182",detail=28)
lamps(np.array([0,.378,-.262]),np.array([.241,.147,.202]),38,22)
for s in [-1,1]:
    # Rust-copper iris and low golden lid distinguish Glowmoss from the other newts.
    oval(m,(s*.144,.422,-.374),(.069,.063,.059),"9f8c44")
    eyes(m,(s*.157,.421,-.407),(s*.55,.055,-.83),.054,.056,"d58735",slit=.80)
    oval(m,(s*.058,.370,-.450),(.010,.006,.006),"685936",detail=12)
    for j in range(4):
        oval(m,(s*(.202+.006*j),.369-j*.010,-.333+.015*j),(.007,.005,.007),"dfc556",detail=10)
m.joint("Tail",(0,.304,.305))
path=np.array([(0,.297,.280,.093,.089),(.041,.283,.405,.111,.101),(.132,.291,.485,.123,.104),
               (.205,.345,.520,.118,.101),(.237,.427,.490,.105,.092),(.224,.512,.442,.086,.080),
               (.178,.561,.390,.061,.061),(.111,.575,.350,.040,.043),(.057,.553,.338,.018,.022),
               (.036,.526,.351,.004,.006)])
curve=PchipInterpolator(np.arange(len(path)),path,axis=0)
lock(m,curve(np.linspace(0,len(path)-1,65)),"b1ac3f",sides=36)
for pts,n,colors,_,_ in m.parts["Tail"]["matte"]:
    x,y,z=(pts+m.joints["Tail"]).T
    ribbon=.5+.5*np.cos(36*x-31*y+11*z)
    bright=np.clip((y-.29)*2.4+.27*ribbon,0,1)
    colors[:,:3]=blend(rgb("8d8737"),rgb("f0dc35"),bright)
finish(m,"glowmoss")
