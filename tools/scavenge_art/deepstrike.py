"""A striped excavating badger crouched beneath broad bronze scutes, with shovel forefeet."""
import math
import numpy as np
from faceted_scutes import PlateStudio
from porcelain import MaskSurface
from sculpt import rgb,unit
from woodland_shapes import finish

m=PlateStudio()
bronze=("513c46","936550","c2937b","dbad81")
iron=("3d4051","68697e","b6afbd","c09371")
ruff=("7a665f","b39a82","e2c9a4","c7ac8d")
dark=("3e3d4b","5c5765","847786","797181")
trunk=[(-.29,.303,.105,.100),(-.203,.343,.213,.161),(-.035,.364,.251,.197),(.134,.359,.234,.185),
       (.274,.309,.193,.141),(.362,.283,.115,.102),(.401,.263,.046,.052)]
m.form(trunk,"574f60")
hide=MaskSurface(trunk)
for s in [-1,1]:
    for row in range(4):
        a=.14+row*.40
        for j in range(4):
            z=-.205+j*.138
            p=hide.point(s,z,a,.005)
            q=p+[s*.056,-.040-.016*row,.187-.014*(j==3)]
            m.scute(p,q,.104-.009*row,.044,(s*math.sin(a),math.cos(a),.13),bronze)
    for j in range(6):
        z=-.230+j*.087;p=hide.point(s,z,1.53,.004)
        m.scute(p,p+[s*.036,-.097,.067],.052,.018,(s,.12,0),ruff if j%3 else dark,finish="matte")
# Lower rows wrap toward the rump, where the broad ventral hide is exposed.
for j in range(9):
    a=(j-4)*.29
    n=np.array([math.sin(a),.14,math.cos(a)])
    p=np.array([math.sin(a)*.184,.324+.017*math.cos(2*a),.233+.115*math.cos(a)])
    m.scute(p,p+n*.063+[0,-.094,.006],.046,.021,n,ruff if j%3==1 else dark,finish="matte")
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.158,.235]):
        x=s*(.172-.018*j);m.joint("Leg"+side+str(j),(x,.273,z))
        m.stroke([(x,.305,z,.084,.088),(x+s*.053,.233,z-.020,.093,.098),
                  (x+s*.091,.138,z-.036,.070,.075),(x+s*.096,.083,z-.061,.068,.076)],"565361",sides=18)
        m.scute((x+s*.028,.296,z+.010),(x+s*.078,.180,z-.043),.068,.022,(s,.35,-.3),ruff,finish="matte")
        for k in [-1,0,1]:
            u=x+s*.091+.061*k; length=.208-.084*j-.023*abs(k)
            m.hull([(u,.132,z-.040,.041,.042),(u+.006*k,.113,z-.077,.047,.046),
                    (u+.023*k,.066,z-length*.79,.031,.033),(u+.037*k,.016,z-length,.003,.004)],
                   "8f8392",finish="alloy",bands=["696372","a7969b","c6afb0"])
m.joint("Head",(0,.323,-.196))
skull=[(-.508,.307,.025,.022),(-.469,.318,.065,.039),(-.400,.338,.108,.058),
       (-.322,.366,.143,.093),(-.228,.367,.153,.105),(-.148,.348,.098,.075)]
def stripes(p,n):
    x,y,z=p.T
    side=np.abs(x)
    band=np.exp(-((y-(.393+.22*(z+.32)-.37*side))/.026)**2)
    color=rgb("cebba5")+(rgb("4b4857")-rgb("cebba5"))*band[:,None]
    return color*(.85+.13*np.cos(z*48+x*12)[:,None])
m.form(skull,"c3ab96",paint=stripes)
for s in [-1,1]:
    m.eye((s*.103,.370,-.377),(s*.73,.18,-.66),.030,.022,"b69867","493e40")
    for j in range(3):
        p=np.array([s*(.089+.021*j),.399-.029*j,-.330+.020*j])
        m.scute(p,p+[s*.055,.002-.008*j,.136],.038,.018,(s,.40,-.39),ruff if j!=1 else dark,finish="matte")
    m.ear((s*.109,.406,-.215),(s*.169,.445,-.145),.031,"837066","63505d")
    m.ink([(s*.027,.304,-.475,.002),(s*.072,.304,-.447,.004),(s*.104,.316,-.395,.002)],
          (s*.50,-.13,-.82),"62505a")
m.oval((0,.319,-.496),(.037,.021,.023),"5f4f51","lens",18)
finish(m,"deepstrike")
