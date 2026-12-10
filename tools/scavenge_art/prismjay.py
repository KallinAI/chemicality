"""A violet jay chick with pale breast down and opalescent pink-to-aqua wing vanes."""
import math
import numpy as np
from faceted_scutes import PlateStudio
from sculpt import rgb, unit, TAU

m=PlateStudio()
plum=("674777","ac85b1","e3c5e2","cba2c7")
pale=("9978a4","d0abd3","f7d6ee","e6bfcf")
crest=("714a8a","bd8ac7","ead0dc","ddaeca")


def vane(start,end,w,n,phase):
    """A subtly bowed, notched vane with a narrow shaft, barbs and a cyan fire patch."""
    p,q=np.array(start),np.array(end)
    travel=unit(q-p); across=unit(np.cross(n,travel)); normal=unit(np.cross(travel,across))
    rings=[]
    for t in np.linspace(.003,.998,17):
        weight=math.sin(math.pi*t)**.73
        mid=p+t*(q-p)+normal*w*.35*weight
        ring=[]
        for a in np.linspace(0,TAU,14,endpoint=False):
            side=math.cos(a)
            cut=1-.075*t*(1+math.sin(49*t+1.1*side))
            span=w*weight*(1.06-.23*t)*cut
            ring.append(mid+across*span*side+normal*span*.21*math.sin(a))
        rings.append(ring)
    off=len(m.parts[m.group]["matte"])
    m.loft(rings,"bc94c4")
    for pts,_,c,_,_ in m.parts[m.group]["matte"][off:]:
        d=pts+m.joints[m.group]-p
        t=np.clip(d@travel/np.linalg.norm(q-p),0,1); v=d@across/w
        warmth=.42+.28*np.sin(t*13+v*3+phase)+.16*np.cos(t*23-5*v)
        color=rgb("9775ae")+(rgb("e8bad5")-rgb("9775ae"))*warmth[:,None]
        fire=np.exp(-((t-.72-.12*v)/.17)**2)*(.7+.27*np.cos(phase))
        color+=(rgb("8ddce2")-color)*fire[:,None]
        color+=(rgb("ffe1c3")-color)*np.clip((t-.81)*4,0,.78)[:,None]
        c[:,:3]=color*(.90+.10*np.cos(75*t-9*abs(v)))[:,None]
    path=[]
    for t in np.linspace(.04,.93,9):
        weight=math.sin(math.pi*t)**.73
        mid=p+t*(q-p)+normal*w*.58*weight
        r=.0038*(1-t)+.0007
        path.append((*mid,r,r))
    m.stroke(path,"e9cdda",sides=6)


m.form([(-.20,.350,.044,.080),(-.154,.335,.139,.157),(-.045,.336,.175,.204),
        (.110,.332,.161,.177),(.218,.299,.110,.112),(.282,.282,.036,.046)],"ad8eb8")
# Fine down wraps in offset rows below the wings and across the back of the neck.
for row,(y,rx,rz,w,drop) in enumerate([(.27,.155,.168,.045,.082),(.344,.177,.192,.052,.106),
                                             (.422,.163,.172,.055,.116),(.472,.133,.140,.052,.098)]):
    for j in range(13):
        a=(j+.43*(row%2))*math.tau/13
        x,z=math.sin(a),math.cos(a)
        root=np.array([x*rx,y,z*rz+.013])
        tip=root+np.array([x*.014,-drop,.020*z+.014])
        m.scute(root,tip,w,.022,(x,.13,z),pale if z<.25 else plum,finish="matte")
for s,side in [(-1,"L"),(1,"R")]:
    m.joint("Wing"+side,(s*.138,.421,.030))
    for row,(count,length,w) in enumerate([(5,.320,.063),(5,.221,.064),(4,.148,.064)]):
        for j in range(count):
            t=j/(count-1)
            root=np.array([s*(.149+.018*row),.411+.030*row-.012*t,-.060+.152*t])
            tip=root+(s*(.088+.054*t),-length*(.66-.13*t),length*(.79+.30*t))
            vane(root,tip,w,(s,.35,.02),j*.69+row)
    m.joint("Leg"+side+"0",(s*.086,.19,.009))
    m.stroke([(s*.086,.207,.014,.043,.049),(s*.090,.122,.007,.033,.035),
              (s*.094,.073,-.027,.034,.036)],"be8a59")
    for toe in [-1,0,1,2]:
        dx=toe*.038 if toe!=2 else 0
        z=-.127+.012*abs(toe) if toe!=2 else .068
        x=s*(.093+dx)
        m.stroke([(s*.094,.078,-.011,.023,.027),(x,.061,z*.68,.022,.021),
                  (x,.049,z,.016,.019),(x+s*.002,.025,z*1.14,.008,.011),
                  (x,.015,z*1.14,.002,.002)],"ce9860",
                 bands=["b67f4d","daa76a","77574a","473941"])
m.joint("Tail",(0,.278,.192))
for j in [-2,-1,0,1,2]:
    vane((j*.030,.299,.170),(j*.071,.192+.012*abs(j),.433-.025*abs(j)),.054,(0,.96,.15),.8*j)
m.joint("Head",(0,.462,-.063))
m.form([(-.265,.509,.042,.036),(-.222,.527,.122,.086),(-.138,.563,.167,.136),
        (-.040,.570,.154,.137),(.039,.566,.116,.099),(.093,.553,.045,.045)],"bea0c1")
# A layered nape joins the crown to the mantle, continuing around the cheeks.
for row in range(2):
    for j in range(-4,5):
        a=j*.34+.10*row
        x,z=math.sin(a),math.cos(a)
        root=np.array([x*.145,.613-.043*row,-.052+z*.126])
        m.scute(root,root+(x*.024,-.081,z*.056),.042,.017,(x,.23,z),plum,finish="matte")
for s in [-1,1]:
    m.iris((s*.113,.566,-.210),(s*.60,.12,-.79),.053,.039)
    for j in range(4):
        m.scute((s*(.050+.024*j),.660-.018*j,-.168+.007*j),
                (s*(.086+.024*j),.736-.020*j,.016+.020*j),.050,.025,(s*.45,.79,-.26),
                crest,finish="matte")
    for j in range(3):
        m.scute((s*.118,.551-.020*j,-.181),(s*(.170+.010*j),.557-.038*j,-.038+.014*j),
                .039,.019,(s,.19,-.31),pale,finish="matte")
    m.scute((s*.046,.600,-.227),(s*.131,.628,-.167),.032,.014,(s*.29,.53,-.8),pale,finish="matte")
m.stroke([(0,.494,-.222,.049,.023),(0,.493,-.275,.048,.023),(0,.492,-.325,.032,.013),
          (0,.492,-.353,.003,.002)],"87634f",sides=20)
m.stroke([(0,.518,-.230,.055,.029),(0,.524,-.269,.058,.031),(0,.522,-.296,.051,.027),
          (0,.516,-.323,.037,.022),(0,.507,-.345,.021,.016),(0,.487,-.364,.003,.003)],"ddad73",sides=24)
for s in [-1,1]:
    m.oval((s*.039,.542,-.274),(.010,.006,.009),"8a6553",detail=12)
m.write("prismjay")
