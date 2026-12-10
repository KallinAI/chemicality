"""Splinterlynx in a stretched hunting bound, trailing an upcurled brush and sharp violet crystals."""
import math
import numpy as np
from faceted_scutes import PlateStudio
from sculpt import rgb
from woodland_shapes import paw, cat_face, finish
from terrestrial_studio import blend

m=PlateStudio()
amethyst=("4a245f","9342ac","d796ef","b57ec5")
def pelt(p,n):
    x,y,z=p.T
    value=.44+.21*np.sin(38*z-22*y+7*abs(x))+.11*np.cos(58*x+13*z)
    c=blend(rgb("5c435e"),rgb("ad8ea2"),value)
    return blend(c,rgb("d7bfc2"),np.clip(-n[:,1]-.18,0,1)*.80)

def lock(a,b,w,out,light="b69aa9"):
    m.scute(a,b,w,w*.47,out,("59455d","987a91",light,"a18594"),finish="matte")
m.form([(-.302,.355,.075,.100),(-.219,.362,.134,.158),(-.042,.358,.129,.107),
        (.097,.365,.113,.092),(.224,.379,.156,.135),(.312,.385,.145,.120),(.384,.387,.056,.061)],"926f88",paint=pelt)
for s,side in [(-1,"L"),(1,"R")]:
    for row in range(2):
        for j in range(5):
            z=-.225+j*.120
            y=.455+.020*math.cos(z*15)-.048*row
            x=s*(.065+.054*row)
            m.scute((x,y,z),(x+s*.042,y+.070-.026*row,z+.156-.018*row),.051,.028,
                    (s*(.42+.34*row),.85,0),amethyst)
    for j,z in enumerate([-.193,.238]):
        x=s*.09
        m.joint("Leg"+side+str(j),(x,.339,z))
        if j==0:
            # Forelegs reach into the landing; near paw stretches further forward.
            reach=-.470-.058*(s>0)
            path=[(x,.345,z,.060,.075),(x+s*.013,.273,z-.078,.048,.060),
                  (x+s*.024,.261,z-.169,.034,.044),(x+s*.033,.191,reach+.016,.030,.035)]
            foot=(x+s*.034,.155,reach-.016)
        else:
            reach=.471+.048*(s<0)
            path=[(x,.379,z,.080,.085),(x+s*.024,.280,.230,.069,.073),
                  (x+s*.037,.198,.331,.041,.044),(x+s*.042,.172,.415,.035,.036),
                  (x+s*.044,.098,reach,.024,.031)]
            foot=(x+s*.044,.064,reach-.014)
        m.stroke(path,"977a90",sides=18)
        for k in range(3):
            root=np.array(path[1][:3])+[s*.035,.024-k*.017,.014*k]
            lock(root,root+[s*.019,-.045,.061],.021,(s,.06,.27),"b198a8")
        paw(m,*foot,.042,.054,"b198a7","d6bfc3")
    m.group="Body"
for k in range(11):
    a=(k+.5)*math.tau/11;dx,dz=math.sin(a),math.cos(a)
    lock((dx*.122,.450,-.197+dz*.132),(dx*.166,.305,-.174+dz*.162),.048,
         (dx,.21,dz),"c4aeba")
m.joint("Tail",(0,.387,.310))
tail=[(0,.382,.300,.064,.076),(.014,.414,.396,.091,.094),(.010,.489,.486,.106,.119),
      (-.009,.576,.514,.097,.114),(-.014,.649,.464,.088,.098),
      (.005,.667,.392,.064,.074),(.013,.640,.338,.036,.048),(.015,.616,.314,.003,.004)]
m.stroke(tail,"967b92",sides=28)
for j in range(1,6):
    p=np.array(tail[j][:3]);d=np.array(tail[j+1][:3])-p
    for k in range(7):
        a=k*math.tau/7
        n=np.array([math.cos(a),.34*math.sin(a),math.sin(a)])
        r=tail[j][4]
        lock(p+n*r*.67,p+d*.86+n*(r+.018),.036,n,"cbb0b8")
m.joint("Head",(0,.435,-.205))
head=[(-.454,.442,.016,.023),(-.432,.454,.064,.045),(-.373,.478,.102,.072),
      (-.305,.502,.130,.103),(-.218,.508,.144,.118),(-.149,.497,.112,.103),(-.108,.479,.049,.060)]
m.form(head,"9a8099",paint=pelt)
for s in [-1,1]:
    m.eye((s*.101,.506,-.335),(s*.76,.15,-.63),.046,.030,"b85dc4","4a344f")
    for j in range(4):
        lock((s*.108,.471-j*.019,-.292),(s*(.181+.012*j),.459-.039*j,-.166+.017*j),
             .044,(s,.14,-.35),"d4c0c7")
    for j in range(4):
        lock((s*(.095+.009*j),.497-.021*j,-.278),
             (s*(.167+.008*j),.422-.029*j,-.248+.008*j),.043,(s,.13,-.54),"d6bfc5")
    m.ear((s*.087,.552,-.226),(s*.158,.775,-.163),.055,"7c5b85","ae7da3",outward=(s*.26,.05,-1))
    for j in range(3):
        m.scute((s*(.095+.014*j),.600+.012*j,-.201+j*.009),
                (s*(.172+.019*j),.792+.026*j,-.101+.038*j),.032-.005*j,.021,
                (s,.26,-.4),amethyst)
    m.scute((s*.051,.551,-.367),(s*.129,.582,-.241),.026,.014,(s*.40,.73,-.54),amethyst)
cat_face(m,.066,.452,-.432,"604258","cfb5c0")
finish(m,"splinterlynx")
