"""Junctioncap balances an angular, ore-veined cap on twisted roots and a curling vine tail."""
import math
import numpy as np
from sculpt import TAU,rgb
from terrestrial_studio import Studio

m=Studio()
bark="786649"
m.stroke([(0,.105,.012,.066,.067),(0,.195,.019,.117,.099),(.022,.326,.024,.098,.081),
          (-.006,.416,.011,.076,.084),(0,.513,-.013,.112,.101)],bark,sides=17)
for j in range(12):
    a=j*TAU/12;path=[]
    for t in np.linspace(0,1,9):
        radius=.090+.011*math.sin(t*7+j)
        p=(radius*math.sin(a+t*.98),.137+t*.35,.016+radius*math.cos(a+t*.98))
        w=.014*math.sin(t*math.pi)+.005;path.append((*p,w,w*.68))
    m.stroke(path,["9b8059","5e513f","aa8b68"][j%3],sides=7)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.062,.075]):
        x=s*.069
        m.joint("Leg"+side+str(j),(x,.246,z))
        m.stroke([(x,.256,z,.050,.046),(s*.116,.182,z+.023,.053,.049),
                  (s*(.149+.030*j),.114,z-.022,.039,.043),
                  (s*(.166+.028*j),.046,z-.038,.047,.043)],bark,sides=10)
        for k in [-1,0,1]:
            m.stroke([(s*(.166+.028*j)+k*.012,.067,z-.03,.022,.027),
                      (s*(.174+.03*j)+k*.022,.031,z-.062,.020,.022),
                      (s*(.185+.03*j)+k*.032,.015,z-.087,.003,.003)],"989342",sides=8)
        for k in range(3):
            p=np.array((s*(.12+.010*k),.19-.029*k,z+.018))
            m.stroke([(*p,.006,.005),(*(p+[s*.025,.019,.011]),.023,.010),
                      (*(p+[s*.051,.040,.022]),.002,.002)],"a4ab47",sides=7)
m.joint("Tail",(0,.249,.083))
path=[]
for t in np.linspace(0,1,47):
    a=t*TAU*1.18-1.59
    p=(.13*math.cos(a)*t,.30+.14*math.sin(a)*t,.084+.22*math.sin(t*1.4)+.11*math.cos(a)*t)
    w=.024*(1-t)**.66+.002;path.append((*p,w,w))
m.stroke(path,"7f8151",sides=10)
m.joint("Cap",(0,.458,0))
# The mineral grows as a rectangular anvil. The raised corners and cut planes
# carry separate gold fissures wrapping down past its square edge.
corners=np.array([[-.264,-.204],[.181,-.225],[.267,-.150],[.232,.208],[-.173,.222],[-.271,.152]])
rings=[]
for y,scale in [(.425,.34),(.449,.68),(.478,.88),(.53,1),(.608,1.04),(.618,.95),(.583,.57),(.586,.10)]:
    rings.append([(x*scale,y+.022*math.cos(i*2)*scale,z*scale) for i,(x,z) in reversed(list(enumerate(corners)))])
m.loft(rings,"5d465b",flat=True,bands=["5b4b48","6c5848","6a4b51","513e4c","dea544","75504f","584252"])
for j in range(6):
    p,q=corners[j],corners[(j+1)%6]
    for k in range(3):
        f=(k+.44)/3
        line=[]
        for h,scale,shift in [(.458,.75,.03),(.488,.93,-.04),(.531,1.01,.025),(.61,1.04,0),(.612,.88,-.05),(.588,.45,.06)]:
            x,z=(p+(q-p)*(f+shift))*scale
            line.append((x,h+.018*math.cos(2*j),z,.004,.004))
        m.stroke(line,"ffbf48",finish="signal",sides=6)
for j in range(5):
    a=j*2.4;x=.074*math.cos(a);z=.061*math.sin(a);h=.116-.012*j
    m.stroke([(x,.589,z,.028,.028),(x,.609,z,.035,.031),(x+x*.17,.59+h*.70,z+z*.17,.031,.026),
              (x*1.31,.59+h,z*1.31,.002,.002)],"b0aa47",sides=5,flat=True,finish="lens",
              bands=["83773b","afae45","e5d567"])
m.write("junctioncap")
