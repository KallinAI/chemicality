"""Magnetmaw, a floating ball of russet lamellae that frame a little golden muzzle."""
import math
import numpy as np
from sculpt import rgb
from faceted_scutes import PlateStudio, muzzle_paint
from woodland_shapes import finish

m=PlateStudio()
iron=("382c4f","735d70","bba0a2","ffaf52")
burnished=("633c4f","a56d70","d8a495","ffc56d")
gold=("7f4d46","c19068","efc68d","f8c286")
radius=np.array([.294,.297,.292]);center=np.array([0,.365,.018])
m.oval(center,radius*.90,"594451",detail=38)


def globe(lat,lon):
    n=np.array([math.cos(lat)*math.sin(lon),math.sin(lat),-math.cos(lat)*math.cos(lon)])
    return center+radius*n,n


# Broad lamellae follow the changing curvature of each latitude, running from
# the forehead around the flanks and down to the tucked underside.
for row,(lat,count) in enumerate([(-.99,9),(-.48,13),(.05,16),(.53,14),(.96,10),(1.30,6)]):
    for k in range(count):
        a=2*math.pi*(k+.48*(row%2))/count
        signed=(a+math.pi)%(2*math.pi)-math.pi
        if abs(signed)<.88 and -.66<lat<.7:
            continue
        start,n=globe(lat+.20,a)
        end,n2=globe(lat-.32,a+(.085 if signed>=0 else -.085))
        w=.079+.012*math.cos(lat)
        m.scute(start,end,w,.039,n+n2,burnished if (row+k)%3==0 else iron,
                sweep=.012*math.sin(k+row))
# The bib flares away from the mouth, filling the lower visor with pointed shields.
for s in [-1,1]:
    for j in range(4):
        lat=-.67+j*.22
        start,n=globe(lat,s*(.16+.10*j))
        end,n2=globe(lat-.15,s*(.62+.16*j))
        m.scute(start+n*.014,end+n2*.025,.072,.035,n+n2,iron)
    for k in range(2):
        start,n=globe(.37+.22*k,s*.032)
        end,n2=globe(.52+.26*k,s*.69)
        m.scute(start+n*.012,end+n2*.024,.061,.035,n+n2,burnished)
for j in range(-2,3):
    a=j*.236
    start,n=globe(-.51,a)
    end,n2=globe(-.95,a+.043*j)
    m.scute(start+n*.032,end+n2*.022,.058,.030,n+n2,iron)
m.joint("Head",(0,.365,-.204))
m.form([(-.339,.346,.033,.033),(-.314,.355,.107,.061),(-.279,.387,.165,.099),
        (-.221,.395,.199,.137),(-.181,.387,.166,.110)],"936c6c",
       paint=muzzle_paint("603d50","a97b77","d0a077",-.268,.346))
for s in [-1,1]:
    m.iris((s*.119,.396,-.285),(s*.56,.12,-.82),.061,.046)
    # Two distinct eyebrows fuse into the portrait's V-shaped bronze crown.
    for j in range(2):
        m.scute((s*(.029+.041*j),.422+.014*j,-.310+.009*j),
                (s*(.133+.062*j),.518-.018*j,-.190+.026*j),
                .053,.040,(s*.46,.57,-.68),gold if j==0 else burnished)
    m.scute((s*.082,.361,-.308),(s*.166,.348,-.235),.035,.019,(s*.61,-.16,-.78),iron)
    m.ink([(s*.018,.336,-.333,.003),(s*.067,.331,-.321,.006),
           (s*.126,.345,-.284,.003)],(s*.35,-.10,-.93),"48343d")
    m.oval((s*.045,.358,-.328),(.010,.006,.006),"644445",detail=12)
m.scute((0,.519,-.19),(0,.383,-.337),.067,.037,(0,.65,-.76),gold)
finish(m,"magnetmaw")
