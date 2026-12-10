"""Flashquill: a little ivory eagle with a swept crest and glacial primary feathers."""
import math
import numpy as np
from sculpt import Model, TAU, rgb, unit
from field_finish import save_field_sculpt

m=Model()
IVORY="e6cda6"
DARK="a87e58"


def oval(p,r,col,finish="matte"):
    m.orb(p,r,col,sides=24,rings=15,finish=finish)


def plume(start,end,width,normal,tip_color,root_color=IVORY,shaft=True):
    """A keeled, notched vane with a narrow rachis standing off the upper surface."""
    start,end=np.asarray(start),np.asarray(end)
    direction=unit(end-start)
    e=unit(np.cross(direction,normal))
    up=unit(np.cross(e,direction))
    rings=[]
    for t in np.linspace(.014,.998,19):
        bow=math.sin(t*math.pi)
        center=start+(end-start)*t+up*(width*.27*bow)
        radius=width*(math.sin(math.pi*t)**.63)*(1.13-.38*t)
        ring=[]
        for a in np.arange(16)*TAU/16:
            notch=1-.13*max(t-.28,0)*(1+math.cos(t*43+.8*np.sign(math.cos(a))))
            ring.append(center+e*(math.cos(a)*radius*notch)-up*math.sin(a)*radius*.24)
        rings.append(ring)
    first=len(m.parts[m.group]["matte"])
    m.loft(rings,IVORY)
    for p,_,c,_,_ in m.parts[m.group]["matte"][first:]:
        v=p+m.joints[m.group]-start
        t=np.clip(v@direction/np.linalg.norm(end-start),0,1)
        barbs=.5+.5*np.cos(t*60-np.abs(v@e)/width*3.7)
        dye=np.clip((t-.24)*1.55,0,1)
        c[:,:3]=(rgb(root_color)+(rgb(tip_color)-rgb(root_color))*dye[:,None])*(.88+.12*barbs[:,None])
    if shaft:
        path=[]
        for t in [.05,.27,.52,.73,.94]:
            at=start+(end-start)*t+up*width*.50*math.sin(t*math.pi)
            r=.0035*(1-t)+.001
            path.append((*at,r,r))
        m.sweep(path,"f1dabb",sides=7)


oval((0,.395,.046),(.189,.249,.218),"d3ad85")
# Layered ivory bib and pointed skirt of breast feathers.
for j in range(11):
    a=TAU*j/11
    dx,dz=math.cos(a),math.sin(a)
    plume((.135*dx,.55,.016+.135*dz),(.182*dx,.265+.019*math.sin(a*3),.024+.202*dz),
          .064,(dx,.10,dz),"eddec5",DARK,False)
for side in [-1,1]:
    x=.090*side
    m.joint("Leg%s0"%("L" if side<0 else "R"),(x,.261,.035))
    m.sweep([(x,.286,.030,.049,.052),(x,.196,.045,.042,.043),(x,.106,.024,.032,.030),
             (x,.069,-.007,.044,.044)],"cc8737",sides=15)
    for k in [-1,0,1,2]:
        reach=.093 if k!=2 else -.081
        drift=.047*k if k!=2 else 0
        m.sweep([(x,.074,-.008,.024,.029),(x+drift*.64,.045,-reach*.66,.021,.022),
                 (x+drift,.033,-reach,.018,.018),(x+drift*1.12,.030,-reach*1.24,.009,.010),
                 (x+drift*1.14,.014,-reach*1.30,.002,.003)],"e9ac52",sides=11,
                bands=["c98037","e1a148","78543d","534235"])
    m.joint("WingL" if side<0 else "WingR",(side*.14,.522,.042))
    for row,(count,length,w,col) in enumerate([(6,.380,.058,"83bdc8"),(6,.275,.061,"e1c7a3"),(5,.182,.055,"fff0d5")]):
        for k in range(count):
            spread=k/(count-1)
            sx=.146+.050*math.sin(spread*math.pi)+row*.013
            start=(sx*side,.493+.056*row-.025*spread,-.055+.196*spread)
            end=(side*(sx+.083+.036*spread),start[1]-length*(.86-.30*spread),start[2]+length*(.43+.66*spread))
            plume(start,end,w,(side,.31,.10),col,"bc946e",shaft=row!=2)

m.joint("Tail",(0,.333,.217))
for j in [-2,-1,0,1,2]:
    plume((j*.023,.334,.168),(j*.078,.185+.015*abs(j),.493-.026*abs(j)),.051,(0,.94,.22),"a7c6ce")
m.joint("Head",(0,.510,-.053))
oval((0,.644,-.085),(.180,.165,.175),"e4cba9")
for side in [-1,1]:
    for j in range(4):
        plume((side*(.070+.022*j),.756-.037*j,-.056),(side*(.124+.029*j),.848-.063*j,.142+.021*j),
              .055,(side,.74,.05),"fff0d5","c09a71")
    # Scalloped mantle feathers overlap the cheek, keeping the head and neck
    # textured even when the bird turns away from the player.
    for j in range(5):
        a=(j+.5)*math.pi/5
        nx,nz=side*math.sin(a),math.cos(a)
        plume((nx*.133,.694,-.075+nz*.139),
              (nx*.170,.558-.015*math.cos(2*a),-.035+nz*.150),
              .041,(nx,.22,nz),"ebddc4","b59b82")
    eye=np.array((side*.112,.683,-.201))
    n=np.array((side*.63,.12,-.76))
    for offset,r,col in [(0,(.061,.061,.041),"855f42"),(.012,(.050,.049,.040),"3c3032"),
                         (.026,(.040,.039,.032),"54baba"),(.042,(.025,.028,.023),"242c32")]:
        oval(eye+n*offset,r,col,"lens")
    oval(eye+n*.055+[-.006,.014,-.003],(.010,.011,.005),"e1fff1","signal")
    plume((side*.045,.724,-.244),(side*.177,.736,-.133),.022,(side,.7,-.6),"f3dfba")
# Dark cutting edge visible below a hooked golden upper mandible.
m.sweep([(0,.637,-.218,.071,.038),(0,.633,-.281,.058,.030),(0,.638,-.338,.028,.013),
         (0,.649,-.355,.004,.004)],"745033",sides=18)
m.sweep([(0,.659,-.215,.077,.048),(0,.667,-.273,.072,.046),(0,.661,-.317,.045,.037),
         (0,.639,-.353,.025,.026),(0,.606,-.355,.004,.005)],"e7a343",sides=23)
for s in [-1,1]:
    oval((s*.055,.687,-.264),(.010,.006,.011),"805731")
save_field_sculpt(m,"flashquill")
