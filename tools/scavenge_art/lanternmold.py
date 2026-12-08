"""A squat violet toad carrying shelves of luminous, deeply gilled fungi."""
import math
import numpy as np
from sculpt import TAU, rgb
from terrestrial_studio import Studio
from woodland_shapes import eyes, finish
from porcelain import MaskSurface

m=Studio()


def pebbled(points,normals):
    x,y,z=points.T
    grain=.5+.27*np.sin(x*79+z*35)*np.cos(y*65-x*27)+.12*np.cos(z*32-y*20)
    mix=np.clip(grain+.30*normals[:,1],0,1)[:,None]
    return rgb("55445a")+(rgb("a4919c")-rgb("55445a"))*mix


m.form([(-.30,.255,.105,.099),(-.19,.250,.228,.167),(.025,.23,.269,.183),
        (.187,.228,.217,.172),(.304,.180,.141,.101),(.357,.172,.032,.036)],"887384",paint=pebbled)
for s,side in [(-1,"L"),(1,"R")]:
    for hind in [0,1]:
        z=.15 if hind else -.15
        x=s*(.162 if hind else .172)
        m.joint("Leg"+side+str(hind),(x,.23,z))
        if hind:
            m.oval((s*.212,.159,.133),(.124,.118,.151),"7a667c")
        m.stroke([(x,.236,z,.081,.084),(s*.232,.166,z-.025,.070,.074),
                  (s*.276,.115,z+(.082 if hind else -.004),.045,.048),
                  (s*.258,.065,z+(.106 if hind else -.072),.030,.039)],"796879")
        footz=z+(.10 if hind else -.07)
        for k in [-1,0,1]:
            end=(s*(.293+.050*k),.023,footz-.094+.031*abs(k))
            m.stroke([(s*.255,.068,footz,.018,.020),(s*(.270+.027*k),.036,footz-.043,.014,.015),
                      (*end,.007,.009)],"af96a5",sides=10)
            m.oval(end,(.018,.013,.022),"d7bfbe",detail=14)

m.joint("Head",(0,.277,-.169))
head=[(-.432,.234,.033,.028),(-.405,.263,.142,.087),(-.357,.296,.200,.122),
      (-.282,.307,.225,.145),(-.204,.301,.206,.132),(-.131,.297,.120,.087)]
m.form(head,"958793",paint=pebbled)
skin=MaskSurface(head)
for s in [-1,1]:
    # Hooded eyes sit on separate raised orbital mounds, with a real upper lid.
    p=np.array([s*.129,.384,-.335]); n=np.array([s*.37,.19,-.91])
    m.oval(p,(.066,.051,.062),"786875")
    eyes(m,p+n*.047,n,.047,.034,"ded448",pupil="353128",sclera="726946",slit=.69)
    m.stroke([(s*.088,.413,-.376,.008,.009),(s*.119,.436,-.370,.018,.014),
              (s*.150,.433,-.355,.018,.016),(s*.174,.415,-.326,.007,.010)],"8b7989")
    m.oval((s*.054,.320,-.403),(.013,.009,.009),"554550")
    for j in range(4):
        p=skin.point(s,-.371+.044*j,1.58,.009)
        m.oval(p,(.016,.010,.011),"a899a5",detail=13)
    for depth,col,r in [(0,"493b47",.010),(-.012,"b8a5ad",.008)]:
        path=[(s*.012,.258+depth,-.427,.006,.005),(s*.076,.264+depth,-.422,r,r),
              (s*.147,.267+depth,-.392,r,r),(s*.195,.278+depth,-.350,r,r),
              (s*.215,.302+depth,-.296,.003,.004)]
        m.stroke(path,col)
# Low transverse furrows make the throat pouch read between the forelimbs.
for j in range(3):
    y=.223-j*.025; z=-.394+j*.017
    m.stroke([(-.127,y+.008,z+.021,.003,.003),(-.071,y,z,.008,.007),
              (0,y-.003,z-.008,.010,.008),(.071,y,z,.008,.007),
              (.127,y+.008,z+.021,.003,.003)],"b6a0ab",sides=9)

