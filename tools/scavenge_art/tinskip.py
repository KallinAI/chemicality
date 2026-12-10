"""Tinskip's three nested tin carapace rings, ocular visor and six segmented jumping legs."""
import numpy as np
from faceted_scutes import PlateStudio, muzzle_paint
from sculpt import rgb

m=PlateStudio()
steel=("3b405d","616e8f","b3b6c4","d6a66b")
brass=("6c503d","ab8051","dbb681","f0c388")
m.oval((0,.294,.074),(.229,.130,.312),"454551")
for j in range(5):
    m.oval((0,.261,-.082+j*.077),(.223-.016*abs(j-2),.076,.047),"5c5259")

def carapace(t,a,offset=0):
    w=.284*(1-.22*((t-.50)*2)**2)
    return np.array([(w+offset)*np.sin(a),
                     .340+(.205+.050*np.sin(np.pi*t)+offset)*np.cos(a)-.035*t,
                     -.209+.600*t])

for j,(start,end) in enumerate([(.62,1.01),(.34,.78),(.02,.48)]):
    # Rim turns into a point above each leg and rolls back under the animal.
    rows=[]
    for v in np.linspace(0,1,16):
        row=[]
        for a in np.linspace(-1.94,1.94,39):
            t=start+(end-start)*v+v*.06*np.cos(2.6*a+j*.19)
            p=carapace(t,a)
            p[1]+=(.023+.019*np.sin(np.pi*v))*np.cos(a)
            p[0]+=np.sin(a)*(.016+.018*v)
            p[2]+=.020*np.cos(2*a)*v
            if j==0:
                p[1]-=.116*v**2*np.cos(a)
                p[0]*=1-.27*v**2
            row.append(p)
        rows.append(row)
    offset=len(m.parts["Body"]["alloy"])
    # A closed band has a dark underside seen through the overlapping seams.
    m.loft([row+[p-np.array([p[0]*.05,.012,0]) for p in reversed(row)] for row in rows],
           "7a849f",finish="alloy")
    for p,n,c,_,_ in m.parts["Body"]["alloy"][offset:]:
        x,y,z=p.T
        cloud=.44+.17*np.sin(31*x+16*z)*np.cos(17*y-7*z)+.13*np.sin(42*z-11*x)+.12*abs(n[:,1])
        c[:,:3]=rgb("393d5c")+(rgb("b5c1d4")-rgb("393d5c"))*np.clip(cloud,0,1)[:,None]
    for k in range(3,38,5):
        q=4+k%5
        tri=np.array([rows[q][k],rows[q+4][k+2],rows[q+3][k]])+.002*np.array([np.sin(k/38*np.pi-np.pi*.5),.7,.14])
        if np.dot(np.cross(tri[1]-tri[0],tri[2]-tri[0]),tri.mean(axis=0)-[0,.33,.05])<0:
            tri=tri[::-1]
        m.surface(tri,[(0,1,2)],["d5be97","a1accc","c1b2bf"][(k+j)%3],"alloy",flat=True)
    for row in [rows[-1],rows[1]]:
        line=[(*p,.008,.008) for p in row]
        m.stroke(line,"d7a365",finish="alloy",sides=8)
    for k in [0,8,20,31,38]:
        path=[(*row[k],.004,.004) for row in rows]
        m.stroke(path,"bf985f",finish="alloy",sides=7)
    for k in [4,12,26,35]:
        p=rows[8][k]
        m.oval(p+np.array([p[0]*.012,.003,0]),(.012,.009,.014),"e3c397","alloy",12)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.158,.031,.221]):
        m.joint("Leg"+side+str(j),(s*.158,.271,z))
        zshift=[-.073,-.019,.073][j]
        m.stroke([(s*.159,.280,z,.051,.054),(s*.238,.276,z+zshift*.25,.066,.068),
                  (s*.286,.204,z+zshift*.64,.047,.057),(s*.282,.142,z+zshift,.035,.036)],
                 "615c70",sides=12,bands=["695c64","8b8090","4c4956"])
        m.scute((s*.230,.287,z+zshift*.23),(s*.300,.180,z+zshift),.062,.027,
                (s*.77,.53,-.33),steel)
        m.oval((s*.288,.154,z+zshift),(.044,.041,.044),"b88a58","alloy",14)
        m.stroke([(s*.286,.159,z+zshift,.038,.047),(s*.306,.104,z+zshift-.012,.041,.041),
                  (s*.300,.061,z+zshift-.021,.024,.029),(s*.277,.021,z+zshift-.040,.002,.004)],
                 "706574",sides=10,bands=["59515d","928393","98774d"])
m.joint("Head",(0,.344,-.163))
m.form([(-.412,.247,.026,.021),(-.375,.271,.086,.052),(-.319,.305,.152,.098),
        (-.251,.344,.179,.150),(-.165,.364,.168,.155),(-.101,.351,.089,.111)],
       "675a69",paint=muzzle_paint("514557","8d7a81","d4a67c",-.33,.24))
m.scute((0,.305,-.367),(0,.539,-.134),.103,.041,(0,.80,-.51),steel)
for s in [-1,1]:
    m.iris((s*.126,.332,-.315),(s*.66,.20,-.72),.066,.059,pupil=False)
    m.scute((s*.035,.311,-.370),(s*.152,.444,-.207),.051,.030,(s*.53,.65,-.52),brass)
    m.scute((s*.068,.421,-.277),(s*.122,.583,-.147),.044,.035,(s*.46,.69,-.49),brass)
    m.scute((s*.127,.286,-.311),(s*.193,.356,-.167),.049,.021,(s*.87,.18,-.48),steel)
    m.ink([(s*.060,.325,-.370,.003),(s*.099,.370,-.342,.010),
           (s*.156,.388,-.273,.015),(s*.174,.372,-.240,.004)],
          (s*.65,.31,-.70),"dfb370","alloy")
    m.stroke([(s*.055,.257,-.355,.026,.034),(s*.068,.226,-.393,.024,.028),
              (s*.052,.204,-.411,.015,.017),(s*.040,.201,-.416,.003,.003)],"8a6e59",sides=12)
m.write("tinskip")
