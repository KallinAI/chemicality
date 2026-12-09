"""A floating lavender bell with chased golden ribs and trailing marbled ribbons."""
import math
import numpy as np
from sculpt import TAU, rgb
from field_forms import FieldSculpt

m = FieldSculpt()

def dome(t, a):
    phi=t*math.pi*.507
    s=math.sin(phi)
    lip=math.cos(9*a+.29)*s**6
    tier=math.exp(-((t-.73)/.09)**2)*(.023+.008*math.cos(6*a))
    r=s*(.295+.030*s**5+.013*lip+ tier)
    return np.array([r*math.sin(a), .469+.249*math.cos(phi)+.033*lip-tier,
                     -r*.96*math.cos(a)])

def nacre(p,n,c,origin):
    x,y,z=(p+origin).T
    fold=np.sin(49*x+37*z+19*y+2*np.sin(34*y))
    hue=np.clip(.50+.25*fold+.15*np.sin(59*y-46*z)+.12*n[:,1],0,1)
    col=rgb("8355ad")+(rgb("e6aae8")-rgb("8355ad"))*hue[:,None]
    seam=np.exp(-((np.sin(56*y+33*z+32*x+2*fold)/.21)**2))
    c[:,:3]=col+(rgb("ffdec4")-col)*(.33*seam[:,None])

angles=np.arange(90)*TAU/90
rings=[[dome(t,a) for a in angles] for t in np.linspace(.003,1,37)]
rings += [[dome(t,a)*[.96,1,.96]-[0,.013,0] for a in angles] for t in np.linspace(.99,.003,18)]
m.loft(rings,"be8bd3",finish="lens")
for p,n,c,_,_ in m.parts["Body"]["lens"]:
    nacre(p,n,c,m.joints["Body"])

def ribbon_on_bell(points,r,color,finish):
    m.sweep([(*(dome(t,a)*[1.008,1,1.008]+[0,.003,0]),r,r*.79) for t,a in points],
            color,finish=finish,sides=8)

# A low frill and a second, higher festoon trace the edge from every angle.
ribbon_on_bell([(1,a) for a in np.linspace(0,TAU,145)],.007,"ffcea9","alloy")
ribbon_on_bell([(.76+.058*math.cos(9*a+.29),a) for a in np.linspace(0,TAU,145)],.007,"ffc377","alloy")
for j in range(6):
    a=j*TAU/6+.18
    ribbon_on_bell([(t,a+.090*math.sin(math.pi*t)) for t in np.linspace(.09,.64,23)],.009,"e9a952","alloy")
    end=dome(.64,a+.081)
    m.oval(end*1.007,(.016,.019,.016),"e9b95f","alloy",14)
    ribbon_on_bell([(.61+.085*math.sin(math.pi*u),a+TAU/6*u) for u in np.linspace(0,1,23)],.007,"f7bf6f","alloy")
# Tiered turned finial.
for y,w,h,col in [(.716,.051,.009,"b98242"),(.727,.033,.010,"efbc72"),(.740,.015,.017,"9b6747"),(.756,.028,.008,"f5c987"),(.764,.014,.010,"fed99b")]:
    m.oval((0,y,0),(w,h,w),col,"alloy",18)

m.joint("Head",(0,.480,-.110))
m.oval((0,.472,-.167),(.130,.052,.093),"aa7dbc","lens")
for s in [-1,1]:
    m.oval((s*.060,.482,-.247),(.028,.013,.009),"513661","matte",14)
    m.oval((s*.061,.484,-.254),(.013,.008,.006),"d3adfa","signal",12)

for j in range(6):
    a=(j+.23)*TAU/6
    dx,dz=math.sin(a),math.cos(a)
    lateral=np.array([dz,0,-dx]);root=np.array([dx*.132,.468,dz*.125])
    m.joint("Tendril"+str(j),root)
    path=[]; vein=[]
    for t in np.linspace(0,1,43):
        ease=math.sin(t*math.pi*.5)
        drop=.319+.050*(j%3)
        # Tapering planar scrolls curl upwards and then inwards at their tips.
        curl=.072*math.sin(t*math.pi*2.65+.59*j)*ease+(.040+.018*(j%2))*t
        rad=.058*math.sin(t*math.pi)+.035*t
        p=root+np.array([dx*rad,-drop*ease+.076*t**5,dz*rad])+lateral*curl
        w=.002+.044*(1-t**2.7)+.008*math.sin(t*math.pi)**2
        path.append((*p,w,w*.54))
        vein.append((*(p+lateral*w*.80),w*.069+.0005,w*.069+.0005))
    m.sweep(path,"c697d4",finish="lens",guide=lateral,sides=18)
    for p,n,c,_,_ in m.parts[m.group]["lens"]:
        nacre(p,n,c,root)
    m.sweep(vein,"f3c2dc",finish="lens",sides=7)
m.bake("shieldchime")
