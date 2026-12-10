"""A crouched osmium tusker under a split basalt carapace with violet amethyst fault lines."""
import math
import numpy as np
from sculpt import TAU, rgb, unit
from porcelain import MaskSurface
from faceted_scutes import PlateStudio
from woodland_shapes import finish

m=PlateStudio()
stone=("352b49","524567","8a7c99","967282")
m.form([(-.263,.245,.129,.111),(-.169,.260,.226,.143),(.018,.277,.278,.171),
        (.176,.261,.258,.154),(.287,.252,.172,.119),(.345,.240,.075,.064)],"49394e")
def shell(a,b):
    # Basalt folds into a broad overhang around the face at the front.
    ripple=.016*math.cos(5*a+2*b)+.007*math.sin(8*a-3*b)
    R=1+ripple
    return np.array([(.338*R)*math.sin(b)*math.sin(a),.303+.288*math.cos(b)+
                     .013*math.cos(5*a)*math.sin(b)**2,.026-.393*R*math.sin(b)*math.cos(a)])
def normal(a,b):
    return unit(np.cross(shell(a+.001,b)-shell(a-.001,b),shell(a,b+.001)-shell(a,b-.001)))
angles=np.arange(56)*TAU/56
rings=[[shell(a,b) for a in angles] for b in np.linspace(.012,1.75,20)]
rings.append([p*np.array([.92,1,.92])-[0,.018,0] for p in rings[-1]])
m.loft(rings,"63477c")
for p,n,c,_,_ in m.parts["Body"]["matte"][-3:]:
    lum=.50+.27*np.sin(19*p[:,0]+22*p[:,2])+.17*np.cos(47*p[:,1])
    c[:,:3]=rgb("514161")+(rgb("a471bc")-rgb("514161"))*lum[:,None]
# Build interlocking rock fragments all the way around the dome. Broad mineral
# facets stay individually planar while their underlying joints follow the shell.
for row,(bc,extent,count) in enumerate([(.19,.20,5),(.54,.26,8),(.96,.27,10),(1.38,.27,12),(1.64,.12,14)]):
    for j in range(count):
        ac=(j+.47*(row%2)+.10*math.sin(3*j))*TAU/count
        outline=[(-.88,-.46),(-.28,-.98),(.60,-.88),(.97,-.14),(.75,.68),(.12,1),(-.85,.69)]
        rings=[]
        for radius,height in [(1,.002),(.90,.018),(.67,.028),(.04,.036)]:
            ring=[]
            for k,(x,y) in enumerate(outline):
                a=ac+x*radius*3.36/count;b=max(.009,bc+y*extent*radius)
                depth=height*(.82+.28*math.sin(2*j+k+row))
                ring.append(shell(a,b)+normal(a,b)*depth)
            rings.append(ring)
        offset=len(m.parts["Body"]["alloy"])
        m.loft(rings,"726382",finish="alloy",flat=True)
        for p,n,c,_,_ in m.parts["Body"]["alloy"][offset:]:
            x,y,z=p.T
            t=np.clip(.42+.22*np.sin(x*41+y*52+z*24)+.14*np.cos(z*66+x*14)+.11*n[:,1],0,1)
            color=rgb("332c4a")+(rgb("9a89ad")-rgb("332c4a"))*t[:,None]
            crack=np.exp(-((np.sin(x*35+y*48+np.cos(z*32)*.9))/.13)**2)
            c[:,:3]=color+(rgb("b497c8")-color)*(crack*.56)[:,None]
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.154,.170]):
        x=s*.179
        m.joint("Leg"+side+str(j),(x,.253,z))
        m.stroke([(x,.276,z,.093,.103),(s*.228,.189,z+.027,.098,.092),
                  (s*.252,.099,z-.022,.077,.084),(s*.257,.052,z-.061,.074,.084)],"685771")
        for k in range(3):
            m.scute((s*.255,.234-k*.041,z+.033),(s*.301,.165-k*.044,z-.063),
                    .052,.026,(s*.84,.28,-.31),stone)
        for k in range(3):
            zz=z+(k-1)*.045
            m.scute((s*.266,.178,zz+.020),(s*.308,.083,zz-.036),.039,.023,(s,.23,-.23),stone)
        for toe in [-1,0,1]:
            xx=x+s*.075+.040*toe
            m.stroke([(xx,.080,z-.095,.028,.026),(xx,.053,z-.127,.026,.023),
                      (xx,.026,z-.147,.017,.018),(xx,.017,z-.154,.004,.005)],
                     "a491aa",sides=10,bands=["6c5974","b0a0ad","796576"])
m.joint("Head",(0,.244,-.201))
face=[(-.439,.201,.029,.043),(-.401,.213,.113,.065),(-.325,.243,.174,.091),
      (-.245,.254,.190,.112),(-.175,.251,.169,.107),(-.120,.242,.079,.069)]
m.form(face,"5c5067")
mask=MaskSurface(face)
for s in [-1,1]:
    m.eye((s*.131,.259,-.355),(s*.75,.12,-.65),.041,.028,"ba9ecd","44364e")
    for j in range(3):
        m.scute(mask.point(s,-.369+j*.018,.45+j*.30,.009),mask.point(s,-.219+j*.014,.55+j*.30,.022),
                .051,.025,(s*.57,.77,-.28),stone)
    for k in range(3):
        base=mask.point(s,-.377+k*.034,1.65,.007)
        m.scute(base,base+[s*.029,-.022,.100],.040,.016,(s*.7,.1,-.61),stone)
    mask.ridge(m,s,[(-.421,1.99,.004,.003),(-.386,1.98,.005,.005),(-.342,1.90,.004,.003)],"3e3049")
    # The tusks arc out from the jaw, then curl towards the brow.
    m.stroke([(s*.115,.204,-.338,.045,.050),(s*.146,.167,-.395,.051,.051),
              (s*.179,.159,-.453,.044,.043),(s*.201,.180,-.485,.032,.032),
              (s*.211,.218,-.496,.021,.023),(s*.205,.255,-.492,.010,.011),
              (s*.195,.275,-.484,.002,.002)],"d4bed1",sides=21,
             bands=["9c859f","bea6bc","d1bdd1","ddcfdb","d9c9d7","b3a1b6"])
    mask.ridge(m,s,[(-.418,1.31,.004,.004),(-.406,1.26,.006,.010),(-.391,1.23,.004,.003)],"3f3247")
finish(m,"gravityshell")
