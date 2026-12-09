"""A low, heavy coil rises into Etchfang's honeycomb hood, pale belly and twin hooked fangs."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from faceted_scutes import PlateStudio
from porcelain import MaskSurface
from opal import mask_plate
from sculpt import TAU, rgb, unit
from woodland_shapes import finish

m=PlateStudio()
# Each section gives position, shoulder breadth, and depth. The hood broadens
# abruptly at its upper sides while its forward face stays thin like a cobra.
keys=np.array([[-.10,.154,.20,.045,.038],[-.233,.145,.147,.068,.056],[-.281,.134,-.012,.084,.069],
               [-.190,.144,-.181,.100,.084],[-.006,.139,-.232,.116,.093],[.189,.143,-.172,.127,.094],
               [.278,.155,-.007,.126,.101],[.221,.179,.161,.127,.104],[.041,.196,.225,.133,.107],
               [-.110,.231,.167,.133,.119],[-.132,.315,.084,.119,.114],[-.099,.415,.043,.125,.096],
               [-.050,.530,.051,.191,.087],[-.010,.629,.022,.208,.083],[.012,.683,-.052,.161,.077],
               [.009,.704,-.121,.107,.060]])
curve=PchipInterpolator(np.arange(len(keys)),keys)
velocity=curve.derivative()
def frame(t):
    c=curve(t); d=unit(velocity(t)[:3]); turn=np.clip((t-9.5)/2.5,0,1)
    normal=np.array([0,1-turn,turn]);u=unit(np.cross(normal,d))
    return c[:3],c[3],c[4],d,u,unit(np.cross(d,u))

def point(t,a,inflate=1):
    p,r,h,d,u,v=frame(t)
    return p+inflate*(u*r*math.cos(a)+v*h*math.sin(a))

def tube(lo,hi):
    ts=np.linspace(lo,hi,1+round((hi-lo)*9));angles=np.arange(48)*TAU/48
    rings=[[point(t,a) for a in angles] for t in ts]
    first=len(m.parts[m.group]["matte"]);m.loft(rings,"537469")
    for p,n,c,_,_ in m.parts[m.group]["matte"][first:]:
        x,y,z=(p+m.joints[m.group]).T
        a=43*x+21*y-17*z+.57*np.sin(24*y)
        b=39*z+16*y+16*x+.63*np.cos(28*x)
        holes=(np.sin(a)**2+np.sin(b)**2)**.5
        value=np.clip(.44+.24*np.sin(34*y-10*z)+.14*n[:,1],0,1)
        col=rgb("354e4f")+(rgb("889582")-rgb("354e4f"))*value[:,None]
        rim=np.clip((holes-.62)*3.8,0,1)*np.clip((1.03-holes)*3.9,0,1)
        c[:,:3]=col+(rgb("d7a04c")-col)*rim[:,None]

tube(0,10)
for t in np.arange(.95,9.85,.62):
    p,r,h,d,u,v=frame(t)
    for a in [.1,.80,1.53,2.26,3.04]:
        normal=unit(u*math.cos(a)+v*math.sin(a))
        root=point(t,a,1.01)+d*.035
        m.scute(root,point(t,a,1.05)-d*.073,r*.39,.012,normal,
                ("394f50","667669","9caa8e","b49c66"),finish="matte")
# The same golden lattice appears across two groups of dark scales on the coil.
for t0 in [3.25,5.2,7.3]:
    for j in range(5):
        t=t0+.19*j; p,r,h,d,u,v=frame(t)
        lateral=np.sign(np.dot(u,p*np.array([1,0,1])))
        a=(.29+.28*(j%2)) if lateral>0 else math.pi-(.29+.28*(j%2))
        n=unit(u*math.cos(a)+v*math.sin(a))
        pt=point(t,a,1.12); across=unit(np.cross(n,d));radius=.017+.005*(j%2)
        path=[]
        for b in np.linspace(0,TAU,10):
            q=pt+radius*across*math.cos(b)+radius*d*math.sin(b)
            path.append((*q,.003,.003))
        m.stroke(path,"ce9e50",finish="alloy",sides=6)
m.joint("Neck",tuple(keys[10,:3]))
tube(9.84,15)
# The rounded belly shields flatten where the throat meets the side of the hood.
for j,t in enumerate(np.arange(10,14.70,.62)):
    p,r,h,d,u,v=frame(t)
    root=p-v*h*.93-d*.032
    m.scute(root,p-v*h*1.10+d*.086,r*(.68 if t<12 else .47),.018,-v,
            ("707567","abb39a","e0d9b3","acb294"),finish="matte")
# Pits of varied diameter in a warm mineral web stand out along the hood skirts.
for s in [-1,1]:
    for row,angle in enumerate([-.83,-.28,.33,.92,1.47]):
        a=angle if s>0 else math.pi-angle
        for j,t in enumerate(np.arange(11.16+.22*(row%2),14.64,.51)):
            p,r,h,d,u,v=frame(t)
            n=unit(u*math.cos(a)+v*math.sin(a))
            center=point(t,a,1.027)
            rad=(.024+.006*math.cos(j*3+row))*(.82 if row==4 else 1.0)
            across=unit(np.cross(n,d))
            levels=[]
            for scale,lift in [(1,.001),(.91,.007),(.73,.009),(.57,.006),(.05,.004)]:
                levels.append([center+n*lift+across*rad*scale*math.cos(b)+d*rad*scale*.92*math.sin(b)
                               for b in np.arange(9)*TAU/9])
            m.loft(levels,"c69347",finish="alloy",bands=["aa8246","e9ad53","8a864f","254d50"])
m.joint("Head",(.010,.677,-.073))
sect=[(-.343,.674,.027,.024),(-.316,.679,.078,.041),(-.258,.696,.127,.069),
      (-.174,.709,.147,.080),(-.100,.699,.129,.072),(-.035,.682,.062,.046)]
m.form(sect,"718477")
mask=MaskSurface(sect)
for s in [-1,1]:
    mask_plate(m,mask,s,(-.315,-.062),(.23,.55),.33,.025,("5e756c","849587","817f66"))
    mask_plate(m,mask,s,(-.276,-.058),(.89,.98),.19,.021,("465e59","80938b","9c956f"))
    m.eye((s*.104,.710,-.251),(s*.70,.10,-.70),.042,.029,"8ee9ba","444d46",pupil="344c45")
    mask.ridge(m,s,[(-.328,1.07,.003,.002),(-.322,1.12,.007,.007),(-.313,1.13,.004,.003)],"3a4b47")
    mask.ridge(m,s,[(-.325,1.87,.003,.002),(-.294,1.95,.005,.004),(-.234,1.92,.005,.003)],"384944")
    m.stroke([(s*.082,.655,-.270,.020,.022),(s*.090,.629,-.283,.019,.016),
              (s*.095,.591,-.292,.014,.012),(s*.092,.553,-.290,.009,.009),
              (s*.081,.527,-.280,.002,.002)],"a3ce98",finish="lens",sides=14)
finish(m,"etchfang",{"Head":"Neck"})
