"""Blueplume's rounded, owl-like first form with sapphire coverts and a snowy facial disc."""
import numpy as np
from faceted_scutes import PlateStudio
from sculpt import rgb

m=PlateStudio()
down=("625b69","b5a49a","ead9c2","b99a7c")
slate=("3d3b51","67728c","a4acce","b48964")
blue=("263754","456f9e","3db7db","ab9171")
pale=("746d75","b5b2b4","e5dccb","b8a990")
def breast_pigment(p,n):
    chest = np.clip(-n[:,2]*.81+.19,0,1)
    mottling = .85+.15*np.cos(51*p[:,1]+37*abs(p[:,0]))
    return rgb("56546b")+(rgb("ccc0aa")-rgb("56546b"))*(chest*mottling)[:,None]


m.form([(-.213,.310,.065,.103),(-.143,.311,.171,.178),(.006,.330,.223,.240),
        (.142,.335,.199,.210),(.241,.333,.110,.143),(.281,.320,.045,.053)],"77717d",paint=breast_pigment)
# A broad downy vest tapers between the feet; the blue flight feathers sit low.
for row in range(4):
    for j in range(-3,4):
        a=j*.39+(.12 if row%2 else 0)
        n=np.array([np.sin(a),.0,-np.cos(a)])
        radius=[.155,.185,.20,.161][row]
        root=np.array([radius*np.sin(a),.491-.072*row,-radius*np.cos(a)-.011])
        m.scute(root,root+[.027*np.sin(a),-.104,.010*row-.026*np.cos(a)],
                .046,.025,n,down,finish="matte")
for row in range(3):
    for k in range(-2,3):
        x=k*.053
        m.scute((x,.468-.065*row,.182+.021*row),(x*1.2,.354-.063*row,.264+.011*row),
                .049,.021,(k*.22,.23,1),slate,finish="matte")
m.joint("Tail",(0,.290,.174))
for j in range(-2,3):
    m.scute((j*.039,.302,.161),(j*.052,.201+.013*abs(j),.388-.022*abs(j)),
            .048,.021,(0,1,.05),slate)
for s,side in [(-1,"L"),(1,"R")]:
    m.joint("Wing"+side,(s*.166,.419,.005))
    m.oval((s*.175,.343,.087),(.073,.124,.147),"485264",detail=22)
    for j in range(4):
        m.scute((s*.175,.373+.012*j,-.030+.052*j),(s*(.232+.015*j),.158+.012*j,.112+.067*j),
                .056,.026,(s,.28,0),slate)
    for j in range(4):
        m.scute((s*.184,.426+.010*j,-.055+.051*j),(s*(.258+.006*j),.269+.015*j,.025+.061*j),
                .060,.028,(s,.33,-.13),blue)
    for j in range(3):
        m.scute((s*.154,.456+.008*j,-.042+.047*j),(s*.244,.368+.007*j,.022+.066*j),
                .051,.022,(s,.5,-.10),slate)
    m.joint("Leg"+side+"0",(s*.089,.135,.010))
    m.oval((s*.088,.109,.003),(.046,.047,.047),"90828a")
    m.stroke([(s*.086,.103,.005,.028,.028),(s*.094,.069,-.005,.023,.021)],"bb894d")
    for j in [-1,0,1,2]:
        x=s*(.094+(.044*j if j!=2 else 0))
        z=-.093+.018*abs(j) if j!=2 else .068
        m.stroke([(s*.094,.065,-.005,.026,.024),(x,.061,z*.65,.023,.021),
                  (x,.047,z,.017,.016),(x+s*.004,.028,z*1.18,.004,.004)],"cb964f",sides=13)
m.joint("Head",(0,.431,-.031))
m.form([(-.261,.502,.069,.059),(-.210,.536,.145,.112),(-.110,.558,.202,.169),
        (.006,.566,.200,.162),(.115,.548,.151,.128),(.155,.531,.069,.074)],"777785")
for s in [-1,1]:
    for j in range(5):
        angle=(j-2)*.54
        x=s*(.109+.048*np.sin(angle))
        y=.548+.058*np.cos(angle)
        m.scute((x,y,-.223),(x+s*(.050+.028*np.sin(angle)),y+.045*np.cos(angle),-.172+.028*np.sin(angle)),
                .028,.019,(s*.5,.1,-.85),pale,finish="matte")
    for j in range(3):
        m.scute((s*.129,.559-.025*j,-.191),(s*(.201-.007*j),.537-.036*j,-.066+.025*j),
                .043,.024,(s,.0,-.50),pale,finish="matte")
    m.iris((s*.126,.559,-.216),(s*.49,.04,-.87),.071,.074)
    for j in range(3):
        m.scute((s*(.040+.046*j),.659-.014*j,-.160+.020*j),
                (s*(.065+.048*j),.733-.031*j,.034+.051*j),.048,.027,(s*.36,.81,-.42),slate)
    m.scute((s*.037,.606,-.240),(s*.148,.641,-.180),.029,.017,(s*.45,.62,-.65),pale,finish="matte")
m.scute((0,.668,-.146),(0,.753,.093),.053,.029,(0,.90,-.44),slate)
m.stroke([(0,.506,-.214,.067,.037),(0,.499,-.278,.063,.034),(0,.496,-.325,.033,.017),
          (0,.500,-.343,.004,.004)],"8f6330",finish="alloy",sides=20)
m.stroke([(0,.535,-.211,.071,.044),(0,.538,-.264,.080,.039),(0,.525,-.318,.051,.023),
          (0,.505,-.352,.007,.006)],"e0aa55",finish="alloy",sides=20)
for s in [-1,1]:
    m.oval((s*.045,.557,-.283),(.009,.007,.006),"57402e")
for k in range(-2,3):
    m.scute((k*.050,.657-.010*abs(k),.092),(k*.066,.517-.012*abs(k),.157),
            .048,.024,(k*.25,.34,1),slate,finish="matte")
for s in [-1,1]:
    m.scute((s*.097,.604,-.218),(s*.184,.620,-.148),.028,.013,(s*.49,.29,-.82),pale,finish="matte")
    m.scute((s*.097,.504,-.215),(s*.187,.503,-.145),.031,.014,(s*.49,-.13,-.82),pale,finish="matte")
m.write("blueplume")
