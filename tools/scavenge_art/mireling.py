"""Mireling's leaf pinnae, folded frog legs, toe pads and acid-green camouflage."""
import math
import numpy as np

from sculpt import Model, rgb
from sunbelly import ellipsoid, eye, finish_model


def leaf(m, side):
    # A midrib carries a cupped rhomboid blade; the rim is sawtoothed near its tip.
    root = np.array((side*.180,.544,-.043))
    axis = np.array((side*.219,.316,.101))
    width = np.array((side*.095,-.071,.017))
    def point(t,w):
        shape=math.sin(math.pi*t)**.92*(1+.10*math.sin(9*math.pi*t))
        bow=-.046*math.sin(math.pi*t)*(1-w*w)
        return root+axis*t+width*w*shape+np.array((0,0,bow))
    rings=[]
    for t in np.linspace(.003,.999,33):
        ring=[]
        for a in np.linspace(0,math.tau,24,endpoint=False):
            u=math.cos(a)
            p=point(t,u)
            p[2]+=.015*math.sin(a)*math.sin(math.pi*t)**.65
            ring.append(p)
        rings.append(ring if side<0 else ring[::-1])
    m.loft(rings,"88aa2a")
    def top(t,w,extra):
        p=point(t,w)
        p[2]-=.015*math.sqrt(max(0,1-w*w))*math.sin(math.pi*t)**.65+extra
        return p
    stem=[]
    for t in np.linspace(.015,.97,15):
        r=.0085*(1-t)+.001
        stem.append((*top(t,0,.001),r,r))
    m.sweep(stem,"c1cc43",sides=10)
    for i in range(5):
        t=.15+i*.125
        for s in [-1,1]:
            m.sweep([(*top(t+.12*f,s*.93*f,.002),.0038*(1-f)+.0008,.0025)
                     for f in np.linspace(0,1,7)],"bed248",sides=8)


def build():
    m=Model()
    moss="719932"
    ellipsoid(m,(0,.281,.064),(.272,.215,.295),moss,detail=40)
    ellipsoid(m,(0,.244,-.049),(.235,.189,.243),"d9cf64",detail=32)
    # Two pale dorsolateral folds frame the olive saddle.
    for side in [-1,1]:
        ridge=[]
        for t in np.linspace(0,1,15):
            z=-.11+.42*t; x=side*.13*math.sin(.75+t*2)
            y=.281+.215*math.sqrt(max(.01,1-(x/.272)**2-((z-.064)/.295)**2))
            r=.002+.010*math.sin(math.pi*t)
            ridge.append((x,y,z,r,r*.75))
        m.sweep(ridge,"a6bb3c",sides=12)
        for j in range(8):
            z=-.036+j*.04; x=side*(.055+.025*math.sin(j*9))
            y=.281+.215*math.sqrt(max(0,1-(x/.272)**2-((z-.064)/.295)**2))
            ellipsoid(m,(x,y,z),(.012,.005,.018),"627f30",detail=10)
        for rear in [1,0]:
            x=side*(.2 if rear else .142); z=.166 if rear else -.165
            m.joint("Leg%s%d"%("L" if side<0 else "R",rear),(x,.239,z))
            if rear:
                # Thigh folds toward the cheek; shin runs back against the rump.
                ellipsoid(m,(side*.244,.184,.156),(.138,.139,.169),"779738",detail=28)
                m.sweep([(side*.282,.155,.086,.069,.061),(side*.326,.143,.163,.069,.056),
                         (side*.347,.121,.252,.054,.044),(side*.334,.088,.296,.037,.032),
                         (side*.307,.064,.226,.030,.028),(side*.324,.053,.137,.035,.024)],"91a83f",sides=20)
                px=.341;pz=.12
            else:
                m.sweep([(x,.259,z,.058,.057),(side*.206,.169,z+.017,.066,.060),
                         (side*.204,.120,z-.009,.050,.048),(side*.163,.074,z-.068,.033,.035),
                         (side*.168,.045,z-.105,.032,.025)],"b0b846",sides=20)
                px=.175;pz=-.266
            for finger in range(3):
                spread=finger-1
                toe=np.array((side*(px+.054*spread),.030,pz-.069+abs(spread)*.019))
                wrist=np.array((side*px,.052,pz))
                m.sweep([(*wrist,.020,.015),(*((wrist+toe)/2),.014,.013),(*toe,.010,.009)],"aebe48",sides=12)
                ellipsoid(m,toe,(.022,.013,.023),"c0ce54",detail=16)
        m.group="Body"

    m.joint("Head",(0,.394,-.100))
    ellipsoid(m,(0,.446,-.162),(.274,.141,.202),"88ac3c",detail=40)
    ellipsoid(m,(0,.403,-.191),(.255,.103,.194),"d5d067",detail=34)
    for s in [-1,1]:
        ellipsoid(m,(s*.151,.503,-.170),(.104,.136,.117),"85a535",detail=28)
        eye(m,(s*.158,.528,-.259),(s*.21,.07,-1),.084,.092,"d6c341","91a93a")
        leaf(m,s)
        ellipsoid(m,(s*.070,.458,-.355),(.011,.007,.008),"536c30",detail=12)
    mouth=[]
    for x in np.linspace(-.222,.222,27):
        y=.408+.028*(abs(x)/.222)**1.8
        z=-.191-.194*math.sqrt(max(.01,1-(x/.255)**2-((y-.403)/.103)**2))
        r=.002+.004*math.sin(math.pi*(x+.222)/.444)
        mouth.append((x,y,z-.002,r,r))
    m.sweep(mouth,"65712c",sides=12)
    finish_model(m,"mireling")


if __name__=="__main__":
    build()
