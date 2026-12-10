"""Verdantick's mosaic bell hangs over a small masked face and six ribbon-like curling arms."""
import math
import numpy as np
from sculpt import Model, TAU, rgb, unit
from woodland_shapes import eyes, oval, finish
from opal import play_of_color

m=Model()
def bell(t,a):
    phi=t*math.pi*.495
    s=math.sin(phi)
    flounce=s**6*(.043*math.cos(7*a+.4)+.013*math.sin(3*a))
    # The bell opens over the face, leaving the irises exposed just below its lip.
    notch=max(0,math.cos(a))**4*s**5
    r=s*(.328+flounce)
    return np.array([math.sin(a)*r,.429+.281*math.cos(phi)+.110*notch+.038*s**5*math.cos(7*a+.4),
                     -.011-math.cos(a)*r*.91])

angles=np.arange(72)*TAU/72
rings=[[bell(t,a) for a in angles] for t in np.linspace(.003,1,35)]
# Return along the inner face so there is an open skirt and a visible underside.
for t in np.linspace(.997,.003,24):
    ring=[bell(t,a)*[.94,1,.94]-[0,.018+.006*t,0] for a in angles]
    rings.append(ring)
m.loft(rings,"bb95c1",finish="lens")
for p,n,c,_,_ in m.parts["Body"]["lens"]:
    x,y,z=p.T
    a=np.arctan2(x,-z)
    u=np.clip((y-.426)/.282,0,1)
    color=play_of_color(u*1.73,np.sin(a)*1.4+np.cos(a*2)*.5,4.0)
    crack=np.minimum(abs(np.sin(13*u+4*a+.54*np.cos(3*a))),
                     abs(np.sin(8*u-7*a+.73*np.sin(4*a))))
    line=np.exp(-((crack/.17)**2))*.70
    color+=(rgb("ffe1b6")-color)*line[:,None]
    c[:,:3]=color
# Tile the bell with low, separate mother-of-pearl facets. Each is seated on the
# curved surface with an amber bevel around its perimeter.
for row,(t,half_height,count) in enumerate([(.23,.13,6),(.44,.15,9),(.65,.15,12),(.86,.13,14)]):
    for j in range(count):
        a=(j+row*.46)*TAU/count
        rings=[]
        for radius,lift in [(1,.002),(.89,.005),(.42,.008),(.035,.010)]:
            ring=[]
            for dx,dy in [(-.78,-.46),(-.10,-.94),(.85,-.42),(.92,.29),(.08,.97),(-.92,.44)]:
                v=t+half_height*dy*radius;b=a+dx*radius*2.86/count
                da=bell(v,b+.001)-bell(v,b-.001)
                dt=bell(v+.001,b)-bell(v-.001,b)
                n=unit(np.cross(da,dt))
                ring.append(bell(v,b)+n*lift)
            rings.append(ring)
        m.loft(rings,"bc8eba",finish="lens",
               bands=["dcbda2",["ba8fc1","97aacd","cf9abf","bb9bce"][(j+row)%4],
                      ["d3a9ce","b5bdde","ddb5ca"][(2*j+row)%3]])
path=[]
for a in np.linspace(0,TAU,121):
    p=bell(1,a);path.append((*p,.010,.009))
m.sweep(path,"efd0af",finish="lens",sides=10)
# The radial septa are visible when the bell lifts during its swimming stroke.
for j,a in enumerate(np.arange(21)*TAU/21):
    m.sweep([(* (bell(t,a)*[.92,1,.92]-[0,.028,0]),r,r*.73)
             for t,r in [(.22,.003),(.48,.008),(.77,.008),(.96,.004)]],"a174a4",sides=8)
m.joint("Head",(0,.433,-.061))
oval(m,(0,.427,-.157),(.214,.099,.153),"d9accb",detail=32)
for s in [-1,1]:
    eyes(m,(s*.127,.438,-.280),(s*.53,.08,-.84),.054,.049,"27bfce",pupil="352044",sclera="775887")
    oval(m,(s*.045,.395,-.293),(.030,.015,.016),"ddb5ca",detail=14)
m.sweep([(-.020,.399,-.311,.002,.002),(0,.394,-.312,.003,.003),
         (.020,.399,-.311,.002,.002)],"895e88",sides=8)
for j in range(6):
    a=(j+.5)*TAU/6
    dx,dz=math.sin(a),math.cos(a)
    lateral=np.array([dz,0,-dx])
    root=np.array([dx*.150,.422,dz*.119])
    m.joint("Tendril"+str(j),root)
    # A thick proximal arm tapers into an upturned hook; front and rear arms
    # curl in opposite directions and never share a planar silhouette.
    path=[]
    for t in np.linspace(0,1,36):
        ease=math.sin(math.pi*t/2)
        out=.080*math.sin(t*math.pi)+.053*t
        curl=.112*math.sin(2.25*math.pi*t-.24)*ease*(1 if j%2 else -1)
        p=root+np.array([dx*out,-.307*ease+.106*t**5,dz*out])+lateral*curl
        w=(.056-.020*t)*(1-t**2.5)+.0025
        path.append((*p,w,w*.58))
    m.sweep(path,"b08bbd",guide=lateral,sides=16)
    for p,n,c,_,_ in m.parts[m.group]["matte"]:
        h=(p[:,1]+root[1]-.10)*3
        color=play_of_color(h,p[:,0]*8+2*np.sin(p[:,2]*7),j)
        c[:,:3]=color*(.78+.18*n[:,1,None])
finish(m,"verdantick")
