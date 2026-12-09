"""A hovering emerald lance with sheared ears, split crystal tines and pale caudal fins."""
import math
import numpy as np
from field_forms import FieldSculpt
from sculpt import rgb,unit

m=FieldSculpt()
def blade(base,knee,tip,width,normal,seed):
    a,b,c=map(np.array,(base,knee,tip))
    rings=[]
    for t in np.linspace(.002,.998,16):
        center=(1-t)**2*a+2*t*(1-t)*b+t*t*c
        axis=unit((1-t)*(b-a)+t*(c-b)); across=unit(np.cross(normal,axis));up=unit(np.cross(axis,across))
        w=width*math.sin(math.pi*t)**.78*(1.2-.38*t)
        rings.append([center+w*(across*x+up*y) for x,y in [(1,0),(.59,.33),(.08,.49),(-.59,.28),
                                                            (-1,0),(-.49,-.24),(.04,-.37),(.64,-.18)]])
    start=len(m.parts[m.group]["alloy"]);m.loft(rings,"396d77",finish="alloy")
    for v,n,col,_,_ in m.parts[m.group]["alloy"][start:]:
        x,y,z=(v+m.joints[m.group]).T
        pattern=.46+.22*n[:,1]+.18*np.cos(32*z+23*y+seed)+.11*np.sin(x*35-z*24)
        stone=rgb("244651")+(rgb("50a99c")-rgb("244651"))*pattern[:,None]
        vein=np.exp(-(np.sin(x*32+y*48+z*28+seed)*4.3)**2)
        col[:,:3]=stone+(rgb("8bdcd5")-stone)*(.62*vein[:,None])
    m.filament([(*r[0],.001+.0034*math.sin(math.pi*k/(len(rings)-1))) for k,r in enumerate(rings)],
               "62c4c4","lens",6)
def sail(origin,upper,lower,tip):
    o,u,l,t=map(np.array,(origin,upper,lower,tip));n=unit(np.cross(u-o,l-o))
    cross=[]
    for k in np.linspace(0,1,19):
        p=(1-k)**2*u+2*k*(1-k)*t+k*k*l
        row=[]
        for f in np.linspace(.014,1,12):
            row.append(o*(1-f)+p*f+n*.015*math.sin(f*math.pi)*(1-k*.6))
        cross.append(row)
    pts=np.array(cross); idx=[]
    for i in range(18):
        for j in range(11):
            a=i*12+j;idx+= [(a,a+1,a+13),(a,a+13,a+12)]
    for s in [-1,1]:
        start=len(m.parts[m.group]["lens"])
        m.surface((pts+s*.002*n).reshape(-1,3),idx if s>0 else [q[::-1] for q in idx],"b4dcca",finish="lens")
        for v,_,col,_,_ in m.parts[m.group]["lens"][start:]:
            x,y,z=(v+m.joints[m.group]).T
            light=.45+.28*np.cos(68*z+17*y)+.12*np.sin(42*x)
            col[:,:3]=rgb("73b6a8")+(rgb("e2ebc4")-rgb("73b6a8"))*light[:,None]
    for j in [0,5,11,18]:
        m.filament([(*p,.002) for p in cross[j]],"c8eacc","lens",6)
blade((0,.284,.052),(0,.437,-.034),(0,.620,-.082),.097,(0,.16,-1),0)
for s,side in [(-1,"L"),(1,"R")]:
    m.group="Body"
    blade((s*.020,.528,-.026),(s*.074,.420,.017),(s*.040,.307,.117),.050,(s,.26,0),2)
    m.joint("Flipper"+side,(s*.048,.481,.037))
    sail((s*.049,.482,.026),(s*.232,.594,.214),(s*.169,.397,.154),(s*.310,.516,.188))
    sail((s*.057,.427,.051),(s*.202,.446,.174),(s*.116,.315,.119),(s*.223,.347,.140))
    m.joint("Leg"+side+"0",(s*.055,.405,-.022))
    blade((s*.052,.417,-.020),(s*.141,.351,-.111),(s*.166,.288,-.138),.057,(s,.15,-.49),4)
    blade((s*.135,.341,-.116),(s*.189,.218,-.156),(s*.235,.096,-.216),.046,(s,.04,-.62),5)
    m.joint("Leg"+side+"1",(s*.042,.367,.051))
    blade((s*.040,.377,.052),(s*.110,.293,.106),(s*.119,.219,.174),.040,(s,.32,.19),6)
    blade((s*.106,.295,.113),(s*.148,.183,.182),(s*.184,.068,.255),.033,(s,.37,.31),9)
m.joint("Head",(0,.567,-.086))
m.hull([(0,.577,.046,.028,.040),(0,.598,-.028,.111,.080),
        (0,.591,-.166,.106,.069),(0,.556,-.269,.035,.028),(0,.549,-.302,.003,.003)],
       "385f66",finish="alloy")
for s in [-1,1]:
    blade((s*.015,.631,-.179),(s*.066,.725,-.037),(s*.094,.762,.086),.057,(s*.54,.82,-.28),7)
    blade((s*.061,.565,-.226),(s*.125,.633,-.051),(s*.151,.670,.109),.034,(s,.25,-.14),5)
    for j in range(3):
        x=s*(.108-.015*j); y=.604-.009*j; z=-.118-.043*j
        m.oval((x,y,z),(.013,.018-j*.002,.021-j*.004),"cbe9a1","signal",16)
blade((0,.570,-.282),(0,.640,-.161),(0,.651,-.044),.034,(0,.9,-.43),3)
m.bake("raystalk")
