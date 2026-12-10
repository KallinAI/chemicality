"""Chrometail: a coiled metallic snake, with a cream ventral ladder and swept silver casque."""
import numpy as np
from sculpt import unit
from faceted_scutes import PlateStudio, muzzle_paint

m=PlateStudio()
azure=("22364f","336581","6ec5dc","b39461")
cyan=("12405d","257b9f","58bad2","7796ac")
pewter=("303748","69748e","b1bccf","ba8d58")
ivory=("846752","c7b292","efd8b5","b8956e")
# A single tubular helix rises slowly out of its coil, showing the side
# markings on the outside and the smaller keel scales facing the hollow.
def coil(t):
    a=t*np.pi*1.68+.72
    return np.array([.257*np.sin(a),.120+.059*t,.038+.206*np.cos(a)])
ts=np.linspace(0,1,38)
m.stroke([(*coil(t),.080+.046*t,.080+.038*t) for t in ts],"426983",sides=24)
for row,t in enumerate(np.linspace(.03,.99,20)):
    p=coil(t)
    tangent=unit(coil(t+.002)-coil(t-.002))
    radial=unit([p[0],0,p[2]-.038])
    for j,a in enumerate([-.99,-.18,.63,1.37,2.18,2.92]):
        n=unit(radial*np.cos(a)+np.array([0,1,0])*np.sin(a))
        r=.080+.042*t
        root=p+n*r+tangent*(.016 if j%2 else -.012)
        tip=root-tangent*.105+n*.015
        m.scute(root,tip,.035,.017,n,azure if (j+row)%3 else cyan)
start=coil(1)
neck=np.array([start,[-.115,.225,.073],[-.047,.304,.067],[.035,.376,.054],
               [.082,.465,.033],[.082,.534,-.013],[.047,.599,-.072],[.018,.637,-.118]])
radii=[(.124,.112),(.119,.111),(.115,.105),(.107,.098),
       (.094,.088),(.087,.081),(.081,.073),(.071,.068)]
m.stroke([(*p,*r) for p,r in zip(neck,radii)],"9f8d76",sides=26)
for j in range(1,len(neck)):
    p=neck[j]
    tangent=unit(neck[min(j+1,len(neck)-1)]-neck[j-1])
    u=unit(np.array([1,0,0])-tangent*tangent[0]); v=np.cross(tangent,u)
    for a in np.linspace(-np.pi,np.pi,8,endpoint=False):
        n=unit(u*np.sin(a)+v*np.cos(a))
        root=p+n*(radii[j][0]*.93)
        light=n[2]<-.38
        m.scute(root,root-tangent*(.116 if light else .099)+n*.012,.051 if light else .037,
                .015 if light else .020,n,ivory if light else pewter,finish="matte" if light else "alloy")
m.joint("Tail",coil(.025))
m.stroke([(*coil(.04),.082,.076),(.106,.126,.241,.072,.066),(.020,.151,.269,.052,.047),
          (-.055,.174,.282,.034,.031),(-.116,.19,.265,.003,.004)],"3f789a",sides=22)
m.scute((.089,.179,.247),(-.108,.199,.272),.041,.019,(0,1,0),azure)
m.joint("Head",(.027,.616,-.102))
m.form([(-.383,.615,.025,.021),(-.354,.636,.078,.045),(-.290,.658,.123,.070),
        (-.208,.683,.160,.115),(-.132,.690,.140,.118),(-.061,.666,.079,.078)],"69636d",paint=muzzle_paint("585263","988b96","d1b088",-.284,.643))
m.stroke([(0,.626,-.360,.066,.019),(0,.618,-.318,.101,.024),
          (0,.615,-.249,.124,.028),(0,.634,-.185,.111,.030)],"c8a67e",sides=18)
m.scute((0,.650,-.356),(0,.712,-.245),.060,.019,(0,.75,-.55),pewter)
for s in [-1,1]:
    m.oval((s*.041,.654,-.351),(.010,.007,.008),"392d33")
    m.iris((s*.103,.667,-.288),(s*.72,.12,-.68),.053,.052,pupil=False)
    for j in range(3):
        m.scute((s*(.035+.032*j),.733-.019*j,-.273+.015*j),
                (s*(.077+.047*j),.827-.041*j,-.080+.031*j),.042,.025,(s*.5,.7,-.53),pewter)
    for j in range(3):
        m.scute((s*.115,.680-.020*j,-.262+.019*j),(s*(.184-.006*j),.717-.044*j,-.103+.023*j),
                .032,.021,(s,.05,-.42),pewter)
    m.scute((s*.052,.694,-.307),(s*.126,.734,-.228),.024,.014,(s*.4,.5,-.8),pewter)
m.scute((0,.739,-.246),(0,.840,-.121),.046,.023,(0,.65,-.76),pewter)
for s in [-1,1]:
    m.ink([(s*.027,.646,-.365,.005),(s*.040,.646,-.357,.007),(s*.049,.648,-.351,.003)],
          (s*.25,.25,-1),"483630")
    m.ink([(s*.021,.614,-.376,.002),(s*.070,.613,-.348,.004),(s*.111,.625,-.301,.006),
           (s*.135,.640,-.265,.002)],(s*.54,-.18,-1),"59434a")
m.write("chrometail")
