"""Catalyss, the platinum cobra with webbed gold-lined hood and emerald-set ivory coils."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from faceted_scutes import PlateStudio
from porcelain import MaskSurface
from sculpt import TAU, rgb, unit
from woodland_shapes import finish

m=PlateStudio()
keys=np.array([
    [-.226,.154,.049,.026],[-.192,.145,.151,.060],[-.075,.133,.232,.089],
    [.119,.125,.250,.101],[.270,.132,.145,.116],[.267,.146,-.056,.125],
    [.140,.149,-.201,.123],[-.054,.147,-.221,.120],[-.211,.165,-.116,.115],
    [-.253,.220,.042,.121],[-.180,.277,.149,.118],[-.076,.363,.132,.107],
    [-.017,.470,.065,.100],[.007,.586,.002,.087],[.016,.690,-.017,.077],[.010,.758,-.113,.067]])
curve=PchipInterpolator(np.arange(len(keys)),keys)
derivative=curve.derivative()
def frame(t):
    x,y,z,r=curve(t);axis=unit(derivative(t)[:3]);f=np.clip((t-9)/3,0,1)
    u=unit(np.cross([0,1-f,f],axis));return np.array([x,y,z]),r,axis,u,np.cross(axis,u)
def skin(t,a,lift=0):
    p,r,d,u,v=frame(t)
    return p+(r+lift)*(math.cos(a)*u+.96*math.sin(a)*v)
def body(lo,hi):
    ts=np.linspace(lo,hi,int((hi-lo)*12)+1)
    angles=np.arange(48)*TAU/48
    rings=[[skin(t,a) for a in angles] for t in ts]
    first=len(m.parts[m.group]["matte"])
    m.loft(rings,"dfd2ca")
    _,_,c,_,_=m.parts[m.group]["matte"][first]
    t,a=np.meshgrid(ts,angles,indexing="ij");t=t.ravel();a=a.ravel()
    net=np.minimum(abs(np.sin(3.8*t+5*a)),abs(np.sin(3.8*t-5*a)))
    border=np.clip(1-net/.31,0,1)
    base=rgb("c2b4c6")+(rgb("f3dfcf")-rgb("c2b4c6"))*(.42+.35*np.cos(a)+.13*np.sin(t*7+a*3))[:,None]
    c[:,:3]=base+(rgb("dba755")-base)*border[:,None]
    # Two continuous families of gilt lines describe diamond scales over the
    # full circumference; the wide spaces retain a pearly, finely shaded center.
    for hand in [-1,1]:
        for j in range(8):
            vein=[]
            for t in np.linspace(lo,hi,1+int((hi-lo)*17)):
                a=j*TAU/8+hand*t*.78
                r=.0022+.0009*math.sin(j+t)**2
                vein.append((*skin(t,a,.003),r,r))
            m.stroke(vein,"c89b57",finish="alloy",sides=5)
body(0,10.02)
# Emerald cabochons trace the outer shoulder of the low coil, and repeat on the far side.
for t in np.arange(1.5,9.75,.64):
    p,r,d,u,v=frame(t)
    for sign in [-1,1]:
        n=unit(sign*u*.62+v*.79)
        center=p+n*r
        b=unit(np.cross(d,n));rings=[]
        for scale,h in [(1,.003),(.85,.006),(.70,.010),(.37,.015),(.05,.017)]:
            rings.append([center+b*.025*math.cos(a)*scale+d*.035*math.sin(a)*scale+n*h for a in np.arange(16)*TAU/16])
        m.loft(rings,"53ad8b",finish="lens",bands=["bb995e","e6bf69","519c85","85c7a7"])
m.joint("Neck",tuple(keys[10,:3]));body(9.83,15)
# A pair of convex, widely flared hood membranes grow behind the narrow breast.
for s in [-1,1]:
    def hood(t,f):
        width=.043+.177*math.sin(math.pi*t)**.66
        return np.array([s*(.051+f*width),.406+.339*t+.043*f*math.sin(math.pi*t),
                         .066+.066*(1-t)+.096*f**2])
    rings=[]
    ts=np.linspace(.003,.997,35)
    for t in ts:
        ring=[hood(t,f)+[0,0,-.018*math.sin(math.pi*f)] for f in np.linspace(0,1,25)]
        ring += [hood(t,f)+[0,0,.024*math.sin(math.pi*f)+.008] for f in np.linspace(1,0,25)]
        rings.append(ring if s<0 else ring[::-1])
    start=len(m.parts["Neck"]["alloy"])
    m.loft(rings,"ddcfd0",finish="alloy")
    for p,_,c,_,_ in m.parts["Neck"]["alloy"][start:]:
        x,y,z=(p+m.joints["Neck"]).T
        lines=np.minimum(abs(np.sin(49*y+40*abs(x))),abs(np.sin(43*y-39*abs(x))))
        band=np.clip(1-lines/.25,0,1)
        shade=.51+.29*np.sin(x*33-y*21)
        cream=rgb("bdafc6")+(rgb("f5e2ce")-rgb("bdafc6"))*shade[:,None]
        c[:,:3]=cream+(rgb("d19c57")-cream)*band[:,None]
    for k in range(-3,6):
        for hand in [-1,1]:
            grid=[]
            for t in np.linspace(.04,.97,31):
                f=hand*(t-.48)*1.36+k*.24
                if .02<f<.98:
                    p=hood(t,f)+[0,0,-.021*math.sin(math.pi*f)-.004]
                    grid.append((*p,.0024,.0024))
            if len(grid)>1:
                m.stroke(grid,"cba868",finish="alloy",sides=5)
    for f in [.04,.98]:
        m.stroke([(*hood(t,f),.009,.009) for t in np.linspace(.014,.988,22)],"dab574",finish="alloy")
    for j,(height,reach) in enumerate([(.51,.096),(.67,.081),(.87,.074)]):
        p=hood(height,.95)
        m.stroke([(*p,.019,.020),(*(p+[s*.050,-.014,.028]),.016,.016),
                  (*(p+[s*reach,-.047,.048]),.011,.012),(*(p+[s*reach,-.085,.038]),.007,.007),
                  (*(p+[s*(reach-.024),-.101,.022]),.002,.002)],"d3b87f",finish="alloy")
# Distinct overlapping ventral shields along the breast, with amber borders.
for t in np.linspace(10.3,14.9,9):
    p,r,d,u,v=frame(t)
    pts=[]
    for a in np.linspace(-2.8,-.34,15):
        n=math.cos(a)*u+math.sin(a)*v
        rr=.004+.004*(-math.sin(a))
        pts.append((*(p+n*(r+.004)-d*.020*(-math.sin(a))),rr,rr*.72))
    m.stroke(pts,"b99060",sides=8)
m.joint("Head",(.016,.703,-.040))
head=[(-.302,.740,.018,.016),(-.270,.747,.053,.031),(-.211,.761,.090,.042),
      (-.136,.768,.114,.058),(-.056,.754,.103,.056),(.022,.737,.059,.045)]
m.form(head,"e4d6d0")
mask=MaskSurface(head)
for s in [-1,1]:
    m.eye((s*.080,.773,-.204),(s*.68,.20,-.70),.033,.021,"df9d38","86745d")
    for j in range(2):
        mask.ridge(m,s,[(-.245,.52+j*.34,.004,.003),(-.199,.55+j*.32,.007,.005),
                        (-.133,.51+j*.30,.007,.005),(-.068,.48+j*.29,.004,.002)],"c8a570")
    for j in range(3):
        p=mask.point(s,-.201+j*.021,.48+.31*j,.008)
        m.stroke([(*p,.020,.019),(*(p+[s*.029,.032,.084]),.036,.025),
                  (*(p+[s*.048,.070,.161]),.027,.018),(*(p+[s*.066,.087,.220]),.014,.012),
                  (*(p+[s*.079,.076,.246]),.003,.003)],"e3d5cb",finish="alloy",
                 bands=["c0a784","f0dbbd","d9c8be","c3a472"])
    mask.ridge(m,s,[(-.280,.97,.004,.002),(-.267,1.04,.005,.005),(-.258,1.06,.004,.002)],"756962")
    mask.ridge(m,s,[(-.279,1.99,.003,.002),(-.235,1.99,.003,.004),(-.191,1.88,.004,.002)],"9a8179")
finish(m,"catalyss",{"Head":"Neck"})
