"""Platemole's low, copper-domed shell and six jointed, gilded digging spurs."""
import math
import numpy as np
from faceted_scutes import PlateStudio, muzzle_paint
from opal import mask_plate
from porcelain import MaskSurface
from sculpt import TAU
from veined_scutes import scute

m=PlateStudio()
copper=("744958","bf7c65","e4bb88","e0a75e")
shale=("51475d","776982","aba4b0","ca975f")
brass=("67504d","ae835f","d1b28e","cca26b")
body=[(-.269,.282,.078,.062),(-.193,.303,.181,.130),(-.052,.312,.228,.175),
      (.103,.303,.243,.178),(.236,.278,.201,.154),(.339,.236,.123,.106),(.390,.220,.044,.054)]
m.form(body,"645966",paint=muzzle_paint("584957","807480","a79588",-.12,.20))
shell=MaskSurface(body)
# Interlocking roof facets on the broad thorax split into smaller shingles at its tapered rear.
for s in [-1,1]:
    for row,a in enumerate([1.49,1.02,.58,.16]):
        for j in reversed(range(4)):
            z=-.207+.121*j+.020*(row%2)
            root=shell.point(s,z,a,.003)
            end_z=min(.378,z+.163)
            tip=shell.point(s,end_z,a+.15,.016)
            outward=(s*math.sin(a),math.cos(a),.13)
            colors=copper if row>=2 and (j+row)%4!=0 else shale
            scute(m,root,tip,.090-.007*(j==3),outward,colors[0],colors[2],colors[3],
                  depth=.42,arch=.18,seed=j+row)
    for j,z in enumerate([-.174,.031,.225]):
        x=s*(.137+.019*(j==1))
        side="L" if s<0 else "R"
        m.joint("Leg"+side+str(j),(x,.243,z))
        knee=np.array([s*(.224+.021*(j==1)),.205,z+.023])
        ankle=np.array([s*(.238+.027*(j==1)),.085,z-.022])
        m.stroke([(x,.245,z,.058,.061),(*knee,.066,.069),(*ankle,.044,.047)],"756376",
                 sides=14,bands=["63556a","826d7c"])
        # Sloping hexagonal greaves overlap the base of the long curved claw.
        m.scute(knee+[0,.038,.023],ankle+[s*.022,.005,-.017],.062,.026,(s,.42,-.31),shale)
        m.stroke([(*ankle,.043,.043),(ankle[0]+s*.010,.068,z-.054,.044,.038),
                  (ankle[0]+s*.012,.046,z-.082,.033,.029),(ankle[0]+s*.008,.021,z-.104,.013,.017),
                  (ankle[0],.012,z-.106,.002,.003)],"bd9671",sides=13,
                 bands=["907366","c29a68","dfb47c","bd8e60"])
    m.group="Body"
for j in range(3):
    z=.196+j*.050
    path=[]
    for a in np.linspace(1.60,4.68,26):
        sign=1 if a<=math.pi else -1
        pos=shell.point(sign,z,a if sign>0 else TAU-a,.006)
        width=.008*math.sin((a-1.58)/3.1*math.pi)+.003
        path.append((*pos,width,width*.75))
    m.stroke(path,"786a75",sides=9)
m.joint("Head",(0,.277,-.168))
face_sections=[(-.411,.218,.024,.023),(-.382,.229,.078,.046),(-.328,.260,.130,.069),
               (-.252,.290,.177,.097),(-.178,.298,.176,.106),(-.116,.285,.124,.081)]
m.form(face_sections,"9c877d",paint=muzzle_paint("665861","9c827a","d4ae8e",-.285,.25))
face=MaskSurface(face_sections)
for s in [-1,1]:
    m.iris((s*.122,.283,-.308),(s*.70,.15,-.70),.045,.036)
    mask_plate(m,face,s,(-.388,-.140),(.18,.66),.43,.033,("b98475","e2ab83","e0b16a"))
    for k in range(3):
        z=-.337+.057*k
        root=face.point(s,z,.88+.22*k,.004)
        m.scute(root,root+[s*.046,.023,.113],.056,.029,(s*.72,.56,-.35),copper if k<2 else shale)
    face.ridge(m,s,[(-.397,.97,.003,.002),(-.387,1.09,.006,.007),(-.38,1.16,.004,.003)],"4b4147")
    face.ridge(m,s,[(-.388,1.99,.003,.002),(-.354,1.98,.004,.004),(-.31,1.91,.005,.002)],"68515a")
m.write("platemole")
