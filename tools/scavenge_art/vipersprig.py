"""Closed S-curved serpent, lime labial scales and two veined spring leaves."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from sculpt import Model, TAU, rgb, unit
from woodland_shapes import oval,lock,eyes,blend,finish

m=Model()
# A low open coil rises backward from the belly, then forward into the skull.
# The transported section frame keeps ventral scutes facing the outside of the S.
path=np.array([(.419,.214,.180,.013),(.396,.159,.179,.028),(.328,.109,.222,.045),
               (.243,.088,.279,.068),(.109,.097,.318,.086),(-.063,.105,.302,.096),
               (-.217,.121,.223,.105),(-.291,.124,.080,.108),(-.271,.132,-.083,.116),
               (-.151,.167,-.170,.127),(.016,.218,-.166,.128),(.125,.281,-.095,.117),
               (.125,.362,.013,.108),(.042,.457,.064,.093),(-.030,.559,.021,.094),
               (-.031,.648,-.082,.101),(-.004,.690,-.156,.111)])
curve=PchipInterpolator(np.arange(len(path)),path,axis=0)
rings=[]; pig=[]
for i,t in enumerate(np.linspace(0,len(path)-1,155)):
    x,y,z,r=curve(t);center=np.array([x,y,z]);axis=unit(curve.derivative()(t)[:3])
    ref=np.array([0,-1,0]) if i==0 else v
    # Parallel transport around the coil; correct the neck to show pale throat toward -Z.
    v=unit(ref-axis*np.dot(ref,axis))
    if t>11:
        aim=np.array([0,-.24,-1])
        toward=unit(aim-axis*np.dot(aim,axis))
        v=unit(v*.80+toward*.20)
    u=unit(np.cross(v,axis))
    ring=[];cols=[]
    for a in np.linspace(0,TAU,64,endpoint=False):
        cs,sn=math.cos(a),math.sin(a)
        scute=np.clip((sn-.39)*3,0,1)
        seam=.5+.5*math.cos(t*TAU*1.46+cs*.40)
        scale=r*(1-.019*scute*seam**9)
        ring.append(center+scale*(u*cs+v*sn))
        dorsal=.48+.28*math.sin(t*2.7+cs*3)+.13*math.sin(5*a+t)
        green=rgb("629733")+(rgb("b6ce48")-rgb("629733"))*dorsal
        neck = np.clip((t-10)*.37,0,1)
        ivory=(rgb("b7cb5e")+(rgb("ecdfa5")-rgb("b7cb5e"))*neck)*(1-.23*seam**9)
        cols.append(green+(ivory-green)*scute)
    rings.append(ring);pig.extend(cols)
m.loft(rings,"8fb642")
m.parts["Body"]["matte"][0][2][:,:3]=pig
m.joint("Head",(0,.66,-.123))
def head_tint(p,n):
    x,y,z=p.T
    base=blend(rgb("80a437"),rgb("bed148"),.55+.35*np.sin(z*5+x*2))
    wave=-.22+.11*np.sin(z*4)
    return blend(base,rgb("f0dda0"),np.clip((wave-y)*9,0,1))
oval(m,(.008,.715,-.187),(.149,.123,.176),"a5bd47",detail=56,paint=head_tint)
oval(m,(.008,.682,-.279),(.130,.063,.119),"c1cc68",detail=34)
for s in [-1,1]:
    eye=(.008+s*.100,.756,-.274)
    oval(m,eye,(.061,.057,.047),"a7bd45")
    eyes(m,(eye[0]+s*.010,eye[1],eye[2]-.022),(s*.61,.09,-.79),.049,.052,"b8cf50",slit=.43)
    oval(m,(.008+s*.045,.706,-.393),(.007,.005,.005),"626728",detail=10)
    lock(m,[(.008,.673,-.395,.002,.002),(.008+s*.059,.666,-.383,.004,.004),
            (.008+s*.111,.671,-.342,.003,.003),(.008+s*.134,.684,-.295,.001,.001)],"6a7338",sides=9)

def leaf(base,tip,bow,width,shade):
    # Thick, folded surfaces share a serrated rim. Both sides carry the veins.
    base,tip,bow=map(np.array,(base,tip,bow))
    d=tip-base; across=unit(np.cross(d,(0,0,-1)))
    def point(t,u,back=False):
        w=width*math.sin(math.pi*t)**.80*(1-.075*(round(t*24)%2))
        center=base+t*d+4*t*(1-t)*bow
        return center+across*w*u+np.array([0,0,1])*(.019 if back else -.015)*(1-abs(u))*math.sin(math.pi*t)
    rings=[]
    for t in np.linspace(.005,.995,29):
        ring=[point(t,u) for u in [-1,-.65,0,.65,1]]+[point(t,u,True) for u in [.65,0,-.65]]
        rings.append(ring)
    # Choose the winding from transport axis rather than leaf side.
    if np.dot(np.cross(rings[0][1]-rings[0][0],rings[1][0]-rings[0][0]),-across)<0:
        rings=[r[::-1] for r in rings]
    m.loft(rings,shade)
    vein=[]
    for t in np.linspace(.02,.94,14):
        r=.004*(1-t*.72)
        vein.append((*point(t,0),r,r))
    lock(m,vein,"c8d758",sides=7)
    for s in [-1,1]:
        for t in [.18,.32,.46,.60,.74]:
            lock(m,[(*point(t,0),.0025,.0025),(*point(t+.057,s*.40),.002,.002),
                    (*point(t+.115,s*.80),.0007,.0007)],"b6cc55",sides=6)
for s in [-1,1]:
    stem=(s*.036,.817,-.142)
    lock(m,[(s*.023,.803,-.136,.012,.011),(*stem,.012,.011),
            (s*.060,.875,-.129,.008,.008)],"7b9636",sides=12)
    leaf(stem,(s*(.213 if s<0 else .237),1.006 if s<0 else .997,-.103),
         (s*.006,.021,-.011),.064,"88af3a" if s<0 else "9abe42")
m.joint("Tail",(.399,.162,.178))
lock(m,[(.397,.161,.178,.020,.018),(.418,.216,.181,.014,.014),(.432,.259,.182,.009,.009)],"849d36")
leaf((.419,.218,.181),(.421,.392,.230),(.025,.011,-.011),.045,"9abe3f")
finish(m,"vipersprig")
