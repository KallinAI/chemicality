"""Scanwing is a violet perching hawk with tucked opal flight feathers and hooked brass talons."""
import math
import numpy as np
from opal import lamella, mask_plate
from porcelain import MaskSurface
from veined_scutes import scute
from sculpt import rgb
from terrestrial_studio import Studio, blend
from woodland_shapes import finish

m=Studio()
def down(p,n):
    x,y,z=p.T
    return blend(rgb("734e85"),rgb("c694c1"),.46+.26*np.cos(38*y-16*abs(x))+.15*n[:,1])


def feather(a,b,w,n,seed,bright=False):
    if bright:
        lamella(m,a,b,w,n,seed,rise=.22)
    else:
        # Purple contour feathers form a padded breast underneath the hard flight vanes.
        scute(m,a,b,w,n,"71497e",["ba8bbd","ca9ac6","b787b8"][seed%3],
              "bd89b2",depth=.22,arch=.21,seed=seed,finish="matte")

m.form([(-.165,.333,.066,.081),(-.108,.344,.139,.159),(.008,.350,.180,.184),
        (.137,.336,.153,.146),(.226,.316,.072,.076)],"98669c",paint=down)
for row in range(2):
    for j in range(13):
        a=(j+row*.5)*math.tau/13;dx,dz=math.sin(a),math.cos(a)
        y=.402+row*.061
        feather((dx*(.169+.005*row),y,.015+dz*.176),(dx*(.179+.014*row),y-.154,
                .008+dz*(.178+.009*row)),.054,(dx,.15,dz),row+j)
m.joint("Tail",(0,.288,.166))
for j in [-2,-1,0,1,2]:
    feather((j*.026,.291,.138),(j*.061,.212+.009*abs(j),.441-.032*abs(j)),.048,(0,1,.12),j,True)
for s,side in [(-1,"L"),(1,"R")]:
    m.joint("Leg"+side+"0",(s*.089,.187,.038))
    x=s*.089
    m.stroke([(x,.200,.043,.045,.042),(x,.127,.037,.035,.030),(x,.078,-.006,.037,.041)],"ae7948")
    for k in [-1,0,1,2]:
        dx=k*.044 if k!=2 else 0;z=-.111+.010*abs(k) if k!=2 else .083
        m.stroke([(x,.068,.004,.025,.023),(x+dx*.48,.050,z*.46,.022,.023),
                  (x+dx,.049,z*.88,.019,.017),(x+dx*1.12,.031,z*1.10,.014,.014),
                  (x+dx*1.15,.011,z*1.14,.003,.003)],"be8e52",sides=14,
                 bands=["b47c42","d7a257","c08b4f","6d4a3e"])
    m.joint("Wing"+side,(s*.129,.445,.039))
    for row,(count,length) in enumerate([(6,.34),(5,.25),(4,.16)]):
        for j in range(count):
            t=j/(count-1)
            root=(s*(.157+.022*row+.019*math.sin(math.pi*t)),.417+.031*row-.02*t,-.027+.176*t)
            tip=(s*(.222+.025*row+.051*t),root[1]-length*(.75-.20*t),root[2]+length*(.62+.39*t))
            feather(root,tip,.053+.005*row,(s,.25,.1),j*2+row,True)
m.joint("Head",(0,.453,-.071))
face=[(-.296,.520,.051,.043),(-.246,.545,.115,.091),(-.169,.556,.145,.127),
      (-.076,.554,.169,.140),(-.004,.540,.130,.110),(.064,.522,.054,.067)]
m.form(face,"b68eb6",paint=down)
mask=MaskSurface(face)
for row in range(2):
    for j in range(8):
        a=(j-3.5+row*.27)*.34
        dx,dz=math.sin(a),math.cos(a)
        feather((dx*.133,.619-.046*row,-.082+dz*.139),
                (dx*.153,.547-.044*row,-.052+dz*.168),.042,
                (dx,.24,dz),j+row)
for s in [-1,1]:
    mask_plate(m,mask,s,(-.269,-.027),(.48,.63),.37,.029,("a674b6","ce99c3","d9b09c"))
    mask_plate(m,mask,s,(-.249,.012),(.98,1.12),.17,.017,("9c70ac","a18cc6","b68fb3"))
    for j in range(5):
        a=.63+j*.28
        base=mask.point(s,-.116,a,.010)
        feather(base,base+[s*.037,-.039+.010*j,.139],.043,(s*.76,.39,-.15),j)
    m.eye((s*.107,.566,-.221),(s*.72,.16,-.68),.049,.042,"e846a9","60345a")
    for k in range(3):
        feather((s*(.037+k*.040),.631-k*.013,-.193),(s*(.072+.045*k),.737-k*.036,.035+.048*k),
                .052,(s*.32,.80,-.42),1+k,True)
    for k in range(3):
        feather((s*.112,.566-.030*k,-.174),(s*(.170+.009*k),.578-.041*k,-.040+.015*k),
                .042,(s,.22,-.36),k,True)
    feather((s*.032,.610,-.250),(s*.138,.612,-.194),.025,(s*.34,.70,-.64),5,True)
# Separate the dark lower bill from the softly curved keratin hook.
m.stroke([(0,.514,-.253,.047,.022),(0,.513,-.316,.041,.018),(0,.514,-.354,.008,.007)],"755444")
m.stroke([(0,.542,-.253,.064,.038),(0,.547,-.281,.063,.038),(0,.545,-.310,.055,.033),
          (0,.538,-.335,.043,.031),(0,.526,-.356,.030,.024),(0,.511,-.367,.019,.017),
          (0,.491,-.368,.004,.005)],"d6a259",sides=22)
for s in [-1,1]:
    m.oval((s*.044,.568,-.300),(.009,.005,.009),"80532d","matte",12)
finish(m,"scanwing")