m.group="Body"
def fungus(base,r,stem,phase):
    x,y,z=base
    crown=np.array([x+.014*math.sin(phase),y+stem,z+.018*math.cos(phase)])
    m.stroke([(*base,r*.35,r*.30),(x,y+stem*.4,z,r*.22,r*.21),
              (*crown,r*.34,r*.32)],"b7a156",sides=18,bands=["79783f","d7bd58"])
    rings=[]
    profile=[(.14,.012),(.44,.015),(.77,.026),(1,.099),(.99,.171),(.78,.288),(.44,.423),(.08,.47)]
    for ratio,h in profile:
        ring=[]
        for a in -np.arange(52)*TAU/52:
            w=r*ratio*(1+.068*math.cos(5*a+phase)+.043*math.cos(3*a-phase))
            ring.append(crown+(w*math.cos(a),r*h+ratio*r*.076*math.cos(4*a+phase),w*.86*math.sin(a)))
        rings.append(ring)
    pieces=m.parts[m.group]["matte"]
    offset=len(pieces)
    m.loft(rings,"715877",bands=["8d793e","c3ae5b","9f894c","d7b27f","876a85","745876","8b708a"])
    for vertices,_,color,_,_ in pieces[offset:]:
        local=(vertices+m.joints[m.group]-crown)/r
        u,v,w=local.T
        above=np.clip((v-.12)*5,0,1)
        fleck=np.sin(54*u+31*w)*np.cos(39*w-23*u)+.34*np.cos(u*71)
        warm=np.clip((fleck-.32)*1.7,0,1)*above
        color[:,:3]+=(rgb("b7a69b")-color[:,:3])*(.47*warm[:,None])
    for a in np.linspace(0,TAU,28,endpoint=False):
        path=[]
        for ratio,h in [(.21,.003),(.45,-.010),(.72,.003),(.94,.072)]:
            w=r*ratio*(1+.068*math.cos(5*a+phase)+.043*math.cos(3*a-phase))
            at=crown+(w*math.cos(a),r*(h+.076*ratio*math.cos(4*a+phase)),w*.86*math.sin(a))
            path.append((*at,r*.018,r*.026))
        m.stroke(path,"ebd075",sides=5)
    for a in [.32,2.41,4.55]:
        p=(x+.181*r*math.cos(a),y+stem*.43,z+.181*r*math.sin(a))
        m.oval(p,(r*.11,r*.17,r*.12),"d6c345","signal",detail=12)

# Moss and fertile spore sacs cluster on the damp flanks beneath the shelves.
for s in [-1,1]:
    for j in range(18):
        z=-.118+.016*j
        y=.257+.052*math.sin(j*2.31+.5*s)
        x=.235-.025*abs((z-.05)/.19)+.008*math.sin(j*.83)
        m.oval((s*x,y,z),(.021,.018,.027),"72734b",detail=12)
        q=.008+.004*(.5+.5*math.cos(j*2.7))
        m.oval((s*(x+.013),y+.008,z),(q,q*.92,q),"aa9a4c",detail=10)
        if j%4==1:
            m.oval((s*(x+.017),y+.016,z-.003),(.012,.011,.010),"e4d64b","signal",detail=12)
for x,y,z,r,h,ph in [(-.205,.298,-.026,.128,.051,1),(.210,.298,.008,.139,.061,2),
                        (-.183,.302,.176,.137,.073,4),(.151,.335,.206,.151,.082,5),
                        (.045,.359,-.060,.115,.080,3),(-.041,.349,.183,.115,.094,7)]:
    fungus((x,y,z),r,h,ph)
m.joint("Cap",(-.041,.378,.069))
fungus((-.041,.374,.069),.230,.155,.92)
finish(m,"lanternmold")
