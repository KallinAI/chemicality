"""A shaggy bog ram with low curled horns, luminous moss spirals and heavy cloven feet."""
import math
import numpy as np
from terrestrial_studio import Studio, blend
from porcelain import MaskSurface
from sculpt import rgb, unit
from woodland_shapes import finish

m=Studio()
umber,olive,straw="5b5146","79713f","c3aa65"
def moss(p,n):
    x,y,z=p.T
    shade=.40+.19*np.sin(31*y+z*15-12*abs(x))+.16*np.cos(33*z+16*x)+.18*n[:,1]
    return blend(rgb("574d43"),rgb("b1a174"),shade)


def lock(p,q,w,n,seed):
    p,q=np.asarray(p),np.asarray(q);d=unit(q-p)
    width=unit(np.cross(n,d));normal=unit(np.cross(d,width))
    rings=[]
    for t,r in [(.006,.28),(.16,.78),(.40,1),(.66,.83),(.83,.55),(.98,.06),(1,.012)]:
        center=p+(q-p)*t+normal*w*.44*math.sin(math.pi*t)
        center+=width*w*.16*math.sin(t*math.pi*1.6+seed)
        rings.append([center+width*w*r*math.cos(a)+normal*w*r*.40*math.sin(a)
                      for a in np.arange(10)*math.tau/10])
    first=len(m.parts[m.group]["matte"]);m.loft(rings,olive)
    for pts,_,c,_,_ in m.parts[m.group]["matte"][first:]:
        v=pts+m.joints[m.group]-p
        t=np.clip(v@d/np.linalg.norm(q-p),0,1);u=v@width/w
        fleck=.46+.22*np.cos(u*14+seed)+.16*np.sin(t*8+seed)+.23*t
        c[:,:3]=blend(rgb("625945"),rgb(["cab675","aea26b","ba994f","b2a581"][seed%4]),fleck)
    # Two loose guard hairs interrupt the clump's outline and continue below its tip.
    for j,off in enumerate([-.43,.49]):
        path=[]
        for t in [.14,.43,.67,.87,1.12]:
            height=math.sin(min(t,1)*math.pi)
            at=p+(q-p)*t+width*w*(off*height+.19*math.sin(t*5+seed))+normal*w*.72*height
            rr=w*(.077 if t<.70 else .047 if t<1 else .010)
            path.append((*at,rr,rr*.68))
        m.stroke(path,["b7a36b","9d8c59","c7ac75"][(seed+j)%3],sides=6)


body=[(-.288,.356,.105,.115),(-.211,.369,.191,.175),(-.069,.390,.240,.192),
      (.089,.369,.228,.181),(.219,.338,.204,.161),(.327,.317,.142,.118),(.395,.303,.047,.055)]
m.form(body,olive,paint=moss)
hide=MaskSurface(body)
for side,s in [("L",-1),("R",1)]:
    for j,z in enumerate([-.179,.201]):
        x=s*(.156+.012*j)
        m.joint("Leg"+side+str(j),(x,.290,z))
        m.stroke([(x,.333,z,.091,.085),(x+s*.018,.227,z+.021*j,.085,.072),
                  (x+s*.031,.134,z-.016,.058,.062),(x+s*.033,.085,z-.026,.056,.057)],
                 "80735b",sides=18)
        for k in [-1,1]:
            u=x+s*.033+k*.030
            m.stroke([(u,.105,z-.037,.033,.046),(u+k*.003,.073,z-.055,.037,.055),
                      (u+k*.004,.033,z-.066,.037,.060),(u+k*.004,.018,z-.066,.032,.057)],
                     "a18b62",sides=13,bands=["78674f","b29d78","8f795d"])
    m.group="Body"
    for row,a in enumerate([1.57,1.17,.79,.39]):
        for j in range(7):
            z=-.233+j*.083+.023*(row%2)
            p=hide.point(s,z,a,.005)
            q=p+[s*(.027+.032*math.cos(a)),-.144-.046*math.sin(a)+.022*math.sin(j),.072+.036*math.sin(j*.8)]
            lock(p,q,.054,(s*math.sin(a),math.cos(a),.08),j+row*5)
    # The breeching hangs over the short tail and closes the back of the coat.
    for k in range(6):
        a=.31+.28*k
        p=hide.point(s,.314,a,.010)
        lock(p,p+[s*.022,-.146+.012*k,.102],.040,(s*math.sin(a)*.62,.23,.76),k+11)
    for k in range(5):
        z=-.234+k*.098;p=hide.point(s,z,.13,.006)
        lock(p,p+[s*.052,-.007,.112],.049,(s*.23,.94,.18),k+19)
    # A lichen trail sits on the shoulder coat and forms two legible gold spirals.
    for zc,ac in [(-.054,.88),(.120,1.13)]:
        path=[]
        for f in np.linspace(.016,1,57):
            phase=f*math.pi*2.7+.80
            z=zc+(.003+.065*f)*math.cos(phase)
            a=ac+(.035+.31*f)*math.sin(phase)
            p=hide.point(s,z,a,.041)
            rr=.003+.005*math.sin(math.pi*f)**.66
            path.append((*p,rr,rr))
        m.stroke(path,"dfd64e",sides=8,finish="signal")
