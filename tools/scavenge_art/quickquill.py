"""Quickquill, a small violet owl with a cream facial disk and two opal tail pendants."""
import math
import numpy as np
from faceted_scutes import PlateStudio
from opal import lamella
from sculpt import TAU
from woodland_shapes import eyes

m=PlateStudio()
cream=("9b7866","d9b998","f2ddbd","d6b694")
plum=("635074","987daf","cbb1ca","cb9e80")
violet=("766086","b396c1","e2bfd8","d8b777")
m.form([(-.19,.335,.046,.071),(-.137,.325,.157,.155),(-.040,.328,.195,.181),
        (.084,.344,.188,.192),(.180,.317,.132,.135),(.262,.295,.039,.051)],"a4869f")
# Small rounded coverts overlap the belly in successive arcs, pale at the front.
for row,(y,r) in enumerate([(.243,.164),(.322,.19),(.393,.176)]):
    for j in range(14):
        a=(j+.45*(row%2))*TAU/14;x,z=math.sin(a),math.cos(a)
        root=np.array([x*r,y,z*r+.028])
        m.scute(root,root+[.011*x,-.090,.021*z+.011],.048,.020,(x,.19,z),
                cream if z<.27 else plum,finish="matte")
for s,side in [(-1,"L"),(1,"R")]:
    m.joint("Leg"+side+"0",(s*.094,.202,.016))
    x=s*.094
    m.stroke([(x,.202,.015,.048,.045),(x,.138,.012,.036,.036),
              (x,.090,-.013,.038,.047)],"a27856")
    for j in [-1,0,1,2]:
        xx=x+(.044*j if j!=2 else 0);z=-.119+abs(j)*.010 if j!=2 else .065
        m.stroke([(x,.087,-.013,.025,.026),(xx,.072,z*.65,.021,.020),
                  (xx,.051,z,.016,.019),(xx,.035,z*1.12,.005,.008),(xx,.025,z*1.12,.002,.002)],
                 "cda470",bands=["a98463","cea46c","7d5f4b","66504a"])
    m.joint("Wing"+side,(s*.144,.421,.047))
    for row,(count,length) in enumerate([(6,.315),(5,.231),(5,.150)]):
        for j in range(count):
            t=j/(count-1)
            root=np.array([s*(.161+.024*row+.014*math.sin(math.pi*t)),.397+.031*row-.014*t,-.039+.166*t])
            tip=root+[s*(.077+.049*t),-length*(.71-.13*t),length*(.81+.28*t)]
            m.scute(root,tip,.052+.004*row,.020,(s,.28,.1),violet if row==2 else plum,finish="matte")
            if row<2 and j%2==0:
                # Brass terminals on the primary feathers catch light at the folded wingtip.
                p=root*.30+tip*.70
                m.scute(p,tip+[s*.004,.001,.002],.023,.007,(s,.22,.1),cream,finish="alloy")

m.joint("Tail",(0,.277,.179))
for j in [-1,0,1]:
    m.scute((j*.043,.287,.162),(j*.060,.195,.361-.024*abs(j)),.055,.023,(0,1,.15),plum)
for s in [-1,1]:
    m.stroke([(s*.043,.252,.208,.013,.013),(s*.084,.215,.286,.009,.010),
              (s*.100,.177,.334,.010,.011)],"a87d59",finish="alloy")
    root=np.array([s*.100,.179,.328]);tip=root+[s*.041,-.143,.117]
    lamella(m,root,tip,.054,(s*.32,.50,.85),int(s+3),rise=.55)
    m.oval(root,(.025,.026,.022),"c29863","alloy",14)

m.joint("Head",(0,.449,-.043))
m.form([(-.243,.509,.048,.036),(-.210,.529,.118,.093),(-.150,.553,.171,.133),
        (-.077,.555,.191,.159),(.000,.557,.171,.136),(.083,.540,.118,.100),(.127,.526,.047,.049)],"a086a6")
for j in range(-5,6):
    a=j*.29;x,z=math.sin(a),math.cos(a)
    root=np.array([x*.158,.591,.003+z*.104])
    m.scute(root,root+[x*.027,-.086,z*.067],.048,.022,(x,.23,z),plum,finish="matte")
for row in range(2):
    for j in range(-4,5):
        a=j*.29+.11*row;x,z=math.sin(a),math.cos(a)
        root=np.array([x*(.162-row*.012),.614+.044*row,-.045+z*(.149-row*.021)])
        m.scute(root,root+[x*.023,-.073,z*.040],.047,.021,(x,.22,z),violet,finish="matte")
for s in [-1,1]:
    # A continuous cream-and-gold disk frames each forward-facing eye.
    center=np.array([s*.095,.561,-.201]);n=np.array([s*.37,.11,-.92])
    u=np.array([.928,0,s*.373]);v=np.cross(u,n);v/=np.linalg.norm(v)
    disk=[]
    for r,lift in [(1,-.003),(.86,.007),(.50,.012),(.05,.012)]:
        disk.append([center+u*.098*r*math.cos(a)+v*.087*r*math.sin(a)+n*lift for a in np.arange(40)*TAU/40])
    m.loft([ring[::-1] for ring in disk],"debd99",finish="matte",bands=["b9977c","ead1b4","ceb096"])
    for j in range(14):
        a=j*TAU/14;d=u*math.cos(a)+v*math.sin(a)
        root=center+d*.044
        m.scute(root,center+d*(.099+.010*math.sin(a)),.023,.012,n,cream,finish="matte")
    eyes(m,center+n*.017,n,.057,.049,"a35ac2",pupil="382d45",sclera="604653",slit=.77)
    for k in range(4):
        root=(s*(.027+.026*k),.631-.014*k,-.180+.012*k)
        tip=(s*(.089+.030*k),.744-.016*k,.007+.036*k)
        m.scute(root,tip,.048,.027,(s*.45,.82,-.31),violet if k%2 else plum,finish="matte")
    m.scute((s*.016,.600,-.230),(s*.161,.638,-.154),.027,.014,(s*.28,.48,-.82),cream,finish="matte")
m.stroke([(0,.531,-.217,.042,.032),(0,.522,-.249,.041,.032),
          (0,.502,-.269,.029,.029),(0,.478,-.276,.016,.019),(0,.458,-.269,.002,.003)],
         "d0a46c",sides=18)
m.write("quickquill")
