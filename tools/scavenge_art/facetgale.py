"""An ivory crystal griffin with upswept silver primaries and four taloned feet."""
import math
from faceted_scutes import PlateStudio
from woodland_shapes import finish
from veined_scutes import scute

m=PlateStudio()
ivory=("8d869c","cabed1","f4ebdd","d6c4ac")
shadow=("77738c","aaa6bd","e1d8e2","cec4c6")

def vane(p,q,w,n,j,outer=False):
    scute(m,p,q,w,n,"847d98" if outer else "b0a5ba","e9dfed" if outer else "fbf0df",
          "cbc4d5" if outer else "e7d5ba",depth=.28,arch=.24,seed=j,finish="alloy" if outer else "matte")

m.form([(-.274,.451,.067,.105),(-.191,.437,.155,.171),(-.046,.380,.170,.156),
        (.130,.345,.135,.114),(.244,.348,.153,.132),(.330,.342,.097,.095),(.372,.337,.046,.055)],"b5abba")
for j in range(13):
    a=j*math.tau/13;dx,dz=math.sin(a),math.cos(a)
    vane((dx*.128,.512,-.119+dz*.126),(dx*.188,.282,-.082+dz*.172),.058,(dx,.25,dz),j)
for s,side in [(-1,"L"),(1,"R")]:
    for k,z in enumerate([-.184,.216]):
        x=s*(.103+.016*k)
        m.joint("Leg"+side+str(k),(x,.345,z))
        m.stroke([(x,.378,z,.063,.074),(x+s*.018,.257,z-.024*k,.059,.062),
                  (x+s*.019,.176,z+.046*k,.034,.042),(x+s*.025,.093,z+.019*k-.010,.026,.034),
                  (x+s*.024,.062,z-.027,.040,.041)],"c3bac3",sides=16)
        for j in range(3):
            vane((x+s*.039,.309-.036*j,z),(x+s*.062,.233-.046*j,z+.046),.034,(s,.23,.15),j)
        for toe in [-1,0,1]:
            xx=x+s*.024+toe*.032
            m.stroke([(x+s*.024,.064,z-.025,.019,.021),(xx,.048,z-.069,.020,.020),
                      (xx+toe*.008,.037,z-.102+.012*abs(toe),.014,.015),
                      (xx+toe*.009,.016,z-.112+.012*abs(toe),.002,.003)],"b8adb6",bands=["b5a7af","c4bbc3","796e82"])
    m.joint("Wing"+side,(s*.110,.490,-.005))
    for row,(count,length) in enumerate([(8,.384),(7,.288),(6,.198)]):
        for j in range(count):
            f=j/(count-1)
            p=(s*(.123+.206*f),.486+.182*f+.019*row,.000+.112*f-.020*row)
            q=(p[0]+s*length*(.54+.33*f),p[1]+length*(.08+.49*f)-.028*(1-f),p[2]+length*(.90-.36*f))
            vane(p,q,.052+.008*row,(s*.53,.76,-.42),j+row,outer=row==0)
    for j in range(6):
        f=j/5
        vane((s*(.119+.167*f),.488+.163*f,-.038+.051*f),
             (s*(.187+.184*f),.521+.173*f,.105+.122*f),.047,(s*.53,.62,-.55),j)
m.joint("Tail",(0,.362,.28))
m.stroke([(0,.359,.248,.062,.054),(0,.398,.345,.067,.057),(.013,.436,.409,.051,.047),
          (.029,.428,.488,.026,.028)],"b7acbe")
for j in [-2,-1,0,1,2]:
    vane((j*.017,.405,.376),(j*.080,.220+.025*abs(j),.593-.022*abs(j)),.054,(0,.87,.42),j)
m.joint("Head",(0,.496,-.179))
m.form([(-.393,.587,.037,.033),(-.349,.603,.085,.064),(-.282,.619,.119,.098),
        (-.187,.614,.130,.104),(-.111,.578,.092,.083),(-.074,.553,.044,.045)],"dfd6d3")
for s in [-1,1]:
    m.eye((s*.089,.623,-.329),(s*.73,.13,-.67),.036,.022,"857f98","665966")
    for j in range(5):
        p=(s*(.054+.017*j),.667-.024*j,-.291+.012*j)
        vane(p,(p[0]+s*(.058+.007*j),p[1]+.092-.023*j,p[2]+.187-.006*j),.043,(s*.61,.56,-.32),j)
    m.scute((s*.035,.652,-.360),(s*.109,.673,-.248),.033,.016,(s*.48,.63,-.59),ivory)
    for j in range(4):
        vane((s*.090,.575-.016*j,-.208+.018*j),(s*.138,.470-.015*j,-.143+.023*j),
             .040,(s,.12,-.33),j)
m.stroke([(0,.587,-.360,.049,.032),(0,.586,-.394,.047,.029),
          (0,.576,-.423,.031,.023),(0,.555,-.443,.018,.018),(0,.536,-.445,.002,.003)],"bab1ad",sides=18)
finish(m,"facetgale")
