"""Puffjack's translucent-looking lobed bell, lantern stalk and six involute arms."""
import math
import numpy as np
from sculpt import Model, TAU, rgb
from field_finish import save_field_sculpt

m = Model()


def cap(a, t, extra=0):
    # t=0 at crown, 1 at the projecting scalloped skirt.
    theta = t*1.69
    lobe = math.cos(8*a)
    radius = .432*math.sin(theta)*(1 + (.018+.06*t**5)*lobe) + extra
    return (math.cos(a)*radius, .56+.394*math.cos(theta)-.04*lobe*t**5, -math.sin(a)*radius*.95)


angles = np.arange(96)*TAU/96
rings = [[cap(a,t) for a in angles] for t in np.linspace(.008,1,39)]
# Close the lower lip with a rolled-under hem and a recessed underside.
for scale,dy in [(.99,-.014),(.96,-.029),(.87,-.027),(.64,-.009),(.35,-.025),(.04,-.018)]:
    rings.append([(x*scale,y+dy,z*scale) for x,y,z in rings[38]])
m.loft([r[::-1] for r in rings],"e96454")
for p,n,c,_,_ in m.parts["Body"]["matte"]:
    x,y,z=p.T
    a=np.arctan2(-z/.95,x)
    t=np.arccos(np.clip((y-.56)/.394,-1,1))/1.69
    cloud=.5+.24*np.cos(3*a+6*t)+.13*np.sin(11*a-8*t)+.13*np.cos(9*t)
    tint=np.clip((t-.37)*1.63+.26*cloud,0,1)
    c[:,:3]=rgb("bc3358")+(rgb("ffa153")-rgb("bc3358"))*tint[:,None]
    seam=np.exp(-(np.sin(a*4)*11)**2)*np.clip(t*1.4,0,1)
    c[:,:3]+=(rgb("ffd28e")-c[:,:3])*(.58*seam[:,None])

def oval(p,r,color,finish="matte"):
    m.orb(p,r,color,sides=24,rings=14,finish=finish)

# Flecks of suspended amber and opal on the mantle.
rng=np.random.default_rng(128)
for j in range(66):
    a=rng.uniform(0,TAU)
    t=rng.uniform(.21,.92)
    width=rng.uniform(.005,.014)
    p=cap(a,t,.002)
    m.orb(p,(width,width*.81,width),"ffd09b" if j%4 else "ffe9a9", sides=9, rings=5, finish="lens")
for side in [-1,1]:
    a=math.pi/2-side*.49
    p=np.array(cap(a,.68))
    outward=np.array([side*.45,.31,-.83])
    oval(p+outward*.004,(.066,.078,.052),"a94445")
    oval(p+outward*.020,(.057,.066,.043),"4e3245","lens")
    oval(p+outward*.033,(.045,.053,.036),"34adac","lens")
    oval(p+outward*.048,(.030,.036,.022),"215168","lens")
    oval(p+outward*.061+[-.007,.014,0],(.012,.014,.008),"e0fff1","signal")
# Overlapping oral lobes form a second, smaller ruffle below the mantle.
for j in range(9):
    a=j*TAU/9
    oval((.28*math.cos(a),.479,-.267*math.sin(a)),(.091,.054,.089),"ed8559")
for j in range(6):
    a=(j+.5)*TAU/6
    dx,dz=math.cos(a),math.sin(a)
    ox,oz=dx*.235,dz*.235
    m.joint("Tendril%d"%j,(ox,.483,oz))
    path=[]
    for t in np.linspace(0,1,40):
        # A hanging arm hooks outward, then spirals inward around a small hollow.
        if t < .42:
            fraction=t/.42
            reach=.028*fraction
            y=.491-.162*fraction
            sideways=0
        else:
            fraction=(t-.42)/.58
            angle=fraction*TAU*.90
            radius=.083*(1-.73*fraction)
            # Spirals lie in vertical planes tangent to the bell, so curled
            # tips read in profile between the nearer and farther arms.
            reach=.028+.048*fraction
            sideways=.083-math.cos(angle)*radius
            y=.329-math.sin(angle)*radius
        thick=.043*(1-t)**.72+.0025
        path.append((ox+dx*reach-dz*sideways,y,oz+dz*reach+dx*sideways,thick,thick*.85))
    m.sweep(path,"c26942",sides=17)
    for p,_,c,_,_ in m.parts[m.group]["matte"]:
        y=(p+m.joints[m.group])[:,1]
        band=np.clip(.52+.34*np.sin(y*88+j*.46)-.6*(y-.26),0,1)
        c[:,:3]=rgb("aa453c")+(rgb("fda95b")-rgb("aa453c"))*band[:,None]

m.joint("Lure",(0,.934,0))
m.sweep([(0,.926,.015,.058,.055),(-.016,.975,.028,.037,.038),(-.035,1.032,.029,.025,.027),
         (-.052,1.095,.003,.021,.024),(-.041,1.145,-.035,.025,.029),(-.008,1.165,-.056,.031,.033)],
        "cb5143",sides=22)
oval((.017,1.159,-.061),(.053,.042,.040),"fa8060","lens")
oval((.026,1.170,-.087),(.024,.021,.016),"ffcb70","signal")
save_field_sculpt(m,"puffjack")
