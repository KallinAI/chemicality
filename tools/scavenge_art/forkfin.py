"""Forkfin's single heavy plated coil, cream throat and electric-blue flank inlays."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from faceted_scutes import PlateStudio, muzzle_paint
from sculpt import TAU, rgb, unit

m=PlateStudio()
slate=("343543","626679","abb1bd","d3a15c")
ochre=("503e40","977659","d6b88c","cda264")
# The tail originates inside the main coil and widens into a raised neck.
path=np.array([[-.068,.137,.090,.019],[-.196,.145,.143,.047],[-.249,.144,.046,.072],
               [-.194,.153,-.101,.087],[-.021,.152,-.185,.108],[.167,.152,-.176,.117],
               [.292,.174,-.039,.129],[.304,.195,.116,.141],[.188,.224,.237,.148],
               [-.022,.263,.257,.151],[-.183,.291,.151,.147],[-.194,.35,-.004,.142],
               [-.128,.448,-.084,.143],[-.050,.573,-.113,.126],[0,.682,-.145,.104],[0,.746,-.188,.083]])
curve=PchipInterpolator(np.arange(len(path)),path)


def frame(t):
    c=curve(t); d=unit(curve.derivative()(t)[:3])
    turn=np.clip((t-10)/3,0,1)
    n=unit([0,1-turn,turn])
    u=unit(np.cross(n,d))
    return c[:3],c[3],u,np.cross(d,u),d


rings=[]
for t in np.linspace(0,15,89):
    p,r,u,v,d=frame(t)
    rings.append([p+r*(u*math.cos(a)+v*.92*math.sin(a)) for a in np.arange(36)*TAU/36])
m.loft(rings,"665965")
for p,n,c,_,_ in m.parts["Body"]["matte"]:
    cream=np.clip((-p[:,2]-.05)*4.9+.12-.21*n[:,1],0,1)
    c[:,:3]=rgb("635966")+(rgb("e0c4a2")-rgb("635966"))*cream[:,None]
for row,a in enumerate(np.arange(9)*TAU/9):
    for t in np.arange(1.35+row%2*.29,14.86,.70):
        p,r,u,v,d=frame(t)
        n=u*math.cos(a)+v*math.sin(a)
        root=p+n*r*.90+d*r*.28
        tip=p+n*r*1.04-d*r*.77
        belly=(t>10.8 and n[2]<-.35) or n[1]<-.61
        m.scute(root,tip,r*.44,r*.17,n,ochre if belly else slate,finish="matte" if belly else "alloy",
                sweep=.010*math.sin(t))
# Twin luminous rails follow the exposed right and front of the resting coil.
for shift in [0,.76]:
    slots=[]
    for t in np.linspace(3.2+shift*.4,8.4-shift*.3,64):
        p,r,u,v,d=frame(t)
        a=.16+.54*math.sin((t-3.7)*2.14+shift)+shift*.41
        n=u*math.cos(a)+v*math.sin(a)
        point=p+n*r*1.12
        rr=.002+.0044*math.sin(math.pi*(len(slots)+.1)/64)
        slots.append((*point,rr,rr))
    m.stroke(slots,"32cbee",finish="signal",sides=7)
m.joint("Head",(0,.676,-.145))
m.form([(-.409,.698,.016,.029),(-.370,.709,.073,.052),(-.304,.744,.121,.081),
        (-.212,.765,.151,.111),(-.113,.751,.132,.102),(-.053,.728,.070,.074)],
       "715e63",paint=muzzle_paint("615562","9d8e8d","e8c5a5",-.26,.70))
for s in [-1,1]:
    n=(s*.70,.12,-.70)
    m.iris((s*.100,.754,-.323),n,.051,.037)
    m.ink([(s*.024,.679,-.393,.003),(s*.066,.685,-.369,.005),
           (s*.101,.695,-.327,.006),(s*.114,.698,-.292,.002)],(s*.53,-.15,-.84),"514248")
    m.ink([(s*.034,.731,-.383,.003),(s*.042,.736,-.376,.007),(s*.048,.735,-.372,.002)],n,"514047")
    for j in range(3):
        m.scute((s*(.034+.038*j),.814-.017*j,-.306+.017*j),
                (s*(.107+.045*j),.925-.042*j,-.034+.022*j),.044,.024,
                (s*.55,.68,-.47),slate)
    for j in range(3):
        m.scute((s*.114,.746-.021*j,-.277+.016*j),(s*.190,.793-.043*j,-.074+.021*j),
                .040,.020,(s,.30,-.35),slate)
m.scute((0,.757,-.365),(0,.921,-.096),.053,.030,(0,.81,-.59),slate)
m.write("forkfin")
