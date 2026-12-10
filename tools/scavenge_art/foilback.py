"""Foilback's split aluminium elytra, gilded seams and six hooked tarsi."""
import math
import numpy as np
from sculpt import Model, TAU, rgb
from field_finish import save_field_sculpt

m=Model()
STEEL="adb5c4"
GOLD="c59c57"
CHITIN="38363d"


def oval(p,r,color,finish="matte"):
    m.orb(p,r,color,sides=26,rings=15,finish=finish)


def tube(path,color,finish="matte",sides=14):
    m.sweep(path,color,sides=sides,finish=finish)


oval((0,.355,.089),(.315,.229,.408),CHITIN)
for k in range(5):
    z=-.086+.094*k
    oval((0,.29,z),(.299-.014*abs(k-2),.125,.077),"58515a")
for s in [-1,1]:
    for j in range(3):
        z=[-.182,.048,.283][j]
        x=s*.229
        drift=[-.177,.015,.196][j]
        m.joint("Leg%s%d"%("L" if s<0 else "R",j),(x,.347,z))
        oval((x,.327,z),(.075,.060,.073),"413c41")
        tube([(x,.339,z,.046,.054),(s*.313,.357,z+.18*drift,.064,.067),
              (s*.382,.291,z+.53*drift,.054,.042),(s*.381,.251,z+.70*drift,.039,.036)],"6b6063","alloy")
        oval((s*.381,.247,z+.69*drift),(.049,.045,.042),GOLD,"alloy")
        tube([(s*.383,.248,z+.70*drift,.038,.044),(s*.412,.196,z+.80*drift,.055,.050),
              (s*.431,.111,z+.94*drift,.039,.035),(s*.433,.062,z+drift,.025,.022)],"74727c","alloy",
             sides=10)
        tube([(s*.433,.079,z+drift,.027,.027),(s*.453,.051,z+drift-.022,.032,.025),
              (s*.454,.032,z+drift-.058,.022,.021),(s*.445,.016,z+drift-.077,.003,.004)],"bf9857","alloy")

m.group="Body"
def plate(s,t,a,lift=0):
    # Sections run from the collar to the pointed aft end of the elytra.
    q=math.sin(math.pi*t)**.51
    r=.369*q
    return np.array([s*(.003+(r+lift)*math.sin(a)),
                     .399-.07*t+(.31*q+lift)*math.cos(a),-.296+.885*t])

for s in [-1,1]:
    # The underside of each armored wing case closes under the outer lip.
    rings=[]
    for t in np.linspace(.001,.999,39):
        cap=[plate(s,t,a) for a in np.linspace(.006,1.77,28)]
        inner=[p+np.array([-s*.007,-.014,0]) for p in reversed(cap)]
        ring=cap+inner
        rings.append(ring[::-1] if s>0 else ring)
    first=len(m.parts["Body"]["alloy"])
    m.loft(rings,STEEL,finish="alloy")
    for p,n,c,_,_ in m.parts["Body"]["alloy"][first:]:
        x,y,z=p.T
        roll=np.clip(.45+.26*n[:,1]+.18*np.cos(z*9+abs(x)*7)+.10*np.sin(x*16-z*17),0,1)
        c[:,:3]=rgb("59617b")+(rgb("d5d8cf")-rgb("59617b"))*roll[:,None]
    for initial,curve in [(.045,.01),(.81,.41),(1.63,.04)]:
        path=[]
        for t in np.linspace(.016,.980,40):
            a=initial+curve*math.sin((t-.25)*math.pi)*.76
            r=.0025+.005*math.sin(math.pi*t)
            path.append((*plate(s,t,max(.008,a),.005),r,r*.80))
        tube(path,GOLD,"alloy",10)
    # Transverse articulated panels; silver edges stand proud of their dark seams.
    for root in [.31,.60,.81]:
        for offset,color,r in [(0,"626079",.010),(-.014,"d2c5af",.005)]:
            line=[]
            for a in np.linspace(.04,1.7,27):
                t=root+.075*math.sin(a*1.5)+offset
                radius=r*(.55+.45*math.sin(a*1.5))
                line.append((*plate(s,t,a,.005),radius,radius))
            tube(line,color,"alloy",10)
    for j in range(11):
        t=.12+.073*j
        p=plate(s,t,1.49,.006)
        oval(p,(.010,.011,.010),"dfc087","alloy")

m.joint("Head",(0,.418,-.250))
m.sweep([(0,.417,-.205,.198,.143),(0,.435,-.303,.245,.163),
         (0,.398,-.402,.223,.141),(0,.358,-.488,.143,.080),
         (0,.335,-.520,.061,.044)],"4c4752",sides=30)
for s in [-1,1]:
    eye=np.array([s*.159,.424,-.432])
    out=np.array([s*.65,.17,-.74])
    for d,r,shade,finish in [(0,(.075,.064,.050),GOLD,"alloy"),(.010,(.065,.055,.046),"2e3444","lens"),
                              (.026,(.053,.046,.038),"269fc5","lens"),(.038,(.030,.032,.026),"43ccef","signal")]:
        oval(eye+out*d,r,shade,finish)
    oval(eye+out*.056+[-.009,.011,0],(.012,.010,.009),"d9fdff","signal")
    tube([(s*.021,.593,-.286,.045,.031),(s*.097,.588,-.331,.068,.042),
          (s*.155,.552,-.390,.061,.030),(s*.203,.505,-.422,.038,.018),
          (s*.220,.468,-.429,.006,.006)],"c6c1b3","alloy")
    tube([(s*.077,.509,-.392,.027,.030),(s*.104,.579,-.432,.025,.023),
          (s*.122,.669,-.453,.021,.020),(s*.147,.747,-.443,.013,.013),
          (s*.181,.804,-.412,.002,.002)],"49424e","alloy")
    tube([(s*.092,.347,-.462,.047,.049),(s*.117,.319,-.510,.040,.039),
          (s*.092,.287,-.556,.025,.025),(s*.062,.274,-.576,.005,.006)],"ab8d58","alloy")
tube([(0,.598,-.258,.117,.036),(0,.611,-.318,.098,.037),(0,.572,-.394,.083,.035),
      (0,.501,-.461,.071,.029),(0,.418,-.512,.048,.023),(0,.360,-.533,.012,.011)],"d7d4c9","alloy")
# Fine gold keels terminate at the point of the nasal shield.
for s in [-1,1]:
    tube([(s*.045,.635,-.296,.005,.006),(s*.051,.619,-.349,.006,.006),
          (s*.047,.579,-.405,.005,.005),(s*.035,.508,-.473,.004,.005),
          (s*.015,.409,-.530,.002,.002)],"c2a86d","alloy",9)
save_field_sculpt(m,"foilback")
