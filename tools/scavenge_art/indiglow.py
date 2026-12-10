"""Indiglow's pearly axolotl hide, translucent blue finger-gills and thick curled swimming tail."""
import math
import numpy as np
from terrestrial_studio import blend
from faceted_scutes import PlateStudio
from sculpt import rgb
from woodland_shapes import finish

m=PlateStudio()

def skin(points,n):
    x,y,z=points.T
    ripple=.50+.18*np.cos(45*z-14*y)+.21*np.sin(17*x+24*y+8*z)
    shell=blend(rgb("67667e"),rgb("a6a1b2"),ripple)
    # Small blue and opalescent islands break up the cheeks and hindquarters.
    spot=np.cos(79*z+17*y)*np.cos(81*y-11*z+17*abs(x))
    shell=blend(shell,rgb("7cd5e6"),np.clip((spot-.43)*1.6,0,.83))
    shell=blend(shell,rgb("d9c2b5"),np.clip((-spot-.67)*1.7,0,.61))
    return blend(shell,rgb("f0d2a8"),np.clip(-n[:,1]*1.55+.08,0,1))

m.form([(-.210,.322,.108,.109),(-.12,.318,.180,.153),(.025,.292,.203,.159),
        (.159,.273,.207,.169),(.247,.241,.178,.142),(.320,.213,.072,.070)],
       "9891a2",paint=skin)
# Blue glass bucklers and tiny pale flecks follow the surface of the haunch.
for s in [-1,1]:
    for j in range(5):
        z=-.087+.070*j
        for row in range(2):
            x=s*(.092+.062*row)
            y=.429-.037*row-.028*(j/4)**2
            r=.025+.012*math.sin(j*2+row)**2
            m.oval((x,y,z),(r,.013,r*1.50),"49bed8","lens",16)
            m.oval((x-s*r*.28,y+.011,z-.012),(r*.39,.007,r*.56),"b9eff4","lens",12)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.116,.176]):
        x=s*(.135 if j==0 else .158)
        m.joint("Leg"+side+str(j),(x,.237,z))
        m.stroke([(x,.260,z,.077,.078),(x+s*.049,.191,z+.034,.081,.078),
                  (x+s*.070,.133,z+.025,.057,.054),(x+s*.055,.089,z-.034,.040,.051)],
                 "918b9b",sides=20)
        m.oval((x+s*.052,.067,z-.061),(.059,.033,.077),"978e98")
        for k in [-1,0,1]:
            xx=x+s*(.052+.030*k); zz=z-.083+.008*abs(k)
            m.stroke([(xx,.067,zz,.022,.022),(xx+s*.008*k,.051,zz-.036,.016,.018),
                      (xx+s*.010*k,.043,zz-.050,.008,.008)],"d6b394",sides=12)
        m.oval((x+s*.091,.175,z+.014),(.013,.020,.029),"73d7e5","lens",14)
m.joint("Tail",(0,.240,.239))
m.stroke([(0,.242,.219,.122,.116),(.045,.215,.305,.112,.101),(.113,.167,.363,.089,.070),
          (.205,.115,.373,.068,.053),(.279,.091,.335,.054,.042),(.313,.089,.252,.042,.034),
          (.297,.097,.181,.030,.023),(.254,.117,.153,.008,.007)],"848499",sides=25)
for x,y,z,r in [(.058,.299,.299,.029),(.133,.211,.371,.031),(.216,.155,.371,.027),(.288,.128,.314,.022),(.310,.118,.250,.018)]:
    m.oval((x,y,z),(r,.012,r*1.4),"79d9ea","lens",16)
m.joint("Head",(0,.342,-.132))
m.form([(-.401,.326,.032,.027),(-.374,.336,.102,.055),(-.319,.369,.170,.098),
        (-.238,.397,.213,.133),(-.148,.394,.192,.138),(-.077,.366,.122,.094)],"97909d",paint=skin)
for s,side in [(-1,"L"),(1,"R")]:
    n=(s*.66,.20,-.73)
    m.eye((s*.145,.395,-.306),n,.066,.052,"2dbfe2","6c687a",pupil="135374")
    # The little curls at each mouth corner frame a cream throat.
    m.ink([(0,.318,-.387,.003),(s*.059,.317,-.383,.004),
           (s*.102,.322,-.368,.005),(s*.138,.339,-.342,.002)],
           (s*.32,-.12,-.94),"6c5262")
    m.ink([(s*.077,.399,-.343,.006),(s*.117,.437,-.317,.013),
           (s*.167,.452,-.263,.017),(s*.190,.429,-.226,.011),
           (s*.192,.407,-.206,.004)],(s*.53,.36,-.76),"747e93")
    m.ink([(s*.051,.377,-.360,.003),(s*.089,.395,-.332,.007),
           (s*.093,.410,-.325,.003)],(s*.38,.43,-.81),"e6d9c9","lens")
    m.oval((s*.055,.366,-.365),(.011,.006,.010),"655260")
    for k in range(5):
        x=s*(.018+.029*k);z=-.301+.017*k
        base=np.array([x,.395,z])
        top=base+np.array([0.,1.,0.])*m.clearance([base],(0.,1.,0.))[0]
        m.oval(top,(.013+.003*(k%2),.009,.019),"7bd7e6","lens",16)
    m.joint("Ear"+side,(s*.143,.450,-.171))
    # Three rounded, translucent respiratory fronds fan back beyond the cheeks.
    for j,(reach,rise,endz) in enumerate([(.115,.135,-.127),(.171,.102,-.064),(.163,.042,-.043)]):
        x=s*(.103+.032*j); y=.486-.020*j; z=-.182+.008*j
        m.stroke([(x,y,z,.025,.020),(x+s*.037,y+.032,z+.016,.041,.029),
                  (x+s*reach*.69,y+rise*.80,endz-.015,.042-.005*j,.026),
                  (x+s*reach,y+rise,endz,.028,.022),(x+s*(reach+.012),y+rise+.003,endz+.001,.005,.007)],
                 "67cee3",finish="lens",sides=19,bands=["65677e","6c97b0","49bddc","7bddf0"])
        m.stroke([(x+s*.027,y+.032,z-.006,.003,.003),(x+s*reach*.7,y+rise*.81,endz-.033,.007,.006),
                  (x+s*reach,y+rise+.008,endz-.014,.002,.002)],"c0f0f0",finish="lens",sides=8)
finish(m,"indiglow",{"EarL":"Head","EarR":"Head"})
