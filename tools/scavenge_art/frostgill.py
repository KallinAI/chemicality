"""A coiling ammonite-colored wyrm with a feathered breasted neck and a hooked bill."""
import numpy as np
from scipy.interpolate import PchipInterpolator

from sculpt import TAU, unit, rgb
from terrestrial_studio import Studio
from woodland_shapes import eyes

m=Studio()
# The taper starts inside the coil, crosses behind the animal, then rises into
# the neck on the near side. Distinct ventral scutes follow the whole curve.
centers=np.array([[-.045,.198,.120],[-.180,.188,.196],[-.268,.167,.099],
                  [-.244,.158,-.055],[-.103,.151,-.206],[.078,.157,-.206],
                  [.220,.175,-.103],[.237,.184,.078],[.146,.199,.221],
                  [-.038,.219,.251],[-.171,.248,.156],[-.185,.310,.027],
                  [-.089,.389,-.094],[-.010,.508,-.126],[.006,.661,-.120],
                  [0,.758,-.151],[0,.816,-.179]])
width=[.008,.048,.059,.075,.089,.102,.108,.122,.132,.137,.145,.151,.156,.148,.111,.092,.082]
xs=np.arange(len(centers))
curve=PchipInterpolator(xs,centers)
widths=PchipInterpolator(xs,width)


def frame(t):
    q=curve(t); direction=unit(curve.derivative()(t))
    u=unit(np.cross((0,1,0),direction))
    if t>12:
        # The neck becomes nearly vertical. Transport the lateral axis through
        # the bend so the ivory throat stays on the front of the animal.
        fixed=unit(np.array([-1.,0,0])+direction*direction[0])
        weight=np.clip(t-12,0,1)
        u=unit(u*(1-weight)+fixed*weight)
    return q,u,np.cross(direction,u),direction


def scales(t,angle,width,length,base,tip):
    q,u,v,d=frame(t)
    n=u*np.cos(angle)+v*np.sin(angle)
    cross=unit(np.cross(n,d))
    outer=q+n*float(widths(t))
    # Imbricated, asymmetric shields slant toward the previous joint.
    rings=[]
    for s in np.linspace(.004,.997,12):
        r=np.sin(s*np.pi)**.76*(1.22-.50*s)
        h=.001+.013*np.sin(s*np.pi)+.010*s
        p=outer+d*length*(.35-s)+n*h
        rings.append([p+cross*(width*r*np.cos(a))+n*(width*.18*r*np.sin(a)) for a in np.arange(14)*TAU/14])
    if np.dot(np.cross(rings[0][1]-rings[0][0],rings[0][2]-rings[0][1]),-d)<0:
        rings=[r[::-1] for r in rings]
    first=len(m.parts[m.group]["matte"])
    m.loft(rings,base)
    for pts,_,colors,_,_ in m.parts[m.group]["matte"][first:]:
        v=pts-outer
        s=np.clip(.35-v@d/length,0,1)
        highlight=np.clip(.28+.69*s+.11*(1-abs(v@cross)/width),0,1)
        colors[:,:3]=rgb(base)+(rgb(tip)-rgb(base))*highlight[:,None]

rings=[]
for t in np.linspace(0,16,90):
    q,u,v,d=frame(t)
    rings.append([q+widths(t)*(u*np.cos(a)+v*.95*np.sin(a)) for a in np.arange(36)*TAU/36])
m.loft(rings,"706b80")
for p,n,c,_,_ in m.parts["Body"]["matte"]:
    ventral=np.clip(-n[:,1]*.61+(.24-p[:,2])*.69+.16,0,1)
    c[:,:3]=rgb("5c586c")+(rgb("dccac2")-rgb("5c586c"))*ventral[:,None]
for row,a in enumerate(np.arange(11)*TAU/11):
    for j,t in enumerate(np.arange(1.6+row%2*.30,15.90,.64)):
        w=float(widths(t))
        belly=(3.35<a<5.9)
        upper=["a69aa7","a5a5bb","b2a7b6","cfbfbd"][(row+j)%4]
        scales(t,a,.40*w,(.086+.053*np.sin(np.pi*t/17)),
               "cab7ad" if belly else "777484","f5e4cf" if belly else upper)