m.joint("Tail",(0,.322,.306))
m.stroke([(0,.321,.293,.062,.055),(.016,.313,.373,.052,.047),(.031,.265,.413,.034,.031),
          (.041,.207,.421,.006,.005)],"867651",bands=[umber,olive,straw])
m.joint("Head",(0,.342,-.172))
skull=[(-.466,.253,.052,.032),(-.431,.267,.096,.059),(-.362,.304,.130,.085),
       (-.286,.348,.158,.122),(-.209,.368,.163,.125),(-.116,.356,.128,.103),(-.087,.337,.083,.068)]
m.form(skull,umber,paint=moss)
face=MaskSurface(skull)
for s in [-1,1]:
    m.eye((s*.118,.339,-.344),(s*.72,.17,-.68),.032,.024,"cca34c","514338")
    for j in range(5):
        p=face.point(s,-.323+j*.037,.54+j*.20,.005)
        lock(p,p+[s*.035,-.083-.008*j,.080],.050,(s*.65,.52,-.12),j+2)
    for j in range(3):
        p=face.point(s,-.374+.037*j,.41+.28*j,.003)
        lock(p,p+[s*.015,-.096,-.050],.044,(s*.40,.44,-.70),j)
    # Short forehead bangs frame the eyes and longer beard hairs break up the chin.
    for j in range(4):
        p=face.point(s,-.306+j*.012,.20+j*.15,.007)
        lock(p,p+[s*.027,-.060,-.096],.039,(s*.25,.44,-.80),j+20)
        p=face.point(s,-.395+j*.020,2.20+j*.12,.004)
        lock(p,p+[s*.012,-.105,.025],.030,(s*.49,-.42,-.62),j+13)
    # The horn turns outwards, down and back toward the cheek. Narrow alternating
    # ridges give the curve visible growth bands from both sides.
    horn=[]
    for t in np.linspace(0,1,49):
        angle=t*math.pi*1.59+.20
        x=s*(.106+.098*math.sin(t*math.pi*.73))
        y=.389+.092*math.sin(angle)+.040*(1-t)
        z=-.165-.131*(1-math.cos(angle))*.65-.065*t
        r=.056*(1-t**1.55)+.002
        horn.append((x,y,z,r*(1+.060*math.cos(t*95)),r*.88))
    first=len(m.parts["Head"]["matte"])
    m.stroke(horn,"ae9874",sides=18)
    for pts,_,c,_,_ in m.parts["Head"]["matte"][first:]:
        q=pts+m.joints["Head"]
        ix=np.argmin(np.sum((q[:,None]-np.array(horn)[None,:,:3])**2,axis=2),axis=1)
        v=.49+.23*np.cos(ix*1.96)+.22*ix/48
        c[:,:3]=blend(rgb("756149"),rgb("dfc29a"),v)
    face.ridge(m,s,[(-.453,1.03,.004,.004),(-.440,1.08,.009,.011),(-.431,1.09,.005,.004)],"493b36")
    face.ridge(m,s,[(-.446,1.95,.002,.003),(-.413,2.03,.005,.004),(-.381,2.02,.004,.002)],"534438")
finish(m,"siltbeast")
