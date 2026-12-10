"""Brightfinder's single slit eye looks through a wreath of curling violet lens petals."""
import math
import numpy as np
from sculpt import TAU, rgb, unit
from scipy.interpolate import PchipInterpolator
from terrestrial_studio import Studio

m=Studio()
eye_y=.452
m.oval((0,eye_y,.009),(.195,.192,.178),"8b6b9b","lens",38)


def paint(first, seed, origin):
    for points,n,colors,_,_ in m.parts[m.group]["lens"][first:]:
        x,y,z=(points+m.joints[m.group]-origin).T
        wave=np.cos(x*27+y*31+seed)+.46*np.cos(y*57-z*33)
        violet=np.clip(.46+.25*wave+.15*n[:,1],0,1)
        color=rgb("8d669f")+(rgb("c69bcd")-rgb("8d669f"))*violet[:,None]
        vein=np.exp(-(np.sin(x*77+z*63+2.4*np.sin(y*37+seed))/.23)**2)
        colors[:,:3]=color+(rgb("ead1da")-color)*(.60*vein[:,None])


def petal(j, back):
    a=(j+.42*back)*TAU/(8 if back else 7)
    radial=np.array([math.sin(a),math.cos(a),0])
    across=np.array([math.cos(a),-math.sin(a),0])
    root=np.array([0,eye_y,.015])+radial*(.079 if back else .105)+[0,0,.143 if back else -.114]
    axis=[]
    droop=max(0,-math.cos(a))
    # The underside forms narrow curling tentacles, the top and back roll up
    # around the eye like broad rose petals. Reverse the hook at the far side.
    turn=(-1 if back else 1)
    radial_curve=PchipInterpolator([0,.32,.62,.84,1],[0,.092,.158,.164,.104])
    side_curve=PchipInterpolator([0,.32,.62,.84,1],[0,-.014,.010,.084,.137])
    for t in np.linspace(0,1,35):
        p=root+radial*radial_curve(t)+across*turn*side_curve(t)
        p[1]-=.203*droop*t**1.45
        p[2]+=(1 if back else -1)*(.015*t+.062*math.sin(t*math.pi))
        axis.append(p)
    n=np.array([0.,0,1 if back else -1]);rings=[]
    for k,p in enumerate(axis):
        t=k/(len(axis)-1)
        d=unit(axis[min(k+1,len(axis)-1)]-axis[max(0,k-1)])
        u=unit(np.cross(n,d));v=np.cross(d,u)
        width=(.054*(1-t)+.069*math.sin(t*math.pi)**.8)*(1-.76*t)*(1-.30*droop*t)+.0012
        rings.append([p+u*width*math.cos(b)+v*width*(.35*math.sin(b)+.25*math.cos(b)**2)
                      for b in np.arange(20)*TAU/20])
    first=len(m.parts[m.group]["lens"])
    m.loft(rings,"bc99c6",finish="lens")
    paint(first,j+3*back,root)
    for edge in [0,10]:
        line=[]
        for k in range(1,len(rings),2):
            rr=.0028*(1-k/len(rings))+.0009
            line.append((*rings[k][edge],rr,rr))
        m.stroke(line,"dcbfca",finish="lens",sides=6)


for back,count in [(1,8),(0,7)]:
    for j in range(count):
        a=(j+.42*back)*TAU/count
        m.joint("Tendril"+str(j+7*back),(math.sin(a)*.129,eye_y+math.cos(a)*.129,.10 if back else -.05))
        petal(j,back)
# Facets radiate around a vertical diamond pupil. The raised bronze rim sits
# forward of the globe and continues underneath the moving petals.
# The rear pole is a fluted, closed whorl. Its spiral joins the petal roots.
m.group="Body"
for k in range(7):
    path=[]
    for t in np.linspace(.035,.94,20):
        a=k*TAU/7+1.8*t;r=.148*t
        p=(r*math.sin(a),eye_y+r*math.cos(a),.010+.179*math.sqrt(1-(r/.192)**2))
        w=.002+.007*math.sin(t*math.pi)
        path.append((*p,w,.6*w))
    m.stroke(path,"b996be",sides=8,finish="lens")
m.joint("Head",(0,eye_y,-.10))
for i,(r0,r1,z0,z1) in enumerate([(.124,.118,-.142,-.163),(.118,.111,-.163,-.170)]):
    rings=[]
    for radius,z in [(r0,z0),(r1,z1)]:
        rings.append([(radius*math.sin(a),eye_y+radius*math.cos(a),z) for a in np.arange(56)*TAU/56])
    m.loft(rings,"9c719e" if i==0 else "e0b8cf",finish="lens")
rings=[]
for r in np.linspace(1,.002,30):
    rings.append([(.110*r*math.sin(a),eye_y+.109*r*math.cos(a),-.170-.034*(1-r*r)) for a in np.arange(90)*TAU/90])
m.loft(rings,"ac67c6",finish="signal")
for points,_,colors,_,_ in m.parts["Head"]["signal"]:
    x,y,z=(points+m.joints["Head"]-[0,eye_y,0]).T
    a=np.arctan2(y,x);r=np.hypot(x,y)/.11
    ray=np.clip(.43+.21*np.cos(28*a+3*r)+.12*np.cos(41*a-r*17)+.35*(1-r),0,1)
    iris=rgb("773a9e")+(rgb("e6b6f1")-rgb("773a9e"))*ray[:,None]
    slit=.019*np.maximum(0,1-(abs(y)/.092)**1.32)**.68
    dark=np.clip((slit-abs(x))*560,0,1)*(abs(y)<.092)
    colors[:,:3]=iris+(rgb("4b235e")-iris)*dark[:,None]
m.oval((-.026,eye_y+.036,-.200),(.010,.014,.005),"f7dcf3","signal",14)
m.write("brightfinder")