# Leaf-shaped icy fins emerge from the spine at the rear of the loop.
for j,(t,h) in enumerate([(5.8,.086),(7.1,.130),(8.2,.170),(9.2,.135),(10.2,.095)]):
    q,u,v,d=frame(t); p=q+v*widths(t)*.74
    m.stroke([(*p,.052,.025),(*(p+[.011,h*.53,.050]),.052,.017),
              (*(p+[.020,h,.125]),.003,.002)],"98ccd6",sides=9,
             bands=["7e9fab","b9e6e8"],flat=True)
m.joint("Head",(0,.763,-.147))
m.form([(-.335,.816,.044,.045),(-.307,.836,.090,.073),(-.243,.853,.131,.095),
        (-.153,.850,.151,.108),(-.070,.84,.122,.089),(-.029,.84,.028,.034)],"d6c7ba")
for s in [-1,1]:
    # A swept snow-white brow and a tiered cheek mane frame the blue eye.
    eyes(m,(s*.101,.859,-.262),(s*.68,.12,-.73),.048,.036,"46c7dd",slit=.69)
    for j in range(5):
        p=np.array([s*(.054+.019*j),.916-.030*j,-.247+.012*j])
        m.stroke([(*p,.024,.019),(*(p+[s*.051,.019,.063]),.048,.021),
                  (*(p+[s*.052,.024,.133]),.037,.014),
                  (*(p+[s*.066,.037-.007*j,.236-.012*j]),.002,.001)],"f2e2d4",
                 guide=(0,1,0),bands=["a8999b","f0dcca","d2ced5"],sides=12)
    m.stroke([(s*.050,.895,-.302,.016,.015),(s*.096,.905,-.268,.026,.018),
              (s*.136,.904,-.190,.026,.017),(s*.147,.920,-.106,.005,.006)],
             "f2e5cf",sides=16)
    for k in range(3):
        p=np.array([s*.026*k,.933-.004*k,-.238+.022*k])
        m.stroke([(*p,.023,.017),(*(p+[s*.026,.012,.061]),.036,.020),
                  (*(p+[s*.040,.034,.146]),.031,.014),
                  (*(p+[s*.062,.056,.204]),.002,.002)],"e4d7d0",sides=14)
    # Bifurcated, swept antlers; no facial silhouette is shared with the generic serpent.
    horn=np.array([s*.069,.922,-.157])
    m.stroke([(*horn,.040,.032),(*(horn+[s*.025,.057,.049]),.031,.026),
              (*(horn+[s*.049,.095,.101]),.022,.018),
              (*(horn+[s*.080,.133,.183]),.014,.013),
              (*(horn+[s*.087,.160,.193]),.002,.002)],"d9cdc9",sides=14,
             bands=["ad9790","dfd1c7","e6ded6","fcf0dc"])
    for off,up in [(.038,.071),(.100,.064)]:
        p=horn+[s*.045,off*.65+.018,off]
        m.stroke([(*p,.020,.017),(*(p+[s*.013,up*.55,.005]),.014,.012),
                  (*(p+[s*.020,up,-.008]),.002,.002)],"e6d8d2",sides=10)
m.stroke([(0,.811,-.288,.069,.034),(0,.802,-.364,.052,.024),
          (0,.807,-.417,.016,.008)],"745038",sides=18)
m.stroke([(0,.835,-.283,.073,.049),(0,.846,-.342,.069,.046),
          (0,.840,-.390,.050,.032),(0,.811,-.424,.025,.022),
          (0,.770,-.426,.003,.003)],"d99b43",bands=["e9b95e","e9b454","efbc59","b9833f"],sides=22)
for s in [-1,1]:
    m.oval((s*.046,.865,-.362),(.009,.006,.012),"756254",detail=14)
m.write("frostgill")
