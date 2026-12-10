"""Signalspindle huddles beneath a fan of rosy opal spines, with small ivory paws and a lilac mask."""
import numpy as np
from sculpt import rgb, unit
from faceted_scutes import PlateStudio, muzzle_paint
from woodland_shapes import paw

m=PlateStudio()
# Each broad spine is a curved cabochon cut to a lance. Colored lamellae
# within the facets carry around the rump so the opalescence survives a turn.
def opal(root,tip,w,normal,j):
    violet=("804c99","af76c7","edb9dc","f1bea7")
    lilac=("8059ab","bc8bd4","f6c9dd","e8bebf")
    start=len(m.parts[m.group]["lens"])
    m.scute(root,tip,w,.030,normal,violet if j%3 else lilac,finish="lens",sweep=.007*np.sin(j))
    pieces=m.parts[m.group]["lens"][start:]
    for p,n,c,_,_ in pieces:
        x,y,z=(p+m.joints[m.group]).T
        glaze=np.sin(37*x+34*y-17*z+j*.69)*np.cos(31*z-23*x+j)
        shine=np.clip((glaze-.15)*1.85,0,.93)[:,None]
        c[:,:3]+=(rgb(["f4d599","8cdef1","f2b8d4"][j%3])-c[:,:3])*shine
    # Anhedral inclusions show up as discrete gem faces, including from behind.
    rings=pieces[0][0].reshape(-1,10,3)+m.joints[m.group]
    u=unit(normal)
    for idx in [2,3,4]:
        facet=np.array([rings[idx,1],rings[idx,3],rings[idx+1,2]])+u*.0018
        if np.dot(np.cross(facet[1]-facet[0],facet[2]-facet[0]),u)<0:
            facet=facet[::-1]
        m.surface(facet,[(0,1,2)],["e7be94","a3d3e4","f1d6e5"][(j+idx)%3],"lens",flat=True)
    line=[(*(r[0]+u*.001),.0026,.0026) for r in rings]
    m.stroke(line,"d7a7c6",finish="lens",sides=6)

m.oval((0,.280,.051),(.228,.210,.278),"b489b7")
for row,t in enumerate([1.29,.92,.52,.12,-.28,-.68]):
    for j in range(-3,4):
        a=j*.53+.055*(row%2)
        n=np.array([np.sin(a)*np.cos(t),np.cos(a)*np.cos(t),np.sin(t)])
        base=np.array([.232*n[0],.284+.215*n[1],.037+.279*n[2]])
        # Risers on either cheek stand tall and curve toward the shoulders.
        tt=min(1.57,t+.53)
        end=np.array([.258*np.sin(a)*np.cos(tt),.295+.252*np.cos(a)*np.cos(tt),
                      .040+.299*np.sin(tt)])+n*(.055-.006*abs(j))
        opal(base,end,.090-.007*abs(j),n,j+row*7)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.142,.115]):
        x=s*.137
        m.joint("Leg"+side+str(j),(x,.184,z))
        m.stroke([(x,.196,z,.062,.070),(x+s*.014,.130,z+.008,.061,.068),
                  (x+s*.021,.063,z-.019,.046,.049)],"ae81ab",sides=18)
        paw(m,x+s*.020,.050,z-.037,.050,.072,"cea4c0","ebc4d0")
m.joint("Head",(0,.292,-.150))
m.form([(-.386,.240,.031,.018),(-.357,.248,.081,.043),(-.313,.276,.140,.081),
        (-.239,.326,.190,.134),(-.165,.340,.175,.142),(-.119,.321,.103,.101)],
       "d3adc8",paint=muzzle_paint("aa72a7","e4bdd2","f4d6d7",-.310,.244))
for s in [-1,1]:
    m.eye((s*.131,.306,-.317),(s*.64,.11,-.76),.061,.049,"45b9e0","7e4f84",pupil="505086")
    m.ink([(s*.072,.321,-.348,.003),(s*.109,.355,-.319,.011),(s*.153,.358,-.283,.009),
           (s*.168,.351,-.258,.002)],(s*.60,.40,-.70),"9b638e")
    for j in range(3):
        root=(s*(.014+.041*j),.318+.016*j,-.329+.018*j)
        tip=(s*(.045+.059*j),.526-.031*j,-.140+.011*j)
        opal(root,tip,.056,(s*(.28+.19*j),.77,-.49),j+11)
    opal((s*.122,.283,-.300),(s*.208,.335,-.168),.044,(s*.82,.12,-.52),4)
    m.ink([(s*.029,.255,-.371,.003),(s*.043,.260,-.367,.007),(s*.052,.261,-.360,.002)],
          (s*.26,.27,-.93),"764b6c")
    m.ink([(0,.223,-.370,.002),(s*.047,.225,-.357,.003),(s*.088,.236,-.330,.002)],
          (s*.32,-.34,-.87),"a2718e")
m.write("signalspindle")
