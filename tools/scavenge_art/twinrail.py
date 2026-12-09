"""Twinrail is a fork-necked bronze and plum glider with flame-tipped flight plumes."""
import math
import numpy as np
from sculpt import rgb,unit
from terrestrial_studio import Studio
from woodland_shapes import finish
m=Studio()
def vane(start,end,w,n,kind):
    p,q=np.asarray(start),np.asarray(end);d=unit(q-p)
    u=unit(np.cross(n,d));v=unit(np.cross(d,u));rings=[]
    for t in np.linspace(.003,.997,16):
        swell=math.sin(t*math.pi)**.65*(1.25-.55*t)
        center=p*(1-t)+q*t+v*w*.31*math.sin(t*math.pi)
        rings.append([center+u*w*swell*math.cos(a)+v*w*swell*.25*math.sin(a)
                      for a in np.arange(14)*math.tau/14])
    i=len(m.parts[m.group]["matte"]);m.loft(rings,"815363")
    for pts,normal,c,_,_ in m.parts[m.group]["matte"][i:]:
        r=pts+m.joints[m.group]-p;t=np.clip(r@d/np.linalg.norm(q-p),0,1);x=(r@u)/w
        fleck=.36+.23*np.cos(x*8-t*12)+.15*normal[:,1]
        base=rgb("49394f")+(rgb("945c65")-rgb("49394f"))*fleck[:,None]
        fire=np.clip((t-.30)*1.30+.40*np.abs(x)+.13*np.sin(34*t+8*x),0,1)
        c[:,:3]=base+(rgb(["e9ab62","ce8972","e3bf86"][kind%3])-base)*fire[:,None]
    path=[]
    for t in np.linspace(.04,.94,10):
        c=p*(1-t)+q*t+v*w*.51*math.sin(math.pi*t)
        w0=.001+.0025*(1-t)
        path.append((*c,w0,w0))
    m.stroke(path,"ce926a",sides=6)
m.form([(-.165,.448,.043,.054),(-.091,.451,.124,.114),(.047,.446,.143,.123),
        (.216,.402,.102,.083),(.303,.361,.028,.038)],"72505d")
for k in range(12):
    a=k*math.tau/12;dx,dz=math.sin(a),math.cos(a)
    vane((.116*dx,.483,.035+.131*dz),(.127*dx,.329,.102+.152*dz),.049,(dx,.23,dz),k)
for s,side in [(-1,"L"),(1,"R")]:
    m.joint("Wing"+side,(s*.099,.463,.035))
    m.stroke([(s*.069,.466,.012,.061,.063),(s*.230,.558,.038,.080,.069),
              (s*.329,.655,.141,.057,.056),(s*.414,.692,.213,.021,.024)],"654456")
    for row,(count,length) in enumerate([(8,.37),(7,.24),(6,.146)]):
        for j in range(count):
            f=j/(count-1)
            root=(s*(.164+.235*f),.480+.186*f+.020*row,.047+.133*f-.025*row)
            tip=(root[0]+s*length*(.21+.72*f),root[1]+length*(.03+.55*f),
                 root[2]+length*(1.02-.24*f))
            vane(root,tip,.052+.004*row,(s*.19,.88,-.24),j+row)
m.joint("Tail",(0,.391,.220))
for s in [-1,1]:
    for j in range(3):
        vane((s*(.011+.016*j),.404,.200),(s*(.107+.062*j),.309-.105*j,.544+.095*j),
             .029+.006*j,(0,1,.18),j)
m.joint("Head",(0,.458,-.121))
for s in [-1,1]:
    x=s*.065
    m.stroke([(s*.037,.450,-.096,.063,.062),(x,.491,-.183,.061,.057),
              (s*.078,.544+.021*s,-.245,.053,.055)],"7c515e")
    y=.555+.022*s; x=s*.078
    m.oval((x,y,-.254),(.068,.054,.096),"926671")
    for side in [-1,1]:
        n=np.array([side*.79,.13,-.59]);eye=np.array([x+side*.053,y+.010,-.298])
        m.oval(eye,(.017,.014,.016),"542f40","lens",16)
        m.oval(eye+n*.011,(.012,.009,.010),"e1ad5c","signal",12)
        vane((x+side*.023,y+.037,-.308),(x+side*.062,y+.069,-.150),.023,(side*.72,.50,-.26),1)
    m.stroke([(x,y-.008,-.314,.044,.024),(x,y-.012,-.364,.031,.019),
              (x,y-.031,-.396,.014,.012),(x,y-.044,-.402,.003,.003)],"b78460",
             bands=["ab765f","e0b57e","ad754f"],sides=14)
finish(m,"twinrail")
