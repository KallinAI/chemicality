"""A blue armored coil supports a tall cream throat and a narrow head with swept brass crests."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from faceted_scutes import PlateStudio
from porcelain import MaskSurface
from opal import mask_plate
from sculpt import TAU, rgb, unit
from woodland_shapes import finish

m=PlateStudio()
blue=("282b50","4d62a5","a1b4df","d5a866")
copper=("6e4755","b87862","dfb18b","eac290")
cream=("715e6a","ba9d93","e2cbbb","bc977f")
# The lower loop widens towards the breast. The returning neck curls forwards
# over an open pocket inside the coil, clear of the tail's separate hook.
keys=np.array([
    [-.251,.183,.172,.077],[-.140,.170,.239,.095],[.050,.156,.262,.116],
    [.219,.150,.175,.125],[.267,.148,.008,.124],[.169,.145,-.151,.127],
    [-.008,.149,-.211,.132],[-.160,.184,-.138,.131],[-.204,.254,-.012,.125],
    [-.181,.352,.078,.119],[-.120,.451,.128,.106],[-.053,.545,.108,.091],
    [.003,.611,.043,.080],[.014,.658,-.050,.074],[.010,.689,-.120,.069]])
curve=PchipInterpolator(np.arange(len(keys)),keys)
velocity=curve.derivative()

def frame(t):
    x,y,z,r=curve(t)
    d=unit(velocity(t)[:3])
    # Above the breast the ventral plates wrap onto the forward face.
    f=np.clip((t-7.2)/3.2,0,1)
    normal=np.array([0,1-f,f])
    u=unit(np.cross(normal,d))
    v=unit(np.cross(d,u))
    return np.array([x,y,z]),r,d,u,v

def tube(lo,hi):
    rings=[]
    for t in np.linspace(lo,hi,1+round((hi-lo)*7)):
        p,r,_,u,v=frame(t)
        rings.append([p+r*(u*math.cos(a)+v*.96*math.sin(a)) for a in np.arange(32)*TAU/32])
    first=len(m.parts[m.group]["matte"])
    m.loft(rings,"534e6c")
    for p,n,c,_,_ in m.parts[m.group]["matte"][first:]:
        c[:,:3]=rgb("535771")+(rgb("997f89")-rgb("535771"))*(.46+.19*np.cos(34*p[:,1]+18*p[:,0]))[:,None]

def scale(t,a,w,h,palette,row):
    p,r,d,u,v=frame(t);n=u*math.cos(a)+v*math.sin(a)
    # Seed the next row partly under the previous one. The tip lifts off the skin
    # toward the tail, giving the gold-edged lateral bands a sawtooth silhouette.
    across=unit(np.cross(d,n))
    center=p+r*n*.96
    start=center+d*h*.47; tip=center-d*h*.58+n*.019+across*(.019*math.sin(a+.32*row))
    m.scute(start,tip,w,.018 if palette==cream else .024,n,palette,sweep=.008*math.sin(a))
    if palette is copper:
        # A narrow gold vein crosses the copper scute diagonally.
        path=[]
        direction=tip-start
        for t in np.linspace(.13,.88,8):
            rr=.001+.0025*math.sin(math.pi*t)
            q=start+direction*t+across*w*(.38-.76*t)+n*.024*math.sin(math.pi*t)
            path.append((*q,rr,rr))
        m.stroke(path,"e7b779",finish="alloy",sides=6)

tube(0,7.98)
for row in range(7):
    a=(row+.5)*TAU/7
    for k,t in enumerate(np.arange(.36+.30*(row%2),8,.74)):
        r=frame(t)[1]
        scale(t,a,r*.53,.139,copper if (row+2*k)%4==0 else blue,row)
m.joint("Tail",tuple(keys[0,:3]))
m.stroke([(-.238,.181,.174,.081,.077),(-.302,.193,.116,.073,.069),
          (-.342,.196,.035,.055,.052),(-.342,.179,-.039,.041,.034),
          (-.315,.149,-.094,.025,.025),(-.273,.123,-.132,.006,.007)],
         "a37d72",sides=18,bands=["596288","71667d","b79881","b39076","c8a17d"])
m.joint("Neck",tuple(keys[8,:3]))
tube(7.78,14)
for row in range(7):
    a=(row+.5)*TAU/7
    for t in np.arange(8.1+.25*(row%2),13.96,.69):
        scale(t,a,frame(t)[1]*.55,.105,cream if math.sin(a)<-.2 else blue,row)
for t in [8.7,9.7,10.65,11.6,12.55,13.45]:
    p,r,d,u,v=frame(t)
    path=[]
    for a in np.linspace(-2.39,-.76,14):
        n=u*math.cos(a)+v*math.sin(a)
        relief=.003+.004*math.cos(a+math.pi/2)
        q=p+n*r*1.16-d*.018*math.cos(a+math.pi/2)
        path.append((*q,relief,relief*.7))
    m.stroke(path,"d4b393",sides=8)
m.joint("Head",(.013,.659,-.077))
sections=[(-.326,.673,.040,.029),(-.298,.681,.087,.045),(-.250,.696,.124,.069),
          (-.170,.718,.146,.084),(-.092,.713,.141,.084),(-.020,.700,.103,.068),(.036,.685,.054,.039)]
m.form(sections,"696383")
face=MaskSurface(sections)
for s in [-1,1]:
    m.eye((s*.102,.720,-.230),(s*.77,.12,-.63),.048,.029,"279fae","484455")
    mask_plate(m,face,s,(-.306,-.055),(.20,.49),.33,.032,("50618b","829abe","d0a36b"))
    mask_plate(m,face,s,(-.273,-.032),(.90,1.04),.19,.022,("414669","8285ac","c6a27e"))
    mask_plate(m,face,s,(-.253,-.023),(1.88,1.65),.18,.019,("4c496c","727498","bc9782"))
    for j in range(3):
        base=face.point(s,-.242+j*.041,.58+j*.26,.010)
        tip=base+[s*(.040+.012*j),.060-j*.020,.160+j*.014]
        m.scute(base,tip,.049,.025,(s*.59,.69,-.38),blue if j!=1 else copper)
    # Twin crests sweep rearward like a lyre, curling slightly towards the center.
    m.stroke([(s*.063,.768,-.191,.037,.029),(s*.086,.807,-.142,.041,.033),
              (s*.101,.836,-.067,.032,.025),(s*.098,.853,.012,.022,.017),
              (s*.083,.866,.074,.010,.009),(s*.068,.877,.110,.002,.002)],"c69c68",
             sides=12,finish="alloy",bands=["756374","b48b6f","d0aa79","c99769","e2bc89"])
    face.ridge(m,s,[(-.312,.94,.003,.003),(-.305,.98,.006,.008),(-.297,1.02,.004,.003)],"393345")
    face.ridge(m,s,[(-.305,1.86,.003,.002),(-.266,1.95,.004,.004),(-.220,1.89,.005,.003)],"4b3f55")
finish(m,"coilharp",{"Head":"Neck"})
