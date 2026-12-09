"""A squat rock crab. Rough hematite slabs overhang two indigo crystalline pincers."""
import math
import numpy as np
from faceted_scutes import PlateStudio
from sculpt import TAU,unit,rgb
from woodland_shapes import finish

m=PlateStudio()
shale=("413143","61455e","9c8399","8c6779")
amethyst=("363260","635896","a99ed0","9672b5")
m.oval((0,.223,.040),(.275,.140,.321),"593d59")
def rock(t,a):
    phi=t*1.51
    knurl=1+.07*math.sin(4*a+3*t)+.026*math.cos(9*a-t)
    return np.array([.310*math.sin(a)*math.sin(phi)*knurl,
                     .256+.242*math.cos(phi)+.045*math.sin(3*a+1.3)*math.sin(phi)**2,
                     .034-.350*math.cos(a)*math.sin(phi)*knurl])
angles=np.arange(48)*TAU/48
rings=[[rock(t,a) for a in angles] for t in np.linspace(.009,1,20)]
m.loft(rings+[[(p-[0,.028,0])*[.97,1,.97] for p in rings[-1]]],"544653")
for row,(t,dt,count) in enumerate([(.24,.22,5),(.54,.24,8),(.83,.23,11),(.98,.12,13)]):
    for j in range(count):
        a=(j+.44*row)*TAU/count
        rings=[]
        for scale,h in [(1,.002),(.85,.020),(.46,.035),(.03,.041)]:
            ring=[]
            for x,y in [(-.9,-.48),(-.36,-.96),(.61,-.82),(1,-.04),(.62,.81),(-.33,1),(-.95,.43)]:
                u=max(.004,t+y*dt*scale);b=a+x*scale*3.35/count
                n=unit(np.cross(rock(u,b+.001)-rock(u,b-.001),rock(u+.001,b)-rock(u-.001,b)))
                ring.append(rock(u,b)+h*n*(1+.24*math.sin(a*5+y*2)))
            rings.append(ring)
        first=len(m.parts["Body"]["alloy"]);m.loft(rings,"736078",finish="alloy",flat=True)
        for p,n,c,_,_ in m.parts["Body"]["alloy"][first:]:
            x,y,z=p.T; v=.46+.24*np.sin(40*x+43*y+3*np.cos(z*33))+.13*n[:,1]
            base=rgb("392d3b")+(rgb("917e92")-rgb("392d3b"))*v[:,None]
            c[:,:3]=base+(rgb("ac83c1")-base)*np.exp(-(np.sin(33*z+44*y)/.19)**2)[:,None]*.58
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.074,.097,.243]):
        x=s*.178
        m.joint("Leg"+side+str(j),(x,.225,z))
        m.stroke([(x,.234,z,.066,.076),(s*.264,.249,z+.017,.077,.068),
                  (s*.324,.155,z+.040,.057,.056),(s*.349,.067,z+.062,.035,.028),
                  (s*.372,.021,z+.046,.004,.004)],"755675",sides=11)
        m.scute((s*.222,.272,z),(s*.353,.073,z+.063),.080,.032,(s,.59,.05),amethyst)
    m.joint("Claw"+side,(s*.177,.231,-.170))
    m.stroke([(s*.165,.233,-.139,.055,.056),(s*.221,.212,-.206,.076,.074),
              (s*.235,.175,-.264,.070,.065),(s*.221,.118,-.319,.048,.043),
              (s*.181,.078,-.355,.019,.022),(s*.155,.067,-.363,.003,.004)],"5858a0",
             sides=9,flat=True,finish="lens",bands=["514561","514975","6e62ad","7476bf","9ba1d0"])
    m.stroke([(s*.190,.203,-.225,.037,.037),(s*.150,.151,-.280,.032,.034),
              (s*.137,.111,-.321,.016,.019),(s*.145,.088,-.338,.003,.003)],"7f7cb9",sides=8,finish="lens")
m.joint("Head",(0,.226,-.156))
m.form([(-.333,.210,.041,.036),(-.294,.225,.115,.065),(-.223,.241,.159,.087),
        (-.141,.245,.128,.071),(-.109,.244,.064,.048)],"6c5069")
for s in [-1,1]:
    m.eye((s*.102,.247,-.275),(s*.65,.12,-.75),.023,.017,"e7ba72","584059")
    m.scute((s*.041,.294,-.256),(s*.133,.300,-.138),.044,.022,(s*.4,.79,-.46),shale)
finish(m,"staggercrag")
