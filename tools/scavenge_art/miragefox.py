"""The first-form mirage kit: a narrow face, broad pinnae and one opalescent brush."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from sculpt import Model, TAU, rgb
from woodland_shapes import oval, lock, blend, eyes, ears, cat_face, paw, finish

m=Model()
def lilac(p,n):
    x,y,z=p.T
    iris=.5+.28*np.sin(z*4+x*3)+.19*y
    base=blend(rgb("9863a6"),rgb("d68bcc"),iris)
    return blend(base,rgb("f6cfe2"),np.clip((-.48-y)*2,0,1))
oval(m,(0,.345,.047),(.165,.222,.264),"ba7fbd",detail=48,paint=lilac)
for s in [-1,1]:
    for rear in [0,1]:
        x=s*(.119 if rear else .087);z=.177 if rear else -.147
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.315,z))
        lock(m,[(x,.345,z,.076,.083),(x,.260,z-.022*rear,.087 if rear else .061,.067),
                (x,.171,z+.040*rear,.048,.042),(x,.068,z+.017*rear,.028,.039)],
             "c185c6",bands=["bf80c1","b776b8","9f66ac"])
        paw(m,x,.042,z-.025,.051,.070,"b97bbd","bb85c5")
m.group="Body"
# Luminous silk collar drapes beneath the muzzle in pearly overlapping petals.
for j in range(15):
    a=TAU*j/15;dx,dz=math.cos(a),math.sin(a)
    y=.469+.014*math.cos(3*a)
    lock(m,[(.091*dx,y+.016,-.105+.082*dz,.034,.038),
            (.136*dx,y-.026,-.105+.108*dz,.044,.050),
            (.146*dx,y-.068,-.102+.127*dz,.033,.036),
            (.164*dx,y-.115-.035*max(0,-dz),-.097+.142*dz,.002,.003)],
         "f5d3e0" if j%3 else "e8bad4")
m.joint("Head",(0,.432,-.134))
oval(m,(0,.550,-.192),(.186,.174,.151),"c17ac5",detail=48,paint=lilac)
for s in [-1,1]:
    ears(m,s,(.104,.634,-.145),.296,.078,"ac66b5","f4c4da","895497")
    eyes(m,(s*.093,.557,-.313),(s*.39,.04,-.92),.061,.049,"df5099",slit=.70)
    for j in range(2):
        lock(m,[(s*.110,.528+j*.032,-.228,.040,.047),(s*.165,.523+j*.030,-.219,.047,.036),
                (s*.222,.509+j*.041,-.159,.002,.003)],"c682c8" if j else "e1a7cf")
for j in range(3):
    oval(m,((j-1)*.030,.648+.018*(j%2),-.310+.010*(j%2)),
         (.008,.013,.006),"efd6e3","signal",12)
cat_face(m,.055,.507,-.317,"683355","eac0dc")
m.joint("Tail",(0,.316,.222))
path=[(.005,.301,.212,.053,.058),(.055,.282,.351,.089,.091),(.149,.305,.442,.124,.116),
      (.210,.371,.499,.148,.143),(.245,.467,.517,.153,.143),(.232,.576,.517,.131,.123),
      (.183,.651,.492,.098,.090),(.124,.699,.467,.065,.061),(.093,.754,.454,.036,.033),
      (.102,.802,.460,.012,.010),(.124,.827,.470,.002,.002)]
curve=PchipInterpolator(np.arange(len(path)),np.array(path),axis=0)
lock(m,curve(np.linspace(0,10,56)),"ce89cf",sides=48)
for pts,normals,colors,_,_ in m.parts["Tail"]["matte"]:
    x,y,z=(pts+m.joints["Tail"]).T
    pearl=np.clip((y-.36)*2+.22*np.sin(11*y-14*z+5*x),0,1)
    colors[:,:3]=blend(rgb("a971c1"),rgb("f7cbdf"),pearl)
# Pale refractive flecks spiral on the outer flanks of the tail.
for i in range(22):
    a=2.399963*i
    t=2.1 + (i%10)*.50
    x,y,z,w,d=curve(t)
    tangent=curve.derivative()(t)[:3];tangent/=np.linalg.norm(tangent)
    u=np.array([1.,0,0]);u-=tangent*np.dot(tangent,u);u/=np.linalg.norm(u)
    v=np.cross(tangent,u)
    at=np.array([x,y,z])+u*w*.997*math.cos(a)+v*d*.997*math.sin(a)
    r=.005+.003*(i%3)
    oval(m,at,(r,r*1.36,r),"f6d8eb","signal",10)
finish(m,"miragefox")
