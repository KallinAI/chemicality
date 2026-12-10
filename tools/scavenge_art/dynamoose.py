"""A low, broad-shouldered armored beast with cobalt plates, copper hocks and gold horns."""
import math
import numpy as np
from faceted_scutes import PlateStudio
from porcelain import MaskSurface
from opal import mask_plate
from sculpt import rgb
from woodland_shapes import finish

m=PlateStudio()
blue=("283953","3d69a8","9fc1ea","cba770")
copper=("754952","b6775d","e3ad82","c99a69")
gold=("76524c","b48553","e4bd88","c29158")

def fur(p,n):
    x,y,z=p.T
    value=np.clip(.5+.25*np.cos(34*y+28*z-10*abs(x))+.18*n[:,1],0,1)
    return rgb("867674")+(rgb("d1b8a7")-rgb("867674"))*value[:,None]

m.form([(-.271,.357,.083,.112),(-.183,.377,.175,.170),(-.035,.385,.206,.177),
        (.126,.338,.173,.149),(.240,.331,.192,.154),(.341,.321,.128,.120),(.392,.315,.052,.056)],"947d71",paint=fur)
for s in [-1,1]:
    for row,a in enumerate([.37,.96,1.38]):
        for j in range(4):
            z=-.18+.121*j; sag=-.046*max(0,z*5)
            base=(s*(.171*math.sin(a)),.369+sag+.151*math.cos(a),z)
            tip=(base[0]+s*(.034+.010*row),base[1]-.034-.013*row,base[2]+.158)
            m.scute(base,tip,.074,.041,(s*math.sin(a),math.cos(a),0),blue)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.177,.211]):
        x=s*(.144+.010*j)
        m.joint("Leg"+side+str(j),(x,.336,z))
        m.stroke([(x,.371,z,.091,.092),(x+s*.026,.274,z-.035*j,.083,.084),
                  (x+s*.029,.203,z-.047*j,.068,.071),(x+s*.046,.134,z+.048*j,.050,.057),
                  (x+s*.042,.068,z+.026*j-.018,.057,.063)],"8d7780",sides=18)
        for k in range(2):
            side_tip=(x+s*.089,.186-.070*k,z-.034)
            m.scute((x+s*.056,.320-.078*k,z+.028),side_tip,
                    .068,.031,(s,.22,.15),copper if k==0 else blue)
            m.scute((x+s*.055,.315-.088*k,z),(x+s*.070,.212-.081*k,z-.039),
                    .065-.006*k,.025,(s,.29,-.32),copper if k==0 else blue)
        # Broken copper laminae run over the outward face of each hock.
        for k in range(3):
            u=(k-1)*.034
            m.scute((x+s*.084,.306-.025*abs(k-1),z+u),
                    (x+s*(.103-.007*abs(k-1)),.237-.024*abs(k-1),z+u-.020),
                    .031,.018,(s,.30,-.14),copper)
        foot=x+s*.042
        m.oval((foot,.065,z-.045),(.073,.051,.094),"695870")
        for toe in [-1,0,1]:
            u=foot+toe*.044
            m.stroke([(u,.077,z-.084,.032,.033),(u,.064,z-.119,.030,.034),
                      (u,.043,z-.144,.020,.020),(u,.027,z-.146,.005,.006)],
                     "d7ab71",finish="alloy",sides=12)
m.group="Body"
for j in range(9):
    a=(j-4)*.36
    x,z=math.sin(a),-math.cos(a)
    m.scute((.152*x,.448,-.113+.166*z),(.166*x,.294+.022*abs(x),-.101+.172*z),
            .050,.028,(x,.25,z),("856f74","bc9c98","d6bfb3","bfa697"),finish="matte")
m.joint("Tail",(0,.325,.300))
m.stroke([(0,.325,.302,.055,.056),(0,.327,.377,.051,.048),(.017,.313,.429,.036,.032),
          (.030,.296,.467,.006,.007)],"9e8276",bands=["84727c","b58e73","ddae75"])
m.joint("Head",(0,.417,-.166))
sections=[(-.481,.383,.031,.030),(-.445,.396,.081,.059),(-.366,.426,.130,.085),
          (-.288,.468,.157,.117),(-.204,.477,.173,.131),(-.114,.459,.119,.108),(-.082,.443,.052,.052)]
def mask_color(p,n):
    z=p[:,2]; y=p[:,1]
    dark=rgb("57576c")+(rgb("89798a")-rgb("57576c"))*(.46+.26*np.cos(31*z-19*y))[:,None]
    chin=np.clip((.423-y)*7+(-z-.364)*6,0,1)
    return dark+(rgb("c5aaa0")-dark)*chin[:,None]
m.form(sections,"8c8090",paint=mask_color)
face=MaskSurface(sections)
for s in [-1,1]:
    m.eye((s*.116,.461,-.338),(s*.73,.16,-.67),.047,.034,"229db3","594755")
    mask_plate(m,face,s,(-.437,-.183),(.24,.65),.34,.032,("3e6087","638eb4","c29a68"))
    mask_plate(m,face,s,(-.380,-.163),(.92,1.10),.20,.027,("386e98","7eabca","d6ad76"))
    mask_plate(m,face,s,(-.363,-.160),(1.79,1.56),.19,.021,("4b4d64","8b8196","ba9678"))
    m.ear((s*.123,.500,-.195),(s*.253,.587,-.113),.061,"b48a6c","965f56",outward=(s*.30,.19,-1))
    for j in range(3):
        a=.38+.38*j
        m.scute(face.point(s,-.355,a,.008),face.point(s,-.181,a+.07,.021)+[s*.012,.039,.029],
                .055,.033,(s*math.sin(a),math.cos(a),-.31),blue)
    horn=(s*.084,.563,-.219)
    m.stroke([(*horn,.058,.053),(s*.107,.623,-.209,.055,.047),
              (s*.131,.672,-.175,.043,.039),(s*.165,.709,-.128,.029,.028),
              (s*.196,.727,-.072,.013,.015),(s*.206,.731,-.035,.002,.003)],
             "d6aa73",sides=13,finish="alloy",bands=["8b6455","be9165","d2a675","d8ad7d","edc899"])
    face.ridge(m,s,[(-.460,.85,.003,.003),(-.451,.91,.009,.010),(-.442,.95,.006,.004)],"493b45")
    face.ridge(m,s,[(-.454,1.83,.003,.002),(-.425,1.94,.005,.005),(-.381,1.87,.005,.003)],"60494f")
finish(m,"dynamoose")
