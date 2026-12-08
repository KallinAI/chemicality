"""A round silver starling with a cream scalloped bib, bronze feet and amber flight feathers."""
import math
import numpy as np
from faceted_scutes import PlateStudio
from sculpt import rgb

m=PlateStudio()
silver=("424756","818b9d","c8d1db","a8998c")
blue=("3c455c","727f9c","a7b5d0","918e9f")
ivory=("897e7b","c7b7ad","eee4d0","cebfa7")
ginger=("734625","b9783e","e0ae67","f7ca7e")
# The low keel and nearly spherical shoulders give the chick its compact shape.
def down(p,n):
    t=np.clip(-n[:,2]*.72+.5+.14*np.sin(p[:,1]*49+abs(p[:,0])*20),0,1)
    return rgb("797181")+(rgb("d6c5b5")-rgb("797181"))*t[:,None]
m.form([(-.224,.315,.047,.059),(-.164,.317,.156,.164),(-.048,.329,.217,.205),
        (.084,.329,.216,.207),(.193,.303,.177,.166),(.266,.286,.086,.086)],"a89a98",paint=down)
# Rows of heart-shaped down are set on the chest; the dark underfeathers show in the gaps.
for j in range(4):
    for k in range(-3,4):
        a=k*.37+(j%2)*.12
        n=(math.sin(a),.10,-math.cos(a))
        p=np.array([.189*math.sin(a),.465-.072*j,-.19*math.cos(a)-.014+.013*j])
        tip=p+[.025*math.sin(a),-.123,.028*j-.024*math.cos(a)]
        m.scute(p,tip,.052-.003*j,.026,n,ivory,finish="matte")
for j in range(4):
    for k in [-2,-1,0,1,2]:
        x=k*.045
        m.scute((x,.493-.067*j,.104+.018*j),(x*1.20,.399-.066*j,.210+.011*j),
                .048,.027,(k*.29,.61,1),silver if j<2 else blue,finish="matte")
m.joint("Tail",(0,.254,.200))
for j in range(-3,4):
    m.scute((j*.023,.263,.177),(j*.039,.163+.008*abs(j),.385-.026*abs(j)),
            .041,.019,(0,.96,.18),blue)
for s,side in [(-1,"L"),(1,"R")]:
    m.joint("Wing"+side,(s*.165,.426,.043))
    m.oval((s*.178,.331,.100),(.065,.133,.148),"625769",detail=22)
    # Copper primaries remain visible as an amber horizontal band under the silver coverts.
    for j in range(6):
        t=j/5
        p=np.array([s*(.174+.030*t),.352+.048*t,-.042+.189*t])
        tip=p+[s*(.072+.020*t),-.178+.056*t,.158+.054*t]
        m.scute(p,tip,.056,.030,(s,.24,.08),ginger,sweep=.008*s)
    for level in range(2):
        for j in range(5):
            t=j/4
            p=np.array([s*(.168+.018*level),.449-.044*level-.021*t,-.061+.192*t])
            tip=p+[s*(.072+.018*t),-.086+.004*t,.101+.038*t]
            m.scute(p,tip,.050,.026,(s,.35,.02),silver if level==0 else blue)
    m.joint("Leg"+side+"0",(s*.097,.174,-.003))
    x=s*.097
    m.stroke([(x,.176,-.003,.044,.043),(x,.110,.009,.034,.036),
              (x,.064,-.001,.041,.042)],"a77447",sides=14)
    for j in [-1,0,1,2]:
        dx=.048*j if j!=2 else 0
        dz=-.105 if j!=2 else .079
        m.stroke([(x,.065,-.005,.024,.027),(x+dx*.58,.055,dz*.52,.023,.024),
                  (x+dx,.042,dz,.017,.019),(x+dx*1.10,.029,dz*1.17,.012,.014),
                  (x+dx*1.13,.010,dz*1.22,.002,.002)],"d39c5b",
                 bands=["b58249","cd985c","a27d56","594638"])
m.joint("Head",(0,.444,-.077))
m.form([(-.300,.502,.056,.062),(-.248,.527,.139,.120),(-.145,.547,.180,.151),
        (-.039,.546,.180,.159),(.061,.535,.136,.123),(.125,.513,.069,.074)],
       "8f8a9b",paint=down)
# The dome is shingled all the way to the neck. The sides gradate into the light cheek ruff.
for k in range(-2,3):
    m.scute((.045*k,.641-.009*abs(k),-.213+.017*abs(k)),
            (.056*k,.738-.030*abs(k),.039+.021*abs(k)),.047,.026,
            (k*.26,.92,-.40),silver)
for s in [-1,1]:
    for j in range(4):
        m.scute((s*.088,.646-.036*j,-.197+j*.010),(s*(.169+.007*j),.662-.043*j,.078+.018*j),
                .049,.026,(s*.80,.39,-.22),silver if j<2 else blue)
    for j in range(4):
        m.scute((s*(.087+.017*j),.533-.008*j,-.247+.023*j),
                (s*(.124+.013*j),.457-.012*j,-.14+.035*j),
                .042,.022,(s*.73,.08,-.62),ivory,finish="matte")
    m.iris((s*.111,.565,-.243),(s*.61,.12,-.78),.058,.052)
    m.ink([(s*.050,.600,-.266,.004),(s*.092,.616,-.252,.011),
           (s*.134,.620,-.227,.013),(s*.162,.604,-.188,.002)],(s*.45,.57,-.67),"d3c6ab")
for j in range(3):
    for k in range(-2,3):
        a=k*.39+.09*(j%2)
        x=.151*math.sin(a)
        z=-.040+.150*math.cos(a)
        m.scute((x,.657-.059*j,z),(x*1.12,.564-.060*j,z+.050),
                .046,.021,(math.sin(a),.35,math.cos(a)),silver if j<2 else blue,finish="matte")
for k in [-1,0,1]:
    m.scute((k*.046,.671,-.129),(k*.036,.608+.016*abs(k),-.263),
            .042,.018,(k*.28,.73,-.67),silver)
m.stroke([(0,.506,-.265,.073,.032),(0,.503,-.309,.064,.028),
          (0,.495,-.354,.040,.021),(0,.483,-.379,.009,.011)],"85623e",sides=22)
m.stroke([(0,.528,-.261,.079,.047),(0,.536,-.298,.075,.043),
          (0,.531,-.328,.062,.039),(0,.521,-.351,.044,.031),
          (0,.509,-.370,.031,.025),(0,.493,-.383,.019,.018),
          (0,.474,-.386,.003,.004)],"d5a254",finish="alloy",sides=24)
for s in [-1,1]:
    m.oval((s*.047,.564,-.313),(.010,.005,.010),"856344")
m.write("silverswift")
