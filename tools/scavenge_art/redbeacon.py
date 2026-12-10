"""Redbeacon, a low-slung opal cub with a steep split brow and a fan of cheek blades."""
import math
import numpy as np
from terrestrial_studio import Studio, blend
from porcelain import MaskSurface
from opal import lamella, mask_plate
from sculpt import rgb
from woodland_shapes import paw, finish

m=Studio()
def hide(p,n):
    x,y,z=p.T
    light=.43+.24*np.sin(27*z+21*y+4*np.sin(8*x))+.20*n[:,1]
    return blend(rgb("754677"),rgb("c997bc"),light)

m.form([(-.206,.272,.093,.087),(-.120,.291,.185,.157),(.035,.303,.219,.180),
        (.194,.285,.217,.157),(.299,.259,.173,.136),(.368,.245,.061,.055)],"976c9f",paint=hide)
for side,sign in [("L",-1),("R",1)]:
    for j,z in enumerate([-.137,.187]):
        x=sign*(.133+.026*j)
        m.joint("Leg"+side+str(j),(x,.239,z))
        m.stroke([(x,.267,z,.076,.070),(x+sign*.018,.171,z+.018,.065,.066),
                  (x+sign*.024,.088,z-.023,.047,.048)],"a177a7")
        paw(m,x+sign*.024,.047,z-.042,.062,.067,"b083b2","dfb9cb")
    m.group="Body"
    for row,a in enumerate([1.29,.84,.36]):
        for j in reversed(range(5)):
            z=-.139+.093*j
            rad=1-.11*abs(j-1.8)
            x=.209*math.sin(a)*rad;y=.296+.179*math.cos(a)*rad
            lamella(m,(sign*x,y,z),(sign*(x+.063),y+.042-.100*(row==0)-.078*(j>=3),z+.174),
                    .095-.007*abs(j-1), (sign*math.sin(a),math.cos(a),.03),row+2*j,rise=.37)

m.joint("Head",(0,.306,-.152))
sections=[(-.439,.282,.026,.022),(-.413,.286,.073,.045),(-.367,.312,.113,.065),
          (-.294,.350,.171,.108),(-.211,.367,.190,.134),(-.139,.362,.148,.115),(-.096,.345,.068,.066)]
m.form(sections,"b881ba",paint=hide)
face=MaskSurface(sections)
for s in [-1,1]:
    mask_plate(m,face,s,(-.409,-.164),(.22,.48),.30,.044,("a27fb8","cda9d5","e4b690"))
    mask_plate(m,face,s,(-.365,-.157),(1.07,.90),.20,.027,("c291c2","b7b5df","cf9f89"))
    mask_plate(m,face,s,(-.360,-.153),(1.83,1.59),.20,.023,("ad78ac","c9a4cc","d8b693"))
    m.eye((s*.135,.354,-.309),(s*.72,.18,-.68),.060,.044,"dc56bb","61375d")
    for j in range(3):
        z=-.335+j*.031
        base=face.point(s,z,.57+j*.21,.014)
        tip=base+np.array((s*(.041+.020*j),.124-j*.026,.107+.030*j))
        lamella(m,base,tip,.060,(s*.56,.74,-.36),j+.3,rise=.46)
    # A row of narrower, back-swept cheek plates frames the jaw from either side.
    for j in range(3):
        base=face.point(s,-.278+j*.038,1.48+.15*j,.006)
        lamella(m,base,base+[s*.050,.022-j*.014,.123],.043,(s,.14,-.1),3+j)
    face.ridge(m,s,[(-.413,1.89,.004,.003),(-.379,1.93,.004,.004),
                    (-.350,1.90,.005,.002)],"70445e")
    face.ridge(m,s,[(-.427,.83,.004,.002),(-.420,.88,.008,.007),(-.412,.92,.005,.003)],"493347")
lamella(m,(0,.376,-.323),(0,.582,-.134),.079,(0,.81,-.58),5,rise=.43)
# Pull the body down into its crouch without sinking the paws into the floor.
for joint,surfaces in m.parts.items():
    pivot=m.joints[joint].copy()
    shift=min(.068,max(0,pivot[1])*.40)
    for batches in surfaces.values():
        for points,normals,_,_,_ in batches:
            y=points[:,1]+pivot[1]
            points[:,1]+=shift-np.clip(y*.40,0,.068)
            normals[(y>0)&(y<.17),1]/=.60
            normals[:]/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-10)
    m.joints[joint][1]-=shift
finish(m,"redbeacon")
