"""Endcap's basalt dome splits along molten gold seams above six jointed feet and two sickle jaws."""
import math
import numpy as np
from field_forms import FieldSculpt
from woodland_shapes import eyes
from sculpt import TAU,rgb

m=FieldSculpt()
def shell(phi,a,lift=0):
    return np.array([(.264+lift)*math.sin(phi)*math.sin(a),
                     .207+(.226+lift)*math.cos(phi),
                     .052+(.331+lift)*math.sin(phi)*math.cos(a)])
m.oval((0,.224,.052),(.252,.188,.315),"58414f",sides=36)
for row,(lo,hi,num) in enumerate([(.013,.72,4),(.68,1.21,6),(1.17,1.65,7)]):
    for j in range(num):
        a0=(j+.39*row)*TAU/num
        rings=[]
        for u in np.linspace(.007,.993,13):
            outer=[]
            for v in np.linspace(-1,1,19):
                a=a0+v*(math.pi/num*.978)+.21*math.sin(math.pi*u)
                phi=lo+(hi-lo)*u+.041*math.cos(v*math.pi)*u
                outer.append(shell(phi,a,.012+.024*math.sin(math.pi*u)*(1-v*v)))
            rings.append(outer+[p+(np.array([0,.207,.052])-p)*.078 for p in reversed(outer)])
        first=len(m.parts["Body"]["alloy"])
        m.loft([ring[::-1] for ring in rings],"654153",finish="alloy")
        for p,n,col,_,_ in m.parts["Body"]["alloy"][first:]:
            x,y,z=p.T
            flow=np.sin(30*x-z*19+1.9*np.cos(y*31))+np.cos(47*y+z*27)*.53
            vein=.76*np.exp(-(flow/.22)**2)
            stone=rgb("3e2b41")+(rgb("875949")-rgb("3e2b41"))*(.44+.22*np.sin(x*31-y*24)+.18*n[:,1])[:,None]
            col[:,:3]=stone+(rgb("efaa40")-stone)*vein[:,None]
        line=[]
        for u in np.linspace(0,1,16):
            a=a0+(math.pi/num*.978)+.21*math.sin(math.pi*u)
            phi=lo+(hi-lo)*u-.041*u
            line.append((*shell(phi,a,.013),.004))
        m.filament(line,"ecac44","signal",7)
for s,side in [(-1,"L"),(1,"R")]:
    for k,z in enumerate([-.145,.026,.203]):
        x=s*.165;dz=(k-1)*.071
        m.joint("Leg"+side+str(k),(x,.215,z))
        m.sweep([(x,.224,z,.040,.045),(s*.238,.229,z+dz*.33,.050,.047),
                 (s*.283,.174,z+dz*.6,.039,.041),(s*.293,.141,z+dz,.025,.027)],
                "79554f",finish="alloy",bands=["63505b","946951","d1a364"])
        m.sweep([(s*.293,.152,z+dz,.028,.030),(s*.316,.102,z+dz-.014,.034,.034),
                 (s*.324,.057,z+dz-.040,.021,.023),(s*.311,.017,z+dz-.063,.002,.003)],
                "9f754c",sides=12,bands=["593f46","a8784e","d09c5c"])
m.joint("Head",(0,.219,-.184))
m.oval((0,.223,-.220),(.166,.094,.126),"76564f",sides=28)
for s,side in [(-1,"L"),(1,"R")]:
    m.group="Head"
    eyes(m,(s*.119,.242,-.288),(s*.68,.2,-.71),.036,.030,"f0a034",sclera="785741")
    m.joint("Mandible"+side,(s*.083,.202,-.271))
    m.sweep([(s*.077,.205,-.270,.045,.041),(s*.124,.175,-.326,.050,.043),
             (s*.137,.143,-.379,.033,.032),(s*.112,.123,-.421,.023,.020),
             (s*.063,.132,-.447,.013,.011),(s*.026,.153,-.443,.002,.002)],
            "c18b48",finish="alloy",sides=14,bands=["5e4752","966a49","d99d51","eeb757","b48248"])
    for k in range(3):
        x=s*(.113-.007*k);z=-.364-k*.021
        m.sweep([(x,.153-k*.007,z,.014,.015),(x-s*.030,.154-k*.007,z-.012,.003,.004)],"d9a35d")
from field_finish import save_field_sculpt
save_field_sculpt(m,"endcap",joint_parents={"MandibleL":"Head","MandibleR":"Head"})
