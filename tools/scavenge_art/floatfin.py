"""Floatfin's petalled violet mantle, two veined fins and trailing rose ribbons."""
import numpy as np

from terrestrial_studio import Studio
from sculpt import TAU, rgb, unit
from woodland_shapes import eyes

m = Studio()
angles = np.arange(80) * TAU / 80


def mantle(a, t):
    lat = .012 + t * 1.92
    lobes = .5 + .5 * np.cos(8*a)
    radius = np.sin(lat) * (1 + .09 * lobes * t**4)
    return np.array([.325*radius*np.cos(a), .627+.240*np.cos(lat)-.036*lobes*t**5,
                     -.294*radius*np.sin(a)])


rings = [[mantle(a,t) for a in angles[::-1]] for t in np.linspace(0,1,38)]
rim = np.array(rings[-1])
for scale, rise in [(.98,-.009),(.90,-.012),(.71,.012),(.35,.022),(.03,.020)]:
    rings.append(rim*[scale,1,scale]+[0,rise,0])
m.loft(rings,"ad5bd9")
for p,n,c,uv,idx in m.parts["Body"]["matte"]:
    x,y,z = p.T
    a = np.arctan2(-z/.294,x/.325)
    lat = np.clip((y-.50)/.37,0,1)
    ripple = np.clip(.4+.20*np.sin(3*a+7*lat)+.18*np.cos(6*a-4*lat)+.32*(1-lat),0,1)
    c[:,:3] = rgb("8835b4")+(rgb("e58aee")-rgb("8835b4"))*ripple[:,None]
    rib = .22*np.exp(-np.square(np.sin(4*a)*9))+.34*np.exp(-np.square((lat-.11)*24))
    c[:,:3] += (rgb("ffbce9")-c[:,:3])*rib[:,None]

for s in [-1,1]:
    a = np.pi/2-s*.45
    pt = mantle(a,.77)
    eyes(m,pt,(s*.45,.07,-.89),.057,.065,"23cfeb",pupil="242645",sclera="823caa",slit=.80)
    # Tiny turned-up corners under the eyes.
    smile=[]
    for j,t in enumerate(np.linspace(0,1,9)):
        pt=mantle(np.pi/2+s*.093*t,.879+.014*np.sin(t*np.pi)-.008*t)
        smile.append((*(pt+[0,0,-.003]),.003-.0015*t,.004-.002*t))
    m.stroke(smile,"6d337d",sides=10)
for j in range(8):
    a = j*TAU/8 + .19
    d = np.array([np.cos(a),0,np.sin(a)])
    p = np.array([0,.535,0])+d*.173
    m.stroke([(*p,.047,.036),(*(p+d*.051+[0,-.011,0]),.073,.038),
              (*(p+d*.112+[0,-.047,0]),.053,.022),(*(p+d*.145+[0,-.058,0]),.003,.002)],
             "ce77d8",guide=(d[2],0,-d[0]),sides=16,bands=["b45bc4","dd93df","f2b1e2"])
rng = np.random.default_rng(209)
for i in range(42):
    a,t = rng.uniform(0,TAU),rng.uniform(.25,.88)
    if abs(a-np.pi/2)<.85 and t>.57:
        continue
    p = mantle(a,t)
    size = rng.uniform(.004,.010)
    m.oval(p,(size,size*.8,size),"fce6f0","lens",detail=10)
for s,letter in [(-1,"L"),(1,"R")]:
    # The broad inner face of each upright leaf carries paired pink branching veins.
    root = np.array([s*.116,.826,.024])
    tip = np.array([s*.228,1.123,.092])
    m.joint("Ear"+letter,root)
    m.ear(root,tip,.079,"ad53c6","ec8ccc",outward=(s*.2,.04,-1))
    for k in range(4):
        v=.13+.16*k
        p=root+(tip-root)*v
        p[2]-=.007
        m.stroke([(*p,.007,.006),(*(p+[s*.026,.039,-.003]),.005,.004),
                  (*(p+[s*.044*(1-v),.061,.001]),.002,.002)],"ffd2e4",sides=8)
    # A central rib is also visible from the rear of the fins.
    m.stroke([(*(root+[0,0,.012]),.006,.005),(*(root*.5+tip*.5+[0,0,.043]),.006,.006),
              (*(tip+[0,0,.004]),.001,.002)],"c679ce",sides=9)
    m.stroke([(*root,.006,.005),(*(root*.50+tip*.50+[0,0,-.006]),.005,.005),(*tip,.001,.001)],"f7bada",sides=8)

for j,(x,z,reach) in enumerate([(-.136,-.028,.418),(.036,-.082,.458),(.14,.075,.376),(-.034,.111,.34)]):
    pivot = np.array([x,.544,z])
    m.joint("Tendril%d"%j,pivot)
    ribbon=[]
    for t in np.linspace(0,1,31):
        p=pivot+[.086*np.sin(TAU*t+j*.8)-.086*np.sin(j*.8),-reach*t+.033*t**7,
                 .165*t+.058*np.sin(5.5*t)]
        width=.006+.024*np.sin(np.pi*(.15+.83*t))**.6
        if t>.89:
            width *= (1-t)*9+.04
        twist=.5*np.sin(3.1*t+j)
        u=np.array([np.cos(twist),0,np.sin(twist)])
        v=np.array([-np.sin(twist),0,np.cos(twist)])
        ribbon.append([p+width*(np.cos(a)*u+.43*np.sin(a)*v) for a in -np.arange(14)*TAU/14])
    # Rings run downward, the positive XZ winding points down the tentacle.
    m.loft([r[::-1] for r in ribbon],"d663b3")
    for p,n,c,_,_ in m.parts[m.group]["matte"]:
        wash=np.clip(.56+.40*n[:,0]+.09*np.sin(p[:,1]*24),0,1)
        c[:,:3]=rgb("a642a5")+(rgb("f58bcb")-rgb("a642a5"))*wash[:,None]
m.write("floatfin")
