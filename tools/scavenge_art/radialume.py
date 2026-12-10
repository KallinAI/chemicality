"""Radialume's golden shell scrolls, rose quartz crown and overlapping chin scales."""
import math
import numpy as np
from sculpt import TAU, rgb, unit
from terrestrial_studio import Studio
from porcelain import MaskSurface
from woodland_shapes import finish
from veined_scutes import scute

m=Studio()
rose,ivory,amber="b9869b","efc8a3","f8bd58"
m.form([(-.264,.222,.072,.071),(-.166,.235,.201,.122),(.022,.224,.249,.134),
        (.203,.214,.217,.120),(.302,.220,.103,.078)],rose)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.141,.165]):
        x=s*(.153+.014*j)
        m.joint("Leg"+side+str(j),(x,.229,z))
        m.stroke([(x,.253,z,.080,.086),(x+s*.025,.157,z+.014,.083,.080),
                  (x+s*.037,.084,z-.016,.063,.070)],"c1989f",sides=18)
        m.oval((x+s*.037,.057,z-.032),(.079,.054,.087),"c49199")
        for k in [-1,0,1]:
            toe=x+s*.035+k*.043
            m.stroke([(toe,.078,z-.072,.028,.028),(toe,.053,z-.098,.032,.024),
                      (toe,.029,z-.138+.011*abs(k),.013,.013),
                      (toe,.023,z-.144+.011*abs(k),.003,.004)],"dfae7b",finish="alloy")
        for k in range(3):
            z0=z+(k-1)*.045
            scute(m,(x+s*.063,.177,z0),(x+s*.081,.090,z0-.017),.033,(s,.33,-.25),
                  "b68295","e6c5aa","deb381",arch=.22,seed=k)
        scute(m,(x+s*.055,.205,z+.026),(x+s*.085,.103,z-.014),.079,(s,.4,-.24),
              rose,"e1b6ac","efc277",arch=.16)
m.joint("Cap",(0,.305,.011))


def cap(t,a):
    phi=t*math.pi*.495
    r=math.sin(phi)
    shell=r*(1+.035*r**6*math.cos(11*a))
    wave=(.026*math.cos(a*11+.15)+.032*math.cos(a))*r**6
    return np.array([.309*shell*math.sin(a),.325+.247*math.cos(phi)+wave,.003-.346*shell*math.cos(a)])


def relief(t,a):
    n=unit(np.cross(cap(t,a+.001)-cap(t,a-.001),cap(t+.001,a)-cap(t-.001,a)))
    return cap(t,a)+n*.005

angles=np.arange(88)*TAU/88
rings=[[cap(t,a) for a in angles] for t in np.linspace(.004,1,34)]
rings += [[cap(t,a)*[.982,1,.982]-[0,.023,0] for a in angles] for t in np.linspace(.995,.004,12)]
m.loft(rings,rose,finish="lens")
for p,n,c,_,_ in m.parts["Cap"]["lens"]:
    x,y,z=(p+m.joints["Cap"]).T
    vein=np.sin(x*37+z*24+2*np.sin(y*23))+np.cos(y*48-16*z)*.6
    gold=np.exp(-vein**2*13)*.52
    base=rgb("bf88a4")+(rgb("e9baa8")-rgb("bf88a4"))*(.5+.26*np.cos(x*30-z*16)+.15*n[:,1])[:,None]
    c[:,:3]=base+(rgb("f3cb81")-base)*gold[:,None]
for j in range(6):
    # Each curl follows the curvature of the carapace; the entering stroke joins the neighboring panel.
    a0=(j+.5)*TAU/6
    path=[]
    for f in np.linspace(.008,1,65):
        theta=f*1.85*TAU-.8;rad=.012+.21*f
        at=relief(.59+rad*math.sin(theta),a0+rad*2.35*math.cos(theta))
        width=.002+.005*math.sin(math.pi*f)**.45
        path.append((*at,width,width))
    m.stroke(path,"e9b357",sides=8,finish="signal")
rim=[(*cap(.997,a),.009,.010) for a in np.linspace(0,TAU,122)]
m.stroke(rim,ivory,finish="alloy",sides=9)
# A row of flared mineral scales breaks the silhouette low around the shell.
for row in range(2):
    count=21-row*3
    for j in range(count):
        a=(j+.5*row)*TAU/count
        n=np.array([math.sin(a),.15,-math.cos(a)])
        if math.cos(a)>.66:
            continue
        end=cap(.98,a)+[0,-.065+.022*row,0]+n*(.013+.012*row)
        start=cap(.81-.053*row,a-.05)+[0,-.022-.015*row,0]
        scute(m,start,end,.053,n,"a87692","e5b3af","edcd9d",arch=.23,seed=j)
# Rose-quartz prisms follow the posterior curve, each with a chipped golden edge.
for j,(t,a,height,size) in enumerate([(.11,2.9,.118,.047),(.26,2.55,.104,.041),
        (.32,3.7,.151,.053),(.48,2.8,.137,.050),(.51,3.65,.111,.043),
        (.60,2.2,.095,.036),(.66,3.1,.101,.041),(.68,3.9,.083,.035)]):
    p=cap(t,a); n=unit(relief(t,a)-p)
    axis=unit(n+[.13*math.sin(j*2),.44,.25]); top=p+axis*height
    m.stroke([(*(p-n*.017),size*.74,size*.83),(*(p+axis*height*.23),size,size*.91),
              (*(p+axis*height*.71),size*.71,size*.65),(*top,.002,.002)],
             "ecc5a7",finish="lens",sides=6,flat=True,bands=["b4838b","dfa6a1","f7d6ab"])
    for k in range(2):
        origin=p+n*.011+[.014*math.cos(j+k),0,.015*math.sin(j+k)]
        m.stroke([(*origin,.016,.015),(*(origin+axis*.037),.018,.014),
                  (*(origin+axis*(.065+.010*k)+[.009,0,0]),.002,.002)],
                 "e0b69d",finish="lens",sides=5,flat=True)
m.joint("Head",(0,.260,-.140))
sections=[(-.373,.240,.045,.029),(-.337,.252,.101,.059),(-.284,.265,.160,.086),
        (-.213,.263,.188,.089),(-.134,.255,.143,.084),(-.096,.249,.080,.054)]
m.form(sections,"cf9eaa")
face=MaskSurface(sections)
for s in [-1,1]:
    m.eye((s*.116,.282,-.301),(s*.65,.10,-.76),.041,.040,"f0ad3c","705055")
    face.ridge(m,s,[(-.360,.91,.003,.002),(-.351,.99,.008,.006),(-.346,.99,.005,.002)],"594451")
    face.ridge(m,s,[(-.354,1.93,.003,.002),(-.330,1.96,.005,.003),(-.308,1.87,.003,.002)],"8d6368")
    for k in range(3):
        z=-.292+.043*k
        p=face.point(s,z,1.78,.007)
        scute(m,p,p+[s*.035,-.047,.077],.035,(s*.81,.10,-.38),
              "b17f91","e5baa4","edcb9f",finish="matte",seed=k)
    for k in range(4):
        a=.25+.39*k
        dx,dz=math.sin(a),-math.cos(a)
        p=(s*.160*dx,.230,-.199+.149*dz)
        scute(m,p,(s*.183*dx,.137+.023*k,-.189+.161*dz),.044,(s*dx,.27,dz),
              "b8808d","e5c2ab","edd2a7",finish="matte",arch=.28,seed=k)
finish(m,"radialume")
