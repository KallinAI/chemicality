"""Flashquake's black-red volcanic shards shelter a glowing throat and ember eye."""
import math
import numpy as np
from faceted_scutes import PlateStudio
from porcelain import MaskSurface
from opal import mask_plate
from sculpt import rgb,unit
from woodland_shapes import finish

m=PlateStudio()
def magma(pts,seed):
    x,y,z=pts.T
    a=29*z-30*y+11*x+seed
    b=26*x+30*y+10*z+seed*.7
    seam=np.minimum(abs(np.sin(a+.9*np.sin(b*1.3))),abs(np.sin(b+.61*np.cos(a*1.5))))
    value=np.clip(.42+.32*np.sin(a*1.7)+.12*np.cos(b*4),0,1)
    c=rgb("732239")+(rgb("ed5621")-rgb("732239"))*value[:,None]
    return c+(rgb("ffd153")-c)*np.exp(-(seam/.19)**2)[:,None]

def shard(root,tip,w,h,n,seed):
    p,q=np.array(root),np.array(tip);d=unit(q-p);u=unit(np.cross(n,d));v=unit(np.cross(d,u))
    profile=[(1,0),(.76,.54),(.20,1),(-.44,.79),(-1,.12),(-.71,-.32),(.23,-.50),(.83,-.28)]
    rings=[]
    for t,sw,sh in [(0,.33,.36),(.16,.84,.87),(.34,1,1),(.55,.81,.91),
                    (.72,.62,.74),(.87,.34,.41),(.98,.054,.11),(1,.012,.02)]:
        mid=p+(q-p)*t+v*h*(.53*math.sin(math.pi*t))
        rings.append([mid+u*w*sw*i+v*h*sh*j for i,j in profile])
    first=len(m.parts[m.group]["alloy"]);m.loft(rings,"9e3439",finish="alloy")
    for pts,normals,c,_,_ in m.parts[m.group]["alloy"][first:]:
        raw=pts+m.joints[m.group]; c[:,:3]=magma(raw,seed)
        c[:,:3]*=(.45+.55*np.clip(normals@v,0,1))[:,None]
    for k in [0,2]:
        line=[]
        for j,ring in enumerate(rings):
            radius=.002+.003*np.sin(j*math.pi/7)
            line.append((*ring[k],radius,radius))
        m.stroke(line,"fb923e",finish="signal",sides=6)

m.form([(-.211,.280,.076,.109),(-.128,.302,.162,.181),(.031,.300,.201,.200),
        (.177,.264,.211,.177),(.290,.232,.159,.131),(.371,.193,.065,.069)],"553742")
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.129,.173]):
        x=s*(.123+.027*j)
        m.joint("Leg"+side+str(j),(x,.211,z))
        m.stroke([(x,.235,z,.066,.067),(x+s*.016,.135,z+.014,.063,.065),
                  (x+s*.025,.073,z-.028,.047,.050)],"603c49",sides=14)
        shard((x+s*.038,.215,z+.036),(x+s*.059,.133,z-.038),.045,.020,(s,.25,-.22),3+j)
        for k in [-1,0,1]:
            xx=x+s*(.021+.032*k);zz=z-.050+.006*abs(k)
            m.stroke([(xx,.072,zz,.028,.032),(xx,.055,zz-.037,.025,.029),
                      (xx,.028,zz-.059,.012,.015),(xx,.022,zz-.063,.003,.004)],"9d6964",sides=12)
    m.group="Body"
    for row,a in enumerate([1.53,1.12,.71,.27]):
        for j in range(4):
            z=-.147+.121*j; radius=1-.13*abs(j-1.4)
            p=np.array([s*.197*math.sin(a)*radius,.276+.191*math.cos(a)*radius,z])
            n=(s*math.sin(a),math.cos(a),.10)
            q=p+[s*(.057+.019*row),.115+.042*row-.057*j,z*.03+.179]
            shard(p,q,.086-.004*(row==3),.043+.006*row,n,2*j+row)
# The ore heart sits in a bank of throat fur, visibly glowing between the paws.
m.oval((0,.228,-.171),(.116,.117,.072),"a05041")
m.oval((0,.234,-.217),(.086,.091,.043),"ff8f2b","signal",30)
for j in range(3):
    rx=.073-j*.018;ry=.077-j*.016
    path=[]
    for a in np.linspace(0,math.tau,42):
        x=rx*math.cos(a);y=.235+ry*math.sin(a)
        z=-.215-.046*math.sqrt(max(.03,1-(x/.087)**2-((y-.234)/.093)**2))
        path.append((x,y,z,.003,.003))
    m.stroke(path,"ffd659",sides=7,finish="signal")
m.joint("Head",(0,.323,-.150))
sect=[(-.422,.319,.026,.022),(-.395,.326,.073,.038),(-.343,.346,.112,.060),
      (-.276,.373,.157,.095),(-.192,.381,.168,.125),(-.115,.360,.110,.091)]
def facepaint(p,n):
    x,y,z=p.T
    c=rgb("75353f")+(rgb("ae5660")-rgb("75353f"))*(.47+.18*np.cos(39*z+18*x))[:,None]
    cream=np.clip((.350-y)*12+(-z-.326)*5,0,1)
    return c+(rgb("e3b1a4")-c)*cream[:,None]
m.form(sect,"813846",paint=facepaint)
mask=MaskSurface(sect)
for s in [-1,1]:
    m.eye((s*.106,.367,-.329),(s*.70,.12,-.70),.043,.035,"ff9b20","572333",pupil="6b2832")
    mask_plate(m,mask,s,(-.399,-.178),(.26,.71),.34,.030,("8c3032","dc5c30","fa933b"))
    for k in range(3):
        p=mask.point(s,-.321+.025*k,.58+.39*k,.014)
        shard(p,p+[s*(.049+.018*k),.125-.036*k,.139+.017*k],.051,.024,
              (s*.55,.65,-.51),k+5)
    mask.ridge(m,s,[(-.402,1.91,.003,.002),(-.368,1.99,.005,.003),(-.324,1.94,.004,.003)],"652b35")
shard((0,.389,-.325),(0,.566,-.162),.071,.032,(0,.75,-.65),1)
m.oval((0,.334,-.412),(.021,.013,.013),"58313b","lens",14)
finish(m,"flashquake-fr")
