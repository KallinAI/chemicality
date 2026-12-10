"""A six-footed crystal pillbug whose jagged overlapping plates grow from a low, pointed brow."""
import math
from sculpt import Model
from woodland_shapes import oval, eyes, finish
from veined_scutes import scute

m=Model()
skin,slate,opal,gold="393448","46557f","a7a4d7","e1b775"
oval(m,(0,.268,.057),(.223,.174,.333),skin)
for j in range(5):
    oval(m,(0,.215,-.144+j*.100),(.221,.105,.065),"514960")
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.150,.054,.246]):
        x=s*(.164-.014*abs(j-1)); drift=(j-1)*.062
        m.joint("Leg"+side+str(j),(x,.259,z))
        m.sweep([(x,.266,z,.066,.058),(s*.229,.270,z+drift*.35,.075,.068),
                 (s*.266,.213,z+drift*.65,.059,.058),(s*.260,.162,z+drift,.043,.048)],skin)
        scute(m,(s*.205,.276,z+drift*.30),(s*.280,.135,z+drift),.073,
              (s*.72,.58,-.41),slate,opal,gold,seed=j)
        scute(m,(s*.280,.191,z+drift+.008),(s*.285,.065,z+drift-.057),.048,
              (s*.76,.22,-.68),"574f6e","9290b0",gold,arch=.34,seed=3+j)
        m.sweep([(s*.260,.178,z+drift,.052,.053),(s*.286,.124,z+drift-.020,.056,.055),
                 (s*.282,.064,z+drift-.052,.035,.041),(s*.262,.018,z+drift-.074,.003,.005)],
                "7e758f",finish="alloy",sides=10,bands=["665d76","9589a1","625565"])
m.group="Body"
# Three shingled courses at different angles wrap both sides and taper aft.
for row,a in enumerate([1.27,.83,.36]):
    for s in [-1,1]:
        for j in reversed(range(4)):
            z=-.195+j*.129+.017*row
            radius=1-.23*abs(j-1.7)
            x=.203*math.sin(a)*radius
            y=.297+.164*math.cos(a)*radius
            end_radius=radius*(.76 if j==3 else 1.12)
            scute(m,(s*x,y,z),(s*.232*math.sin(a+.11)*end_radius,
                  .288+.20*math.cos(a+.27)*end_radius-(.065 if j==3 else .005),z+.210),
                  .090+.009*row,(s*math.sin(a),math.cos(a),-.05),slate,opal,gold,
                  depth=.35,arch=.47,seed=2*j+row)
m.joint("Head",(0,.291,-.197))
m.sweep([(0,.300,-.141,.160,.107),(0,.296,-.233,.193,.117),
         (0,.257,-.328,.167,.090),(0,.224,-.401,.083,.050),(0,.219,-.422,.019,.026)],skin,sides=28)
for s in [-1,1]:
    oval(m,(s*.130,.282,-.333),(.061,.040,.041),"aa8357","alloy")
    scute(m,(s*.135,.287,-.291),(s*.122,.246,-.384),.040,(s*.67,.02,-.72),
          "524a65","827d9d",gold,seed=3)
    eyes(m,(s*.151,.289,-.352),(s*.75,.19,-.64),.053,.038,"31bde4",sclera="ae855b")
    scute(m,(s*.054,.401,-.187),(s*.141,.309,-.368),.088,(s*.52,.78,-.4),
          slate,opal,gold,seed=5)
    m.sweep([(s*.074,.226,-.361,.033,.039),(s*.083,.192,-.403,.029,.033),
             (s*.067,.163,-.422,.018,.022),(s*.050,.153,-.418,.003,.004)],"5c485e")
for s in [-1,1]:
    oval(m,(s*.045,.238,-.402),(.013,.009,.008),"2c2731")
scute(m,(0,.422,-.130),(0,.269,-.417),.080,(0,1,-.25),slate,"b7b3d7",gold,depth=.48)
finish(m,"zirconback")
