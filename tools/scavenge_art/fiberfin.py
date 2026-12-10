"""Fiberfin's free-swimming S-curve, a swept crown and a recurved ribbed tail fan."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from terrestrial_studio import Studio
from sculpt import TAU, rgb, unit
from opal import lamella, mask_plate, play_of_color
from porcelain import MaskSurface

m=Studio()
spine=np.array([[-.06,.240,.368,.055],[-.037,.217,.291,.083],[-.012,.190,.184,.101],
                [.035,.197,.065,.125],[.047,.257,-.048,.134],[.027,.337,-.091,.121],
                [-.003,.425,-.063,.100],[-.033,.501,.018,.086],[-.044,.579,.033,.069],
                [-.023,.640,-.026,.060],[0,.678,-.108,.056]])
profile=PchipInterpolator(range(len(spine)),spine)
derivative=profile.derivative()


def frame(t):
    x,y,z,r=profile(t)
    d=unit(derivative(t)[:3]); u=unit(np.array([1.,0,0])-d*d[0])
    return np.array([x,y,z]),r,d,u,np.cross(d,u)


def scales(t,a):
    p,r,d,u,v=frame(t); n=u*np.cos(a)+v*np.sin(a)
    return p+r*n,r,d,n


rings=[]
for t in np.linspace(0,10,75):
    p,r,d,u,v=frame(t)
    rings.append([p+r*(u*np.cos(a)+v*np.sin(a)) for a in np.arange(32)*TAU/32])
m.loft(rings,"a97faa")
for points,n,c,_,_ in m.parts["Body"]["matte"]:
    x,y,z=points.T
    color=play_of_color(y*3+x*2,z*4,2)
    c[:,:3]=color*(.73+.23*np.cos(52*y-29*z+8*x)**2)[:,None]
# The soft, pearly flank scales follow the bends instead of forming horizontal rings.
for row in range(9):
    a=(row+.32)*TAU/9
    for j,t in enumerate(np.arange(.52+row%2*.24,9.70,.59)):
        p,r,d,n=scales(t,a)
        lamella(m,p+.033*d,p-.058*d+.006*n,r*.40,n,1.2*j+row,rise=.15)

m.joint("Tail",(-.060,.241,.350))
# The three lobes overlap like stained glass and hook back towards the belly.
for j in range(3):
    path=[]
    # Each lobe rises out of the tailstock, rounds the crest, then points down.
    guide=PchipInterpolator([0,.25,.52,.72,1],
        [[-.060,.239,.342],[-.065,.300+.014*j,.405],[-.078,.294+.026*j,.492+.011*j],
         [-.086,.238+.022*j,.546+.017*j],[-.092,.133-.014*j,.553+.022*j]])
    for t in np.linspace(0,1,32):
        p=guide(t)+[j*.014,0,0]
        r=(.054*math.sin(t*math.pi)**.7+.018*(1-t))*(1-.25*t)+.001
        path.append((*p,r*.43,r))
    offset=len(m.parts["Tail"]["lens"])
    m.stroke(path,"b294dd",sides=14,finish="lens")
    for pts,n,c,_,_ in m.parts["Tail"]["lens"][offset:]:
        w=pts+m.joints["Tail"]
        c[:,:3]=play_of_color(w[:,2]*5,w[:,1]*7,j+.4)
    m.stroke([(x-.004,y+r*.77,z,.0025,.0025) for x,y,z,_,r in path[:-2]],"f3cfb7",sides=6)

m.joint("Head",(0,.655,-.078))
head=[(-.312,.670,.018,.021),(-.290,.674,.054,.041),(-.246,.683,.083,.053),
      (-.177,.694,.120,.081),(-.100,.690,.132,.090),(-.032,.670,.103,.072),(.034,.638,.040,.038)]
m.form(head,"c8a2cd",paint=lambda p,n: play_of_color(p[:,1]*5,p[:,2]*4,2)*.87)
mask=MaskSurface(head)
for s in [-1,1]:
    m.eye((s*.092,.699,-.218),(s*.70,.15,-.72),.046,.032,"a765c2","5b416b")
    for j in range(3):
        root=mask.point(s,-.206+.032*j,.55+j*.37,.007)
        lamella(m,root,root+[s*.067,.073-.047*j,.174+.014*j],.046,(s*.61,.55,-.34),3+j)
    mask_plate(m,mask,s,(-.284,-.083),(.35,.72),.32,.023,("b78ab5","dfbfd0","e6b983"))
    mask.ridge(m,s,[(-.301,.92,.003,.002),(-.293,.99,.006,.004),(-.285,1.02,.003,.002)],"735063")
    mask.ridge(m,s,[(-.294,1.94,.004,.002),(-.263,1.95,.005,.003),(-.231,1.93,.003,.002)],"896079")
lamella(m,(0,.746,-.167),(0,.796,.042),.057,(0,1,-.21),1)
m.write("fiberfin")
