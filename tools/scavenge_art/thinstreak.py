"""Thinstreak's serpentine gold-edged backbone and swept ivory ribs hold an open S in space."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from faceted_scutes import PlateStudio
from porcelain import MaskSurface
from sculpt import TAU, unit, rgb
from woodland_shapes import finish

m=PlateStudio()
# The S bends primarily in depth; fine lateral turns keep it three-dimensional
# when the creature turns side-on or the player circles it.
keys=np.array([
    [.073,.132,.213,.006],[-.058,.091,.333,.012],[-.169,.116,.298,.016],
    [-.216,.135,.122,.022],[-.195,.171,-.106,.027],[-.105,.254,-.256,.030],
    [.031,.371,-.275,.033],[.098,.470,-.119,.036],[.090,.523,.097,.035],
    [.017,.582,.252,.032],[-.079,.688,.237,.034],[-.081,.782,.117,.038],
    [-.041,.819,-.021,.042],[-.013,.823,-.127,.045]])
curve=PchipInterpolator(np.arange(len(keys)),keys)
velocity=curve.derivative()


def frame(t):
    p=curve(t);d=unit(velocity(t)[:3])
    u=unit(np.cross(d,[0,1,.03]))
    return p[:3],p[3]*1.16,d,u,unit(np.cross(d,u))


def backbone(lo,hi):
    rings=[]
    for t in np.linspace(lo,hi,1+math.ceil((hi-lo)*8)):
        p,r,d,u,v=frame(t)
        rings.append([p+r*(u*math.cos(a)+v*.70*math.sin(a)) for a in np.arange(18)*TAU/18])
    first=len(m.parts[m.group]["matte"])
    m.loft(rings,"705466")
    for pts,n,c,_,_ in m.parts[m.group]["matte"][first:]:
        x,y,z=(pts+m.joints[m.group]).T
        gilt=.38+.37*np.cos(34*y+13*z-x*11)+.18*n[:,1]
        c[:,:3]=rgb("563e56")+(rgb("c59f86")-rgb("563e56"))*np.clip(gilt,0,1)[:,None]


def ribs(t,k):
    p,r,d,u,v=frame(t)
    for s in [-1,1]:
        lateral=s*u
        length=.059+.047*min(1,t/8)+.024*math.sin(2.3*t)**2
        base=p+lateral*r*.52
        # Tapered ivory bones sweep back from each vertebra. The upper arch
        # carries longer, darker quills which echo the crest behind the skull.
        tip=base+lateral*length*.84-d*.092+v*length*.16
        m.stroke([(*base,r*.36,r*.32),(*(base+lateral*length*.32-d*.006),r*.39,r*.34),
                  (*(base+lateral*length*.74-d*.026),r*.24,r*.19),
                  (*tip,.002,.002)],"d6bd9e",sides=10,bands=["8e6c6f","e3c7a8","dbad82"])
        if 2.0<t<9.2:
            root=p+lateral*r*.55+v*r*.26
            tip=root+lateral*.052-d*.083+v*.036
            m.stroke([(*root,.011,.009),(*(root*.5+tip*.5+d*.011),.010,.008),
                      (*tip,.0013,.0014)],"d1b9a0",sides=8,bands=["8b717c","e0c4a5"])
        if t>9:
            tip=base+lateral*.132-d*.105+np.array([0,.065,.026])
            m.stroke([(*base,.018,.015),(*(base*.60+tip*.4+[0,.014,.007]),.018,.011),
                      (*tip,.002,.002)],"66505e",bands=["86656d","dbb796"],sides=8)
    for s in [-1,1]:
        n=s*u*.59+v*.80
        start=p+n*r*.76+d*.025
        m.scute(start,p+n*r*1.10-d*.049,.022,.013,n,
                ("583950","7b596b","bb9b91","d3b08b"),finish="matte")


backbone(4.82,10.4)
for k,t in enumerate(np.arange(5,10.41,.48)):
    ribs(t,k)
m.joint("Tail",tuple(keys[5,:3]))
backbone(0,5.04)
for k,t in enumerate(np.arange(1.25,4.88,.51)):
    ribs(t,k)
m.joint("Neck",tuple(keys[10,:3]))
backbone(10.23,13)
for k,t in enumerate(np.arange(10.54,13,.36)):
    ribs(t,k)
m.joint("Head",(-.016,.813,-.093))
sections=[(-.386,.779,.012,.012),(-.350,.786,.026,.021),(-.301,.796,.044,.029),
          (-.237,.814,.062,.045),(-.169,.826,.072,.052),(-.104,.825,.063,.045),(-.062,.811,.032,.031)]
m.form(sections,"7e6372")
face=MaskSurface(sections)
for s in [-1,1]:
    m.eye((s*.051,.822,-.236),(s*.76,.13,-.65),.029,.018,"e5a344","553d47")
    m.scute((s*.016,.837,-.280),(s*.070,.882,-.101),.028,.021,(s*.52,.75,-.37),
            ("573953","70516a","b69c9e","e6c09a"))
    for j in range(3):
        p=np.array([s*(.039+.012*j),.850-.012*j,-.148+.020*j])
        tip=p+[s*(.067+.025*j),.128-.025*j,.203+.038*j]
        m.stroke([(*p,.022,.018),(*(p*.7+tip*.3+[0,.012,0]),.025,.016),
                  (*(p*.28+tip*.72+[0,.012,0]),.015,.011),(*tip,.0014,.0014)],
                 "887078",sides=11,bands=["624859","927779","e0b791"])
    for j in range(2):
        p=np.array([s*(.034+j*.023),.855-j*.020,-.224+.022*j])
        m.stroke([(*p,.014,.011),(*(p+[s*.027,.034,.103]),.025,.014),
                  (*(p+[s*.043,.083,.201]),.013,.009),
                  (*(p+[s*.049,.115,.269]),.0012,.0013)],"d6bd9d",
                 sides=10,bands=["6e5467","b69486","e7ccac"])
    face.ridge(m,s,[(-.359,1.74,.002,.002),(-.301,1.88,.003,.003),(-.242,1.94,.003,.002)],"43313e")
    m.stroke([(s*.023,.798,-.303,.002,.002),(s*.033,.810,-.268,.005,.005),
              (s*.043,.811,-.240,.002,.002)],"dec097",sides=9)
finish(m,"thinstreak",{"Head":"Neck"})
