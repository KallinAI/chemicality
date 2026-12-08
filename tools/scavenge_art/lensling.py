"""A scalloped opal jelly with a recessed lilac face and five curling oral arms."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from sculpt import TAU,rgb
from field_forms import FieldSculpt
from woodland_shapes import eyes

m=FieldSculpt()

def bell(theta,azimuth):
    radius=np.sin(theta)
    scallop=np.cos(7*azimuth+.32)
    r=.312*radius*(1+.050*scallop*radius**5)
    return np.array([r*np.cos(azimuth),.430+.314*np.cos(theta)+.025*scallop*radius**7,
                     .012+r*np.sin(azimuth)*.945])

# Fold the mantle back into itself; the underside is a cupped, plum-colored
# surface, visible between the face, tentacles and raised lip.
angles=np.linspace(0,TAU,85)[:-1]
rings=[]
for t in np.linspace(.004,1.62,32):
    rings.append([bell(t,a) for a in angles])
for t in np.linspace(1.62,.005,26):
    shell=[]
    for a in angles:
        p=bell(t,a)
        p[[0,2]]*=.945
        p[1]-=.021+.062*np.cos(t)**2
        shell.append(p)
    rings.append(shell)
m.loft(rings,"b48acb",finish="lens")
for p,n,c,_,_ in m.parts["Body"]["lens"]:
    x,y,z=p.T
    light=np.clip(.36+.32*n[:,1]+.29*np.cos(x*17-z*12+2*y),0,1)[:,None]
    pigment=rgb("9a69ad")+(rgb("e7a7cd")-rgb("9a69ad"))*light
    flicker=np.sin(24*x+38*y+np.sin(z*24))*np.cos(32*z-37*x)*np.sin(38*y-z*8)
    flecks=np.clip((flicker-.24)*1.9,0,.94)[:,None]
    palette=np.where((np.sin(z*26-y*31)>0)[:,None],rgb("9bdded"),rgb("ffe4aa"))
    pigment+=(palette-pigment)*flecks
    violet=np.clip((-n[:,1]-.15)*1.4,0,.8)[:,None]
    c[:,:3]=pigment+(rgb("80548e")-pigment)*violet

# Pearl piping bordering the lilac bell, plus thin golden suture lines.
for t,r,col in [(1.45,.004,"f9d3b6"),(1.614,.009,"f0bdd1")]:
    rim=[]
    for a in np.linspace(0,TAU,100):
        p=bell(t,a);p[[0,2]]*=1.006
        rim.append((*p,r))
    m.filament(rim,col,"lens",sides=8)
for k in range(7):
    a=TAU*k/7+.19
    line=[]
    for t in np.linspace(.16,1.45,22):
        aa=a+.095*np.sin(t*3+k)
        p=bell(t,aa);p[1]+=.0024
        p[[0,2]]*=1.005
        r=.002+.0025*math.sin(math.pi*(t-.16)/1.29)**.5
        line.append((*p,r))
    m.filament(line,"e9bcc2","lens",sides=7)
    # Fine mottled gems scatter across the top planes like mother-of-pearl.
    for j in range(6):
        t=.31+.191*j+.052*np.sin(k*9+j)
        aa=a+.16+.09*np.sin(j*5+k)
        p=bell(t,aa)
        m.oval(p,(.009+.005*(j%2),.007,.014),["fff0bb","e2d6f5","a9ddef"][(j+k)%3],"lens",12)
        # Irregular flecks follow the curvature of the pearl, with a gold core
        # beside blue and pale-rose inclusions.
        for dt,da,col in [(.02,.08,"a6ddf1"),(-.05,.06,"fad7a7")]:
            corners=np.array([bell(t+dt,aa+da),bell(t+dt+.039,aa+da+.015),
                              bell(t+dt+.048,aa+da+.087),bell(t+dt+.009,aa+da+.061)])
            normal=p-[0,.43,.012]
            corners+=.0023*normal/max(.01,np.linalg.norm(normal))
            if np.dot(np.cross(corners[1]-corners[0],corners[2]-corners[0]),normal)<0:
                corners=corners[::-1]
            m.surface(corners,[(0,1,2),(0,2,3)],col,"lens",flat=True)

# The child-like face peeks out below the mantle's raised anterior scallop.
m.oval((0,.407,-.084),(.197,.114,.200),"d4a6cf",sides=36)
for s in [-1,1]:
    c=np.array([s*.094,.395,-.250])
    n=np.array([s*.41,.04,-.91])
    eyes(m,c+n*.014,n,.046,.041,"4cb9df",pupil="644482",sclera="986497",slit=.65)
m.oval((0,.372,-.281),(.013,.009,.011),"b67e9e",sides=14)
m.filament([(-.013,.363,-.279,.0025),(0,.360,-.283,.003),(.013,.363,-.279,.0025)],"885875",sides=7)

for k,(angle,length,bend) in enumerate([(-2.42,.256,-.19),(-1.20,.298,.17),(.04,.219,-.18),(1.48,.264,.16),(2.69,.212,.20)]):
    # Lateral offsets in the tentacle's radial plane create a recurved soft tip.
    radial=np.array([np.cos(angle),0,np.sin(angle)])
    tang=np.array([-np.sin(angle),0,np.cos(angle)])
    pivot=np.array([.126*radial[0],.370,.126*radial[2]])
    m.joint("Tendril"+str(k),pivot)
    controls=np.array([(0,0,0,.043),(.18,.01,.017,.041),(.39,.040,-.008,.039),
                       (.60,.057,-.051,.029),(.78,.045,-.069,.025),(.94,.036,-.046,.018),(1,.030,-.017,.002)])
    shape=PchipInterpolator(controls[:,0],controls[:,1:],axis=0)
    section=[]
    for t in np.linspace(0,1,31):
        drift,curl,r=shape(t)
        p=pivot+radial*(drift+length*.18*t)+tang*(bend*t*.65+curl)
        p[1]-=length*(t-.43*t**5)
        p+=tang*.11*t**5
        section.append((*p,r,r*.89))
    m.sweep(section,"ca96c4",sides=16)
    stripe=[]
    for idx,(x,y,z,r,_) in enumerate(section[1:-2]):
        f=idx/(len(section)-4)
        stripe.append((x+radial[0]*r*.88,y,z+radial[2]*r*.88,.0026+.002*np.sin(f*np.pi)))
    m.filament(stripe,"ecc8d8","lens",sides=6)
m.bake("lensling")
