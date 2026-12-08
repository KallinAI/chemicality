"""Crouching charcoal kitten with a ruffled graphite coat and a rising smoke curl."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from sculpt import Model, TAU, rgb
from woodland_shapes import oval, lock, blend, eyes, ears, paw, cat_face, finish

m=Model()
def charcoal(p,n):
    x,y,z=p.T
    fleck=.5+.5*np.sin(15*x+7*z+4*np.sin(5*y))
    return blend(rgb("302e3d"),rgb("797183"),(.19+.40*fleck)*(.53+.4*y)+.12*(-z))
oval(m,(0,.306,.070),(.236,.233,.318),"504957",detail=44,paint=charcoal)
# Angular locks overlap the haunches and interrupt the back silhouette.
for s in [-1,1]:
    for j in range(5):
        z=-.08+.080*j
        lock(m,[(s*.143,.404,z,.066,.064),(s*.197,.404,z+.028,.063,.053),
                (s*.240,.362,z+.081,.002,.002)],["494554","625b69","514959"][j%3])
    for rear in [0,1]:
        x=s*(.151 if rear else .123)
        z=.223 if rear else -.147
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.291,z))
        oval(m,(x,.216,z),(.099 if rear else .067,.142,.100 if rear else .070),"47414f")
        paw(m,x,.065,z-.048,.081,.100,"514957","675f71")
    m.group="Body"
m.joint("Head",(0,.351,-.160))
oval(m,(0,.456,-.199),(.229,.198,.179),"504959",detail=52,paint=charcoal)
for s in [-1,1]:
    ears(m,s,(.122,.550,-.208),.234,.076,"4b4555","a490ac","38323f")
    eyes(m,(s*.109,.475,-.342),(s*.39,.02,-.93),.060,.063,"d3cfe9",slit=.43)
    for j in range(3):
        lock(m,[(s*.136,.487-j*.038,-.268,.065,.042),(s*.190,.506-j*.051,-.248,.062,.041),
                (s*(.264-j*.009),.521-j*.059,-.194,.003,.003)],["625968","514b58","6d636f"][j])
for j in range(-2,3):
    x=j*.043
    lock(m,[(x,.586,-.218,.040,.047),(x,.622,-.208,.038,.040),
            (x+.014,.667-.011*abs(j),-.170,.003,.003)],"514b5a")
cat_face(m,.067,.416,-.346,"3c313b","645b68")
m.joint("Tail",(0,.342,.299))
tail=[(0,.338,.285,.074,.064),(.081,.397,.403,.094,.087),(.150,.516,.464,.089,.081),
      (.132,.624,.455,.072,.067),(.059,.710,.431,.055,.050),(-.029,.753,.424,.048,.044),
      (-.059,.821,.437,.043,.042),(-.002,.871,.467,.035,.036),(.065,.892,.468,.026,.027),
      (.088,.933,.448,.020,.020),(.060,.966,.430,.008,.010),(.025,.966,.423,.002,.002)]
section = PchipInterpolator(np.arange(len(tail)), np.asarray(tail), axis=0)
lock(m,section(np.linspace(0,len(tail)-1,76)), "796e80", sides=28)
for points, normals, colors, _, _ in m.parts["Tail"]["matte"]:
    x,y,z = (points + m.joints["Tail"]).T
    spiral = np.sin(y*40 + 3*np.arctan2(normals[:,0], normals[:,2]))
    ash = np.clip((y-.36)*1.42 + .13*spiral, 0, 1)
    colors[:,:3] = blend(rgb("494552"),rgb("ae9fb7"),ash)
for j in range(8):
    a=j*TAU/8
    x=.147+.045*math.cos(a);z=.45+.045*math.sin(a)
    lock(m,[(x,.46,z,.030,.033),(x+.014,.536,z+.01,.039,.037),
            (x-.020,.599+.025*math.sin(a),z,.002,.003)],"726677")
finish(m,"sootling")
