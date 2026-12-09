"""The long-legged brass Lockflare carries three banks of acid-yellow crystal sails."""
import numpy as np
from sculpt import unit, rgb
from faceted_scutes import PlateStudio

m=PlateStudio()
armor=("332b30","62564e","ad9461","dfc359")
citron=("756b2f","b6ae31","e4df42","f7ed6b")
def lance(base,tip,radii,shade):
    p,q=np.array(base),np.array(tip)
    first=len(m.parts[m.group]["lens"])
    m.stroke([(*p,radii[0]*.38,radii[1]*.43),(*(p*.72+q*.28),*radii),
              (*(p*.35+q*.65),radii[0]*.65,radii[1]*.67),(*q,.002,.002)],
             shade,flat=True,sides=5,finish="lens")
    for pts,n,c,_,_ in m.parts[m.group]["lens"][first:]:
        t=(pts+m.joints[m.group]-p)@unit(q-p)
        light=np.clip(.52+.35*n[:,1]+.16*np.sin(45*t)+.07*np.cos(65*pts[:,0]),0,1)
        c[:,:3]=rgb("76712d")+(rgb(shade)-rgb("76712d"))*light[:,None]

m.form([(-.27,.46,.042,.069),(-.18,.48,.122,.129),(-.03,.48,.146,.148),
        (.135,.45,.135,.116),(.27,.412,.095,.078),(.35,.405,.024,.025)],"514449")
for s,side in [(-1,"L"),(1,"R")]:
    for k in range(4):
        z=-.16+.104*k
        m.scute((s*.063,.53,z),(s*.16,.446,z+.119),.073,.032,(s,.45,.1),armor)
    for k in range(3):
        z=-.122+.115*k
        tip=(s*(.086+.013*k),.818-.099*k,z+.224)
        lance((s*.065,.555-.032*k,z),tip,(.059,.034),"f3e744")
    for k,z in enumerate([-.145,.181]):
        x=s*.097
        m.joint("Leg"+side+str(k),(x,.443,z))
        knee=np.array([s*(.147+.028*k),.256,z-.066+.092*k])
        hock=np.array([s*(.181+.022*k),.151,z+.030+.112*k])
        toe=np.array([s*(.215+.030*k),.037,z-.050+.133*k])
        m.stroke([(x,.456,z,.054,.075),(*knee,.049,.055),(*hock,.033,.037),
                  (*toe,.021,.034)],"5b4c40",sides=9)
        m.scute((x,.461,z),knee+[s*.030,-.027,-.014],.058,.034,(s,.35,-.27),armor)
        m.scute(knee,hock+[s*.018,-.021,.003],.042,.026,(s,.4,0),armor)
        m.stroke([(*toe,.043,.050),(*(toe+[s*.009,-.019,-.033]),.046,.060),
                  (*(toe+[s*.013,-.025,-.048]),.044,.060)],"b7a43c",finish="alloy",flat=True,sides=6)
    m.group="Body"
m.joint("Head",(0,.495,-.177))
m.form([(-.465,.436,.009,.014),(-.409,.469,.043,.049),(-.331,.529,.071,.064),
        (-.245,.55,.110,.085),(-.169,.516,.076,.066)],"665044")
for s in [-1,1]:
    m.scute((s*.014,.578,-.276),(s*.058,.644,-.115),.057,.030,(s*.5,.77,-.22),armor)
    m.scute((s*.030,.538,-.357),(s*.094,.561,-.230),.040,.017,(s,.56,-.44),citron)
    m.eye((s*.058,.527,-.344),(s*.8,.12,-.56),.031,.023,"e6dc37","675637")
lance((0,.510,-.300),(0,.431,-.469),(.049,.033),"efe242")
m.write("lockflare")
