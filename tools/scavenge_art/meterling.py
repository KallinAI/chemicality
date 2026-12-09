"""A furnace eye set into overlapping obsidian cups, propelled by ribbed orange fins."""
import math
import numpy as np
from field_forms import FieldSculpt
from sculpt import TAU, rgb

m=FieldSculpt()
cy=.400
def sphere(phi,a,lift=0):
    return np.array([(.262+lift)*math.sin(phi)*math.cos(a),
                     cy+(.272+lift)*math.sin(phi)*math.sin(a),
                     -(.259+lift)*math.cos(phi)])


m.oval((0,cy,0),(.254,.264,.251),"67353c","matte",34)
# Curved plates tile the entire back and sweep forward like eyelids. A sliver of
# the hot underlying crust appears between adjacent pieces.
for row,(lo,hi,n) in enumerate([(.64,1.12,6),(1.08,1.68,7),(1.64,2.23,6),(2.19,2.72,5),(2.67,3.13,4)]):
    for j in range(n):
        a0=(j+.43*row)*TAU/n
        rings=[]
        for u in np.linspace(.006,.994,14):
            phi=lo+(hi-lo)*u
            arcs=[]
            for v in np.linspace(-1,1,15):
                a=a0+v*(math.pi/n*.97)+.29*math.sin(math.pi*u)+.21*u
                p=phi+.047*math.cos(v*math.pi)+.045*v*math.sin(math.pi*u)
                pad=.011+.015*math.sin(u*math.pi)*(1-v*v)
                arcs.append(sphere(p,a,pad))
            rings.append(arcs+[q+(np.array([0,cy,0])-q)*.066 for q in reversed(arcs)])
        start=len(m.parts["Body"]["alloy"])
        m.loft(rings,"523649",finish="alloy")
        for pts,norm,c,_,_ in m.parts["Body"]["alloy"][start:]:
            x,y,z=pts.T
            crack=np.sin(31*x-18*y+5*np.sin(z*13))+.65*np.cos(23*z+y*29)
            ember=np.exp(-np.square(crack*3.8))*.71
            value=.44+.19*np.cos(z*38-y*20)+.15*norm[:,1]
            stone=rgb("32293e")+(rgb("6a435a")-rgb("32293e"))*value[:,None]
            c[:,:3]=stone+(rgb("cf713c")-stone)*ember[:,None]
        path=[]
        for u in np.linspace(.012,.988,18):
            a=a0+math.pi/n*.97+.29*math.sin(math.pi*u)+.21*u
            phi=lo+(hi-lo)*u-.047+.045*math.sin(math.pi*u)
            path.append((*sphere(phi,a,.013),.0035))
        m.filament(path,"ca7341","signal",6)
# The thick bronze lip guards a domed, honeycomb iris.
m.joint("Head",(0,cy,-.19))
rim=[]
angles=-np.arange(90)*TAU/90
for r,z in [(.167,-.197),(.171,-.210),(.164,-.221),(.158,-.226),(.147,-.229)]:
    rim.append([(r*math.cos(a),cy+r*math.sin(a),z) for a in angles])
m.loft(rim,"9e663e",finish="alloy",bands=["4d3342","ae7744","ce8a47","643c3e"])
iris=[]
for r in np.linspace(.148,.0007,33):
    z=-.228-.046*(1-(r/.148)**2)
    iris.append([(r*math.cos(a),cy+r*math.sin(a),z) for a in angles])
m.loft(iris,"e7a237",finish="signal")
for pts,_,col,_,_ in m.parts["Head"]["signal"]:
    x,y,z=(pts+m.joints["Head"]).T
    y=y-cy;theta=np.arctan2(y,x);r=np.hypot(x,y)/.148
    # Radial flame filaments and dark clinker fragments are inside the cornea.
    veins=.5+.5*np.sin(23*theta+4*np.sin(5*theta)+r*9)
    sparks=.5+.5*np.cos(x*162+y*105)*np.cos(y*138-x*79)
    heat=np.clip(.23+.56*(1-r)+.33*veins+.21*sparks,0,1)
    pigment=rgb("b34822")+(rgb("ffcf4b")-rgb("b34822"))*heat[:,None]
    slit=.028*(np.maximum(0,1-(abs(y)/.119)**1.30))**.70
    dark=np.clip((slit-abs(x))*480,0,1)*(abs(y)<.119)
    col[:,:3]=pigment+(rgb("311c32")-pigment)*dark[:,None]
m.oval((-.041,cy+.059,-.264),(.013,.016,.007),"ffe4a3","signal",16)
m.group="Body"


def fin(root,radial,width,length,seed):
    root=np.array(root);radial=np.array(radial); tangent=np.array([-radial[1],radial[0],0])
    points=[]
    for v in np.linspace(0,1,8):
        ring=[]
        for t in np.linspace(0,1,12):
            rib=.022*math.sin(t*math.pi*5.5+seed)*v
            center=root+[0,0,width*(t-.47)]+radial*(length*(1-.61*t)*v+rib)
            center+=np.array([0,0,.135])*v**1.3
            ring.append(center)
        points.append(ring)
    # Both sides of the thin web carry the same striping; rounded ribs close the leading edge.
    for side in [-1,1]:
        mesh=np.array(points)+side*.003*tangent
        tris=[]
        for k in range(7):
            for j in range(11):
                a=k*12+j
                tris.extend([(a,a+1,a+13),(a,a+13,a+12)])
        if side>0:tris=[t[::-1] for t in tris]
        start=len(m.parts[m.group]["signal"])
        m.surface(mesh.reshape(-1,3),tris,"ee9439","signal")
        for _,_,col,_,_ in m.parts[m.group]["signal"][start:]:
            for j in range(12):
                col[j::12,:3]=rgb("ef932e")*(.54+.46*math.cos(j*1.52)**2)
    for j in [0,3,6,9,11]:
        m.filament([(*row[j],.0048-.002*k/7) for k,row in enumerate(points)],"ffbf52","signal",7)


fin((0,.647,.012),(0,1,0),.157,.164,0)
for s,side in [(-1,"L"),(1,"R")]:
    root=(s*.211,.306,.031)
    m.joint("Flipper"+side,root)
    fin(root,(s*.87,-.49,0),.173,.180,1)
m.bake("meterling")
