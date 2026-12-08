"""Milljaw's grinding pincers, low belt of hooked legs, and domed mineral carapace."""
import math
import numpy as np
from sculpt import Model, rgb
from woodland_shapes import oval, eyes, finish
from veined_scutes import scute

m=Model()
gold,umber,basalt="c9985e","493f40","555164"
oval(m,(0,.284,.040),(.265,.167,.307),umber)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.157,.062,.245]):
        m.joint("Leg"+side+str(j),(s*.194,.249,z))
        reach=[.343,.370,.321][j]; dz=(j-1)*.101
        path=[(s*.180,.255,z,.064,.070),(s*.254,.278,z+dz*.27,.077,.073),
              (s*(reach-.028),.206,z+dz*.65,.068,.067),(s*reach,.143,z+dz,.042,.045)]
        m.sweep(path,basalt,sides=11,finish="alloy",bands=["564b53","786f7b","b78c5e"])
        scute(m,(s*.247,.292,z+dz*.18),(s*(reach+.026),.156,z+dz-.012),
              .061,(s*.72,.50,-.46),"585368","9090a0",gold,depth=.24,arch=.32,seed=j)
        m.sweep([(s*reach,.156,z+dz,.044,.048),(s*(reach+.018),.106,z+dz-.012,.045,.055),
                 (s*(reach+.009),.054,z+dz-.045,.033,.038),(s*(reach-.015),.012,z+dz-.070,.003,.004)],
                "867783",sides=10,finish="alloy",bands=["695f69","a48267","806352"])
m.group="Body"


def shell(theta,angle,lift=0):
    return np.array([(.298+lift)*math.sin(theta)*math.cos(angle),
                     .292+(.264+lift)*math.sin(theta)*math.sin(angle),
                     .058+(.366+lift)*math.cos(theta)])


# Front collar and back shield meet in a recessed elbow seam. Thin gold fissures
# cross broad weathered slabs, following the curvature down to the outer lip.
for s in [-1,1]:
    for region in [0,1]:
        rings=[]
        for f in np.linspace(.004,.997,34):
            ring=[]
            for a in np.linspace(.006,math.pi*.498,27):
                seam=1.56+.19*math.sin(2*a-.32)
                t=(.13+(seam-.13)*f if region==0 else seam+.025+(math.pi-.17-seam-.025)*f)
                aa=math.pi-a if s<0 else a
                ring.append(shell(t,aa))
            closed=ring+[p-np.array([s*.008,.014,0]) for p in reversed(ring)]
            # With theta increasing aft-to-front and angle from lip to spine.
            rings.append(closed[::-1] if s>0 else closed)
        pieces=m.parts["Body"]["alloy"]; offset=len(pieces)
        m.loft(rings,basalt,finish="alloy")
        for p,n,c,_,_ in pieces[offset:]:
            x,y,z=p.T
            grain=np.sin(x*39+np.sin(y*32))*np.cos(z*37-x*14)+.38*np.sin(z*72+y*49)
            t=np.clip(.43+grain*.24+np.sin(y*21+z*13+x*16)*.19+.14*np.abs(n[:,1]),0,1)
            c[:,:3]=rgb("484653")+(rgb("a3a0aa")-rgb("484653"))*t[:,None]
    # Bright pyrite flecks fracture along the seam and pick up light as the beetle turns.
    for j in range(14):
        t=.38+(j*.427)%2.19
        a=.23+(j*.291)%1.21
        if s<0:
            a=math.pi-a
        p=shell(t,a,.006)
        q=shell(t+.060+.018*(j%3),a+s*.026,.007)
        scute(m,p,q,.008+j%3*.002,(s*math.cos(.6),.9,.2),
              "927457","cda56c","d1aa77",seed=j)
    for ta,aa,tb,ab in [(.17,1.55,2.96,1.55),(.35,.12,1.53,.42),(.64,.23,.92,.80),
                         (1.70,.30,2.78,1.12),(2.18,.69,2.43,.20),(.68,1.54,1.11,.90)]:
        path=[]
        for f in np.linspace(.002,.998,28):
            angle=aa+(ab-aa)*f+.027*math.sin(17*f)*math.sin(math.pi*f)
            if s<0: angle=math.pi-angle
            r=.002+.004*math.sin(math.pi*f)**.5
            path.append((*shell(ta+(tb-ta)*f,angle,.004),r,r))
        m.sweep(path,gold,finish="alloy",sides=7)
m.joint("Head",(0,.291,-.207))
m.sweep([(0,.291,-.206,.177,.104),(0,.286,-.289,.166,.104),
         (0,.271,-.352,.116,.081),(0,.246,-.384,.072,.050)],"514853",sides=22)
scute(m,(0,.434,-.164),(0,.280,-.385),.083,(0,1,-.28),
      "595367","ad9da2",gold,depth=.39,seed=2)
for s,side in [(-1,"L"),(1,"R")]:
    m.group="Head"
    scute(m,(s*.046,.379,-.223),(s*.113,.331,-.371),.080,
          (s*.38,.73,-.66),"5b5668","a0a1b3",gold,depth=.28,seed=2)
    oval(m,(s*.114,.298,-.323),(.066,.048,.047),"a37f59","alloy")
    scute(m,(s*.131,.342,-.288),(s*.156,.308,-.343),.028,
          (s*.76,.49,-.42),"645565","b0a295",gold,seed=3)
    eyes(m,(s*.133,.302,-.353),(s*.68,.12,-.73),.047,.038,"30c4e4",sclera="977857")
    m.joint("Claw"+side,(s*.086,.218,-.306))
    m.sweep([(s*.074,.224,-.294,.046,.048),(s*.113,.205,-.347,.056,.063),
             (s*.143,.163,-.402,.046,.051),(s*.131,.122,-.443,.033,.034),
             (s*.099,.103,-.473,.019,.022),(s*.063,.103,-.484,.003,.004)],
            "ab805e",finish="alloy",sides=12,bands=["564955","836453","d09b61","b18455","715849"])
    for k in range(3):
        x=s*(.119-.007*k);y=.174-.018*k;z=-.390-.019*k
        m.sweep([(x,y,z,.020,.019),(x-s*.029,y-.004,z-.009,.013,.012),
                 (x-s*.037,y-.008,z-.014,.002,.003)],"dfb777",sides=8)
finish(m,"milljaw",{"ClawL":"Head","ClawR":"Head"})
