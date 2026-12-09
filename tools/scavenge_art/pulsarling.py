"""Pulsarling's purple vaulted bell contains a starry corona above flowing magenta ribbons."""
import math
import numpy as np
from sculpt import TAU,rgb,unit
from field_forms import FieldSculpt

m=FieldSculpt()
def bell(t,a):
    phi=1.51*t;k=math.sin(phi)
    wave=math.cos(5*a+.40)
    r=.267*k+(.023+.029*wave)*k**6
    return np.array([r*math.sin(a),.393+.258*math.cos(phi)+.053*wave*k**5,-r*math.cos(a)*.97])
angles=np.arange(90)*TAU/90
rings=[[bell(t,a) for a in angles] for t in np.linspace(.006,1,38)]
rings += [[bell(t,a)*[.964,1,.964]-[0,.023,0] for a in angles] for t in np.linspace(.99,.006,15)]
m.loft(rings,"9367a6",finish="lens")
for p,n,col,_,_ in m.parts["Body"]["lens"]:
    x,y,z=p.T
    a=np.arctan2(x,-z);v=(y-.39)/.26
    nebula=np.sin(x*39+3*np.sin(y*26))+np.cos(z*34-x*11)
    gold=np.minimum(abs(np.sin(17*v+2.7*np.sin(3*a)+a*8)),abs(np.sin(9*v-6*a)))
    mix=.40+.19*np.sin(y*42+z*27)+.15*nebula
    color=rgb("56346f")+(rgb("ac70b9")-rgb("56346f"))*np.clip(mix,0,1)[:,None]
    col[:,:3]=color+(rgb("eeaa70")-color)*(.74*np.exp(-np.square(gold/.18)))[:,None]
for j in range(53):
    t=.13+.76*((j*.419)%1);a=j*2.39996;p=bell(t,a)
    normal=unit(np.cross(bell(t,a+.002)-bell(t,a-.002),bell(t+.002,a)-bell(t-.002,a)))
    width=.003+.003*(j%4==0)
    m.oval(p+normal*.002,(width,)*3,"fbd79e","signal",9)
for t,w,col in [(.95,.008,"f4bf54"),(.986,.013,"efb438"),(.998,.006,"ffe9a0")]:
    m.filament([(*bell(t,a),w) for a in np.linspace(0,TAU,116)],col,"signal",8)
# Small papillae and scallops line the illuminated underside of the rim.
for j in range(24):
    a=j*TAU/24;p=bell(.975,a)*[.86,1,.86]-[0,.020,0]
    m.oval(p,(.027,.022,.027),"b484ba","lens",14)
for j in range(8):
    a=(j+.32)*TAU/8;dx,dz=np.sin(a),np.cos(a);side=np.array([dz,0,-dx])
    root=np.array([dx*.122,.395,dz*.128]);m.joint("Tendril"+str(j),root)
    rings=[]
    for t in np.linspace(0,1,37):
        radial=.079*math.sin(math.pi*t)+.056*t
        sway=(.062+.024*(j%3))*math.sin(t*TAU*1.08-.75*j)*t**.78
        p=root+[dx*radial,-(.285+.065*math.cos(2*j))*t+.045*t**5,dz*radial]+side*sway
        w=(.032+.022*math.sin(math.pi*t))*(1-t**1.66)+.0014
        u=side*math.cos(1.5*t)+np.array([dx,0,dz])*math.sin(1.5*t)
        v=np.cross([0,-1,0],u)
        rings.append([p+w*(u*math.cos(b)+v*.34*math.sin(b)) for b in np.arange(18)*TAU/18])
    m.loft(rings,"a1499c",finish="lens")
    for pts,n,c,_,_ in m.parts[m.group]["lens"]:
        x,y,z=pts.T
        gleam=np.clip(.51+.22*np.cos(x*79+z*47-y*24)+.21*n[:,1],0,1)
        c[:,:3]=rgb("813788")+(rgb("de85be")-rgb("813788"))*gleam[:,None]
m.bake("pulsarling")
