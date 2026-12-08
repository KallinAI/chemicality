"""A young sable kit in layered palladium scales, with gilded ears and a buff brush."""
import math
import numpy as np
from faceted_scutes import PlateStudio, muzzle_paint
from woodland_shapes import paw
from field_finish import save_field_sculpt
from sculpt import rgb

m=PlateStudio()
metal=("46414e","79727c","b4a6ac","d0a165")
tuft=("8d7465","bfaa92","f0d7b5","c6ad90")
mane=("5c4f57","8d7881","bcb1b0","c4a481")
m.form([(-.251,.303,.065,.085),(-.174,.320,.152,.136),(-.039,.305,.133,.114),
        (.121,.316,.148,.135),(.238,.318,.163,.149),(.313,.298,.127,.117),
        (.363,.289,.045,.065)],"75646b",paint=muzzle_paint("5f5262","a6958c","d5bda1",-.16,.24))
for j in range(5):
    z=-.17+j*.10
    for s in [-1,1]:
        for row in [0,1]:
            m.scute((s*(.032+.073*row),.431-.031*row,z),
                    (s*(.073+.071*row),.408-.069*row,z+.136),
                    .049+.008*row,.028,(s*(.34+.48*row),.92-.42*row,.06),metal)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.172,.208]):
        x=s*(.097+.02*j)
        m.joint("Leg"+side+str(j),(x,.281,z))
        m.stroke([(x,.294,z,.068,.078),(x+s*.024,.221,z-.035*j,.073,.076),
                  (x+s*.031,.155,z-.05*j,.049,.054),
                  (x+s*.029,.087,z+.022*j,.042,.047),(x+s*.030,.050,z-.010,.044,.048)],
                 "776773",bands=["7c6c73","806f77","9d8b87","c2aca0"])
        for k in range(2):
            m.scute((x+s*(.048-.004*k),.276-.070*k,z+.016),
                    (x+s*.073,.192-.061*k,z+.007),.039,.019,(s,.35,-.18),metal)
        paw(m,x+s*.033,.050,z-.040,.059,.079,"aca092","e8d4ad")
    m.group="Body"
    # Long overlapping throat locks frame the forelegs even in profile.
    for j in range(3):
        x=s*(.025+j*.039)
        m.scute((x,.393,-.219+.018*j),(x+s*.019,.178+.030*j,-.249+.015*j),
                .047,.038,(s*.42,.05,-.91),tuft,finish="matte")
m.joint("Tail",(0,.317,.289))
m.stroke([(0,.318,.289,.068,.066),(.032,.308,.365,.087,.085),(.076,.272,.442,.101,.081),
          (.118,.251,.493,.088,.073),(.156,.240,.522,.061,.052),(.184,.251,.540,.009,.010)],
         "c6b09e",sides=25,bands=["786977","98838a","b7a29b","d1bba5","e5ceb1"])
for j in range(8):
    a=j*math.tau/8
    p=np.array([.076+.063*math.cos(a),.269+.051*math.sin(a),.423])
    m.scute(p,p+[.092+.020*math.cos(a),-.024+.019*math.sin(a),.099],
            .038,.021,(math.cos(a),math.sin(a),.22),tuft,finish="matte")
m.joint("Head",(0,.353,-.183))
m.form([(-.432,.353,.020,.025),(-.404,.359,.069,.044),(-.353,.384,.105,.066),
        (-.280,.416,.144,.101),(-.195,.429,.154,.122),(-.130,.428,.126,.103),
        (-.083,.408,.055,.061)],"988579",paint=muzzle_paint("655866","ab9c92","edcfab",-.337,.348))
for s in [-1,1]:
    n=(s*.72,.12,-.69)
    m.iris((s*.094,.417,-.333),n,.048,.035)
    m.ink([(s*.020,.345,-.419,.002),(s*.055,.343,-.402,.004),
           (s*.085,.351,-.370,.004),(s*.101,.359,-.346,.002)],(s*.62,-.16,-.76),"645055")
    for j in range(3):
        m.scute((s*(.024+.038*j),.468-.014*j,-.309+j*.011),
                (s*(.085+.037*j),.580-.030*j,-.091+.022*j),
                .042,.027,(s*.49,.76,-.46),metal)
        m.scute((s*.107,.409-j*.018,-.271+.013*j),(s*(.175-.008*j),.446-j*.044,-.088+.022*j),
                .040,.025,(s*.86,.13,-.45),mane,finish="matte")
    m.ink([(s*.060,.444,-.345,.003),(s*.092,.457,-.328,.009),
           (s*.132,.460,-.296,.012),(s*.146,.457,-.276,.002)],(s*.5,.48,-.72),"c5a77c")
for k in [-1,0,1]:
    m.scute((k*.042,.508-.009*abs(k),-.238),(k*.035,.433-.004*abs(k),-.368),
            .037,.024,(k*.36,.78,-.58),metal)
for row in range(2):
    for k in range(-2,3):
        a=k*.49+.13*(row%2)
        x=.123*math.sin(a);z=-.169+.083*math.cos(a)
        m.scute((x,.491-.047*row,z),(x*1.12,.412-.060*row,z+.065),
                .041,.023,(math.sin(a),.42,math.cos(a)),mane,finish="matte")
m.oval((0,.364,-.423),(.038,.020,.017),"5a484c","lens")
for s,side in [(-1,"L"),(1,"R")]:
    p=(s*.106,.469,-.147)
    m.joint("Ear"+side,p)
    m.ear(p,(s*.255,.541,-.071),.055,"d0a16b","6e5055",outward=(s*.24,.38,-1))
    m.scute((s*.106,.486,-.126),(s*.232,.544,-.067),.028,.015,(s*.5,.84,.16),metal)
save_field_sculpt(m,"sievekit",joint_parents={"EarL":"Head","EarR":"Head"})
