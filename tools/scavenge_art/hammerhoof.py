"""Hammerhoof's blunt kitten muzzle, burnished crown, turquoise flanks and ferruled paws."""
import math
import numpy as np
from sculpt import rgb
from faceted_scutes import PlateStudio, muzzle_paint
from woodland_shapes import oval, finish

m=PlateStudio()
bronze=("894e47","c58b68","eac69d","d99451")
flint=("795a70","a4858d","b7bbca","dfa567")
cream=("937c78","c8ae98","eed4ae","d4b099")


def coat(p,n):
    x,y,z=p.T
    value=np.clip(.46+.18*n[:,1]+.11*np.cos(x*48-z*54)+.13*np.sin(y*23+x*29),0,1)
    col=rgb("a96651")+(rgb("dfa079")-rgb("a96651"))*value[:,None]
    # The two turquoise arcs run across the curved haunches, narrowing below.
    for k in [0,1]:
        d=z-(.133+.100*k+.097*np.sin(y*9+.56*k))
        band=np.exp(-(d/.020)**2)*np.clip((abs(x)-.072)*12,0,1)*np.clip((y-.174)*8,0,1)
        col+=(rgb("54c5c6")-col)*band[:,None]
    return col


m.form([(-.238,.323,.106,.110),(-.14,.341,.171,.151),(.023,.335,.164,.129),
        (.151,.315,.190,.166),(.278,.280,.171,.141),(.356,.271,.082,.074)],
       "b67865",paint=coat,divisions=42,sides=48)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.143,.195]):
        x=s*(.119+.017*j)
        m.joint("Leg"+side+str(j),(x,.283,z))
        m.stroke([(x,.316,z,.082,.102),(x+s*.025,.234,z-.019*j,.084,.089),
                  (x+s*.033,.151,z+.029*j,.061,.072),(x+s*.038,.096,z-.026,.058,.057)],
                 "b47a65",sides=21)
        if j:
            # Full rounded haunch with blue mineral banding visible behind the crown.
            def haunch(local,n):
                px,py,pz=local.T
                mottled=.49+.17*np.sin(py*11+pz*9)*np.cos(px*17)+.14*n[:,1]
                col=rgb("aa6751")+(rgb("e0a07c")-rgb("aa6751"))*mottled[:,None]
                band=np.exp(-((pz-.31-.37*np.sin(2.6*py))/.17)**2)
                band+=.85*np.exp(-((pz+.43-.27*np.sin(2.1*py+.45))/.14)**2)
                return col+(rgb("45c8c7")-col)*np.clip(band,0,1)[:,None]
            oval(m,(x+s*.022,.227,z+.008),(.101,.131,.122),"c48467",detail=38,paint=haunch)
        # Two metal bandings turn over the walking joint above each foot.
        for h,w in [(.143,.068),(.106,.067)]:
            at=x+s*.035
            m.stroke([(at,h+.010,z-.008,w*.96,.070),(at,h+.003,z-.008,w+.003,.073),
                      (at,h-.007,z-.008,w,.072),(at,h-.012,z-.008,w*.98,.069)],
                     "917b7f",bands=["c4a88f","756a7a","a99290"],finish="alloy")
        at=x+s*.033
        m.oval((at,.057,z-.047),(.076,.053,.083),"b68d78")
        for toe in [-1,0,1]:
            tx=at+toe*.041
            m.stroke([(tx,.043,z-.098+.013*abs(toe),.027,.026),
                      (tx,.035,z-.134+.015*abs(toe),.024,.021),
                      (tx,.021,z-.149+.017*abs(toe),.013,.012),
                      (tx,.013,z-.151+.017*abs(toe),.004,.004)],"d1b59b",sides=14)
    m.group="Body"
    for j in range(4):
        z=-.142+j*.095
        m.scute((s*.069,.470-.010*j,z),(s*.131,.447-.013*j,z+.116),.063,.027,
                (s*.51,.81,.18),flint if j%2==0 else bronze)
    for j in range(3):
        z=.105+j*.047
        m.scute((s*.132,.390-.008*j,z),(s*.175,.332-.012*j,z+.077),.043,.019,
                (s*.83,.36,.36),bronze)
    for j in range(3):
        m.scute((s*.134,.407-.014*j,-.177+.035*j),(s*.180,.308-.018*j,-.138+.043*j),
                .045,.018,(s*.88,.17,-.4),cream,finish="matte")
    for row in range(2):
        for j in range(3):
            x=s*(.020+j*.044)
            m.scute((x,.396+.047*row,-.203+.016*j),(x+s*.018,.257+.066*row+.014*j,-.214+.020*j),
                    .047,.022,(s*.18*j,.16,-1),cream,finish="matte")
m.joint("Tail",(0,.304,.298))
m.stroke([(0,.300,.278,.058,.064),(.030,.299,.357,.070,.068),
          (.079,.305,.409,.056,.052),(.123,.334,.430,.037,.031),
          (.153,.373,.419,.003,.004)],"b27b69",bands=["ac7260","b9816e","906970","d2a486"])
m.joint("Head",(0,.406,-.185))
m.form([(-.458,.386,.025,.023),(-.425,.388,.078,.048),(-.372,.414,.123,.075),
        (-.295,.458,.163,.129),(-.218,.463,.164,.136),(-.157,.441,.115,.098)],
       "c68a70",paint=muzzle_paint("a45d50","d99670","eed0ac",-.30,.403))
for s in [-1,1]:
    m.iris((s*.119,.463,-.342),(s*.69,.16,-.70),.057,.041)
    m.oval((s*.031,.395,-.449),(.013,.008,.009),"6d5049",detail=12)
    m.ink([(s*.012,.371,-.444,.003),(s*.074,.369,-.410,.005),(s*.120,.392,-.366,.003)],
          (s*.47,-.16,-.86),"664a4c")
    for j in range(3):
        m.scute((s*(.025+.036*j),.508-.007*j,-.338+.018*j),
                (s*(.087+.043*j),.644-.032*j,-.201+.054*j),.054,.034,
                (s*.44,.76,-.48),bronze if j!=1 else flint)
    m.scute((s*.039,.504,-.376),(s*.152,.517,-.290),.037,.025,(s*.5,.61,-.6),bronze)
    for j in range(2):
        m.scute((s*.132,.442-.020*j,-.297),(s*.202,.445-.042*j,-.182),
                .045,.019,(s,.14,-.3),bronze)
m.scute((0,.540,-.252),(0,.422,-.429),.065,.031,(0,.72,-.68),bronze)
finish(m,"hammerhoof")
