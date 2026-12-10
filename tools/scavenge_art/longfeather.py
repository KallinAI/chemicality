"""Longfeather, the slate-blue eagle chick with stacked, golden-edged flight feathers."""
import math
from sculpt import Model
from woodland_shapes import oval, eyes, finish
from veined_scutes import scute

m=Model()
navy,blue,pale,gold="363951","66749b","a7aacb","cdad73"


def feather(root,tip,w,normal,seed=0,light=pale):
    scute(m,root,tip,w,normal,navy,light,gold,depth=.23,arch=.21,seed=seed,finish="matte")


oval(m,(0,.342,.028),(.183,.241,.169),blue)
for j in range(15):
    a=j*math.tau/15
    dx,dz=math.sin(a),math.cos(a)
    feather((dx*.188,.427,.018+dz*.175),(dx*.168,.171,.034+dz*.169),
            .067,(dx,.22,dz),j,"828cb0")
for j in range(14):
    a=(j+.5)*math.tau/14
    dx,dz=math.sin(a),math.cos(a)
    feather((dx*.158,.494,.004+dz*.156),(dx*.217,.316,.014+dz*.208),
            .069,(dx,.28,dz),j,"acafd0")
for s,side in [(-1,"L"),(1,"R")]:
    x=s*.097
    m.joint("Leg"+side+"0",(x,.193,.045))
    m.sweep([(x,.202,.042,.047,.045),(x,.114,.033,.042,.040),(x,.074,-.008,.048,.051)],"a67349")
    for toe in [-1,0,1,2]:
        dx=toe*.041 if toe!=2 else 0
        dz=-.116 if toe!=2 else .096
        m.sweep([(x,.071,0,.028,.031),(x+dx*.65,.055,dz*.51,.026,.026),
                 (x+dx,.046,dz,.018,.022),(x+dx*1.12,.025,dz*1.20,.009,.012),
                 (x+dx*1.12,.011,dz*1.23,.001,.002)],gold,
                bands=["ad754c","da984d","d99c5a","684639"])
    m.joint("Wing"+side,(s*.148,.475,.037))
    for row,(count,length,w) in enumerate([(6,.35,.057),(5,.246,.064),(4,.154,.066)]):
        for j in range(count):
            t=j/(count-1)
            root=(s*(.158+.023*row+.024*math.sin(t*math.pi)),.434+.028*row-.029*t,-.035+.170*t)
            tip=(s*(.23+.026*t+.014*row),root[1]-length*(.79-.22*t),root[2]+length*(.54+.50*t))
            feather(root,tip,w,(s,.3,.04),j+row,["828aaf","a2a7c7","b2b5d1"][row])
m.joint("Tail",(0,.301,.162))
for j in [-2,-1,0,1,2]:
    feather((.032*j,.30,.148),(.054*j,.199+.008*abs(j),.423-.019*abs(j)),.049,(0,1,.1),j)
m.joint("Head",(0,.492,-.060))
oval(m,(0,.567,-.095),(.170,.146,.161),blue)
for s in [-1,1]:
    for j in range(5):
        y=.648-.039*j
        feather((s*.076,y,-.201),(s*(.176+.008*j),y+.031-.007*j,-.026+.013*j),
                .049,(s,.2,-.49),j,"919abb")
    for j in range(4):
        z=-.227+j*.051
        feather((s*.094,.614,z),(s*(.160+.016*math.sin(j)),.508,z+.051),
                .052,(s,.21,-.54+j*.22),j,"abb0cc")
    feather((s*.038,.648,-.223),(s*.156,.626,-.212),.037,
            (s*.24,.48,-1),0,"d5bc98")
    eyes(m,(s*.113,.587,-.225),(s*.64,.14,-.75),.048,.038,"1f98bd",sclera="50424a")
    for j in range(3):
        feather((s*(.021+.037*j),.644-.012*j,-.210),
                (s*(.086+.042*j),.760-.031*j,.019+.057*j),.059,(s*.3,.92,-.34),j)
feather((0,.706,-.119),(0,.622,-.254),.055,(0,.75,-.74),3)
m.sweep([(0,.542,-.231,.053,.026),(0,.541,-.295,.050,.027),
         (0,.533,-.329,.023,.016),(0,.535,-.343,.002,.003)],
        "865e42",sides=18)
# The bill turns under gradually. Close rings through the hook keep its edge curved.
m.sweep([(0,.566,-.228,.064,.037),(0,.569,-.252,.065,.038),
         (0,.571,-.277,.060,.038),(0,.567,-.301,.052,.035),
         (0,.557,-.320,.041,.031),(0,.542,-.335,.031,.027),
         (0,.524,-.345,.020,.021),(0,.508,-.348,.011,.014),
         (0,.494,-.345,.002,.003)],"d69d54",sides=24)
for s in [-1,1]:
    oval(m,(s*.045,.591,-.286),(.012,.007,.009),"805430")
finish(m,"longfeather")
