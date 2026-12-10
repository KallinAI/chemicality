"""Cradlegrub wraps its luminous seed in a curled amber carapace with hooked larval feet."""
import math
import numpy as np
from sculpt import rgb
from terrestrial_studio import Studio
from woodland_shapes import finish

m=Studio()
def seed(p,n):
    x,y,z=p.T
    f=.49+.19*np.sin(32*x+z*13)+.19*np.cos(y*23-z*19)+.12*n[:,1]
    return rgb("8d9b30")+(rgb("e1df58")-rgb("8d9b30"))*np.clip(f,0,1)[:,None]
# Across the open belly the jade seed remains exposed, resting on the two lower rings.
m.form([(-.220,.264,.022,.032),(-.170,.267,.116,.120),(-.067,.282,.164,.166),
        (.030,.276,.177,.174),(.118,.273,.120,.130),(.157,.270,.047,.048)],"b6bd42",paint=seed)
# The body forms a C in the sagittal plane, arching from the front feet to the head.
def segment(k):
    a=-1.93+k*.440
    y=.281+.208*math.sin(a);z=.012+.242*math.cos(a)
    return np.array([0,y,z]),a
for k in range(9):
    c,a=segment(k)
    tangent=np.array([0,math.cos(a),-math.sin(a)]);normal=np.array([0,math.sin(a),math.cos(a)])
    rings=[]
    for t,r in [(-1,.68),(-.78,.94),(-.42,1.04),(.21,1),(.76,.85),(1,.62)]:
        mid=c+t*tangent*.082
        rings.append([mid+np.array([1,0,0])*.176*r*math.cos(h)-normal*.090*r*math.sin(h)
                      for h in np.arange(28)*math.tau/28])
    first=len(m.parts["Body"]["lens"])
    m.loft(rings,"c88c6b",finish="lens")
    for p,n,col,_,_ in m.parts["Body"]["lens"][first:]:
        u=(p-c)@tangent/.082
        edge=np.clip((abs(u)-.47)*1.8+.13*np.cos(p[:,0]*41-k),0,1)
        gold=.53+.24*np.sin(36*p[:,1]+21*p[:,0])+.10*n[:,1]
        color=rgb("b3776d")+(rgb("e9b583")-rgb("b3776d"))*gold[:,None]
        col[:,:3]=color+(rgb("ffda96")-color)*edge[:,None]
for s,side in [(-1,"L"),(1,"R")]:
    for k in range(3):
        z=-.158+.132*k
        x=s*.119
        m.joint("Leg"+side+str(k),(x,.138,z))
        m.stroke([(x,.144,z,.036,.039),(s*.158,.090,z-.008,.045,.039),
                  (s*.172,.054,z-.034,.026,.025),(s*.157,.022,z-.061,.010,.009),
                  (s*.144,.012,z-.073,.002,.002)],"ab774f",sides=12,
                 bands=["a7725d","ca9260","8d614d","b1825e"])
m.joint("Head",(0,.461,-.084))
m.form([(-.244,.379,.040,.041),(-.211,.408,.115,.083),(-.145,.457,.166,.095),
        (-.055,.463,.151,.101),(.009,.443,.079,.070)],"d5a279")
for s in [-1,1]:
    m.eye((s*.124,.428,-.180),(s*.75,.14,-.65),.033,.028,"b47d35","845847")
    m.stroke([(s*.092,.421,-.192,.040,.037),(s*.119,.372,-.225,.039,.030),
              (s*.115,.325,-.239,.030,.026),(s*.091,.291,-.231,.015,.016),
              (s*.068,.280,-.212,.0015,.002)],"ac734e",finish="alloy",sides=14,
             bands=["a77457","cda168","966640","c08959"])
    for k in range(3):
        x=s*(.029+k*.035)
        m.stroke([(x,.488,-.185,.019,.013),(x+s*.010,.526,-.119,.028,.019),
                  (x+s*.023,.519,-.052,.016,.011),(x+s*.028,.497,-.014,.002,.002)],
                 "e7c394",sides=10)
finish(m,"cradlegrub")
