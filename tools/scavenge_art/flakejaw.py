"""Flakejaw, a low, amber-edged pill beetle with overlapping steel flake armor."""
import numpy as np
from sculpt import TAU, unit
from field_forms import FieldSculpt
from field_finish import save_field_sculpt
from woodland_shapes import eyes

m=FieldSculpt()
center=np.array([0,.305,.043]); radii=np.array([.293,.236,.374])
m.oval(center,radii,"777787",sides=30)


def shield(base,tip,n,width,colors):
    p,q=np.array(base),np.array(tip); axis=unit(q-p)
    normal=unit(n-axis*np.dot(n,axis)); u=unit(np.cross(normal,axis))
    def vertex(t,w,h):
        return p+(q-p)*t+u*width*w+normal*h
    shape=[(.01,0),(.18,.71),(.43,1),(.64,.93),(.86,.54),(1,.08),(.95,-.32),(.59,-.99),(.29,-.81)]
    rings=[[vertex(.48+(t-.48)*a,w*a,h) for t,w in shape[::-1]]
           for a,h in [(.78,-.021),(1,.001),(.96,.008),(.83,.016)]]
    m.loft(rings,"af8c66",finish="alloy",bands=["584952","a5794c","eac189"])
    rim=rings[-1]; peak=vertex(.44,-.12,.052)
    for i in range(len(rim)):
        m.surface([rim[i],rim[(i+1)%len(rim)],peak],[(0,1,2)],colors[i%len(colors)],"alloy",True)


blue=["969ab2","899fc0","8aaec9","659bc3","7a839c","a3adc1","b5b1c0","7e819d","8792ab"]
steel=["8f8290","898995","9ba0b1","727e96","707788","978f9a","a9a3b1","6f6d81","798698"]


def shell(theta,phi):
    return center+radii*np.array([np.cos(theta)*np.cos(phi),np.sin(theta),np.cos(theta)*np.sin(phi)])


# Shingled, pointed plates wrap the domed shell in receding ranks.
for row,(a,count) in enumerate([(.24,12),(.65,10),(.98,8),(1.34,5)]):
    for j in range(count):
        lon=(j+.5*(row%2))*TAU/count
        base=shell(a,lon)
        end=shell(a-.56,lon+.19*np.sign(np.cos(lon)))+[0,0,.077]
        normal=unit((base-center)/radii**2)
        shield(base-normal*.012,end+normal*.018,normal,.099 if row<2 else .082,
               blue if row>1 and j%3 else steel)

for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.151,.066,.228]):
        base=(s*.202,.264,z)
        m.joint(f"Leg{side}{j}",base)
        toe=(s*(.345+.023*(j==1)),.022,z+.015*(j-1))
        hock=(s*.317,.137,z+.025)
        m.sweep([(*base,.061,.063),(s*.254,.218,z,.069,.057),(*hock,.042,.042),
                 (s*.349,.084,toe[2],.032,.036),(*toe,.005,.006)],"726671",sides=16)
        shield((s*.244,.221,z),(s*.339,.105,z+.031),(s*.8,.2,-.4),.054,steel)
        shield((s*.314,.129,z+.015),toe,(s*.8,0,-.45),.035,blue if j==1 else steel)

m.joint("Head",(0,.307,-.196))
m.sweep([(0,.245,-.464,.020,.019),(0,.275,-.420,.107,.075),(0,.304,-.357,.171,.115),
         (0,.309,-.274,.211,.152),(0,.302,-.205,.181,.132),(0,.31,-.152,.118,.087)],
        "776571",sides=30)
# A bent ridge follows the head dome and projects down over the snout.
m.hull([(0,.449,-.220,.086,.024),(0,.444,-.258,.095,.031),
        (0,.416,-.313,.078,.034),(0,.377,-.361,.070,.030),
        (0,.327,-.411,.048,.029),(0,.273,-.456,.018,.015),
        (0,.253,-.461,.002,.003)],"a0a5bd",finish="alloy",
       bands=["baa68b","9aacc5","718eac","9ba2b1","dbb88e","ac8d6d"])
for s in [-1,1]:
    p=np.array([s*.134,.317,-.373]); n=unit((s*.57,.11,-.82))
    eyes(m,p,n,.066,.059,"26c5e9",pupil="075b99",sclera="6f503f",slit=.83)
    shield((s*.067,.445,-.281),(s*.192,.348,-.371),(s*.5,.63,-.60),.065,steel)
    # Two separate crescent mandibles hang below the armored snout.
    m.joint("Mandible"+("L" if s<0 else "R"),(s*.144,.264,-.307))
    m.sweep([(s*.144,.269,-.302,.061,.060),(s*.179,.247,-.337,.067,.067),
             (s*.206,.212,-.378,.057,.057),(s*.210,.162,-.410,.037,.042),
             (s*.196,.125,-.430,.019,.023),(s*.175,.110,-.444,.003,.003)],
            "867887",finish="alloy",sides=12,bands=["8e7d88","b5987c","928d9e","807f8d","cab49b"])
    m.group="Head"
save_field_sculpt(m,"flakejaw",joint_parents={"MandibleL":"Head","MandibleR":"Head"})
