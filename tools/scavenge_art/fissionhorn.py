"""Fissionhorn, an armored cervid sculpted against the legendary field-guide painting."""
import math

import numpy as np

from field_finish import shade_recesses
from sculpt import Model, TAU, rgb

m = Model()
PLUM = "524056"
HIDE = "403447"
PLATE = "544459"
GOLD = "c89955"
IVORY = "e2c6a6"
SOOT = "332b39"


def curve(sections, pigment, *, sides=16, finish="matte", guide=(1, 0, 0)):
    """Sample a smooth spine through the artist's silhouette rings."""
    points = np.asarray(sections, dtype=float)
    outline = []
    for i in range(len(points) - 1):
        a, b = points[i:i + 2]
        enter = (b - points[max(0, i - 1)]) * .5
        leave = (points[min(len(points) - 1, i + 2)] - a) * .5
        for t in [0, 1/3, 2/3]:
            row = a + t * (enter + t * (3*(b-a)-2*enter-leave + t*(2*(a-b)+enter+leave)))
            row[3:] = np.maximum(row[3:], .001)
            outline.append(row)
    m.sweep(outline + [points[-1]], pigment, sides=sides, guide=guide, finish=finish)


def bead(at, size, pigment, finish="matte"):
    m.orb(at, size, pigment, sides=16, rings=10, finish=finish)


def flank_plate(side, outline, depth):
    """Bent lamellar scute with a bevelled gilded cutting edge and high central keel."""
    vertices = np.array(outline)
    center = np.mean(vertices, axis=0)
    rings = []
    for scale, relief in [(.84,-.022),(1.,0),(.965,.012),(.82,.033),(.44,depth),(.045,depth+.009)]:
        ring = center + (vertices - center) * scale
        ring[:, 0] += relief
        ring[:, 0] *= side
        # Positive ring orientation has an outward-facing (+X) normal.
        normal_x = np.cross(ring[1] - ring[0], ring[2] - ring[1])[0]
        rings.append(ring if normal_x * side > 0 else ring[::-1])
    m.loft(rings, PLATE, bands=[SOOT, GOLD, "836455", PLATE, "635064"])


# Rib cage tapers out of the raised withers toward the long, sloping croup.
curve([(0,.58,-.33,.104,.142),(0,.60,-.255,.178,.204),(0,.61,-.105,.181,.182),
       (0,.568,.076,.144,.147),(0,.56,.218,.164,.175),(0,.542,.33,.15,.155),
       (0,.524,.411,.083,.098)], HIDE, sides=24)
curve([(0,.59,-.26,.142,.145),(0,.693,-.278,.141,.15),(0,.785,-.31,.128,.13),
       (0,.864,-.337,.091,.10),(0,.902,-.36,.086,.078)], PLUM, sides=20)

for s in [-1, 1]:
    # Four articulated digitigrade legs, split bronze hooves and back dewclaws.
    for rear in [0, 1]:
        z = .282 if rear else -.224
        x = s*(.116 if rear else .128)
        m.joint("Leg%s%d" % ("L" if s < 0 else "R", rear), (x,.554,z))
        knee = z - (.073 if rear else .012)
        hock = z + (.088 if rear else .015)
        curve([(x,.575,z,.083,.102),(x,.484,z-.006,.084,.087),
               (x+s*.009,.38,knee,.052,.054),(x+s*.009,.314,knee,.044,.045),
               (x,.224,hock,.041,.049),(x,.177,hock-.007,.031,.037),
               (x,.101,z+.001,.030,.033),(x,.073,z-.014,.039,.042)], PLUM)
        flank_plate(s,[(abs(x)+.052,.487,z+.018),(abs(x)+.055,.465,z-.061),
                       (abs(x)+.049,.392,knee-.039),(abs(x)+.032,.338,knee-.022),
                       (abs(x)+.046,.381,knee+.019)],.019)
        curve([(x,.073,z-.013,.044,.047),(x,.092,z-.008,.043,.045),
               (x,.126,z+.005,.034,.033),(x,.14,z+.012,.028,.026)], GOLD)
        for toe in [-1,1]:
            tx=x+toe*.020
            curve([(tx,.011,z-.042,.020,.046),(tx,.028,z-.040,.023,.048),
                   (tx,.059,z-.028,.020,.038),(tx,.079,z-.014,.014,.025)],"a88355")
        bead((x,.116,z+.034),(.014,.021,.013),SOOT)
m.group="Body"

for s in [-1,1]:
    # The shoulder and hip guards follow the underlying rib cage in relief.
    flank_plate(s,[(.09,.76,-.17),(.151,.70,-.234),(.177,.58,-.258),(.155,.461,-.24),
                   (.141,.447,-.137),(.145,.562,-.080),(.135,.70,-.063)],.049)
    flank_plate(s,[(.106,.722,.188),(.165,.656,.235),(.164,.566,.318),(.114,.492,.389),
                   (.094,.48,.41),(.139,.487,.24),(.158,.528,.158),(.141,.6,.083)],.051)
    flank_plate(s,[(.108,.716,-.046),(.158,.649,-.109),(.156,.545,-.061),(.117,.479,.041),
                   (.133,.591,.068),(.126,.676,.113)],.034)
    # Hot fault lines split from two cores and branch along the scute margins.
    for y,z,sign in [(.555,-.198,1),(.571,.205,-1)]:
        bead((s*.201,y,z),(.016,.029,.023),"ff9d2d","signal")
        curve([(s*.208,y,z,.009,.007),(s*.200,y+.024,z+sign*.022,.007,.006),
               (s*.194,y+.059,z+sign*.051,.005,.004),(s*.170,y+.085,z+sign*.083,.002,.002)],
              "f5a03c",sides=8,finish="signal")
        curve([(s*.209,y,z,.006,.006),(s*.208,y+.004,z-sign*.023,.005,.004),
               (s*.198,y+.024,z-sign*.050,.002,.002)],"f89532",sides=8,finish="signal")
# Three backswept, overlapping mantle segments rise over the neck and withers.
for y,z,w in [(.775,-.272,.119),(.726,-.146,.147),(.683,-.016,.14)]:
    curve([(0,y-.075,z-.042,w*.74,.054),(0,y-.018,z-.033,w,.067),
           (0,y+.028,z+.012,w*.93,.058),(0,y+.059,z+.055,w*.63,.032),
           (0,y+.076,z+.099,.007,.008)], PLATE)
    for s in [-1,1]:
        curve([(s*w*.92,y-.021,z-.065,.006,.006),(s*w*.91,y+.015,z-.026,.007,.006),
               (s*w*.62,y+.053,z+.037,.005,.005),(s*.005,y+.078,z+.096,.002,.002)],
              GOLD,sides=8)
# Cream bib narrows into a long central dagger with smaller forked ruff tips.
for x,y,z,length in [(0,.813,-.358,.324),(.077,.802,-.341,.217),(-.077,.802,-.341,.217),
                      (.108,.795,-.297,.167),(-.108,.795,-.297,.167)]:
    curve([(x,y,z,.047,.041),(x*1.08,y-.056,z-.018,.060,.052),
           (x*1.08,y-.107,z-.029,.050,.039),(x*.90,y-length*.84,z-.024,.026,.023),
           (x*.84,y-length,z-.032,.003,.004)],IVORY)

# Plumed tail curls down behind the rump. Separate wavy locks catch side lighting.
m.joint("Tail",(0,.603,.336))
curve([(0,.601,.323,.066,.060),(0,.626,.429,.093,.104),(.017,.591,.515,.112,.109),
       (.032,.494,.574,.084,.090),(.051,.417,.634,.047,.056),(.061,.423,.693,.006,.007)],"b9a9af")
for i in range(8):
    a = i*TAU/8
    x = math.sin(a); v=math.cos(a)
    curve([(x*.052,.637+v*.047,.397,.043,.050),(x*.077,.651+v*.071,.446,.050,.059),
           (.012+x*.095,.603+v*.072,.524,.057,.058),(.026+x*.075,.531+v*.061,.574,.041,.044),
           (.039+x*.066,.465+v*.042,.623,.021,.026),(.058+x*.067,.466+v*.054,.662,.002,.004)],
          ["cabaaf","baabbb","d7c5aa","b7a4b0"][i%4])

m.joint("Head",(0,.831,-.321))
curve([(0,.865,-.266,.060,.080),(0,.900,-.333,.105,.099),(0,.897,-.402,.109,.084),
       (0,.873,-.474,.084,.052),(0,.864,-.55,.058,.038),(0,.861,-.584,.038,.027)],PLUM,sides=24)
curve([(0,.838,-.396,.081,.049),(0,.837,-.460,.072,.039),
       (0,.842,-.532,.048,.021),(0,.850,-.577,.031,.013)],"a59286")
bead((0,.871,-.574),(.044,.025,.022),SOOT)
for s in [-1,1]:
    # Long swept ears: thin pointed profile with a recessed amber-edged pinna.
    curve([(s*.069,.905,-.337,.033,.033),(s*.117,.915,-.301,.043,.036),
           (s*.176,.934,-.266,.047,.034),(s*.217,.95,-.22,.025,.020),
           (s*.247,.955,-.185,.003,.003)],PLUM,guide=(0,1,0))
    curve([(s*.112,.920,-.332,.007,.011),(s*.153,.935,-.298,.017,.017),
           (s*.197,.950,-.253,.012,.012),(s*.224,.954,-.218,.002,.002)],"bd8b4e",guide=(0,1,0))
    # A narrow, ember-lit eye sits beneath a swept osseous brow.
    bead((s*.084,.897,-.445),(.029,.023,.045),SOOT)
    bead((s*.101,.899,-.451),(.016,.015,.029),"ffac39","signal")
    bead((s*.111,.901,-.46),(.007,.011,.006),"4a322c","lens")
    curve([(s*.035,.914,-.499,.007,.007),(s*.075,.928,-.458,.017,.012),
           (s*.094,.936,-.405,.023,.017),(s*.099,.940,-.349,.013,.009)],"775964")
    bead((s*.029,.874,-.589),(.009,.004,.003),"282029")
    # Branched chartreuse crown; tines fork forwards, backwards and outwards.
    def sprout(path, pigment, finish):
        curve([(s*x,y,z,w,d) for x,y,z,w,d in path],pigment,finish=finish,guide=(0,0,1))
    sprout([(.057,.933,-.396,.042,.036),(.100,.987,-.372,.052,.048),
            (.17,1.031,-.320,.049,.048),(.257,1.053,-.261,.046,.038),
            (.306,1.104,-.225,.043,.038),(.316,1.169,-.196,.035,.030),
            (.299,1.233,-.170,.021,.019),(.307,1.281,-.154,.002,.003)],"a4b33b","signal")
    sprout([(.144,1.017,-.334,.031,.030),(.142,1.059,-.350,.032,.027),
            (.136,1.11,-.368,.022,.019),(.112,1.144,-.371,.002,.003)],"b5c44b","signal")
    sprout([(.234,1.045,-.272,.031,.032),(.232,1.09,-.289,.031,.028),
            (.218,1.128,-.295,.019,.015),(.226,1.166,-.305,.002,.003)],"b7c74e","signal")
    sprout([(.306,1.125,-.211,.032,.031),(.36,1.154,-.227,.032,.027),
            (.383,1.202,-.243,.023,.019),(.374,1.251,-.244,.003,.002)],"c2ce59","signal")
    sprout([(.311,1.170,-.193,.027,.027),(.289,1.199,-.127,.031,.026),
            (.264,1.248,-.098,.019,.016),(.271,1.287,-.08,.003,.003)],"c2c751","signal")
    # Layered dark horn sockets tie the luminous branches back to the skull.
    sprout([(.052,.935,-.394,.044,.041),(.076,.955,-.387,.051,.048),
            (.089,.978,-.380,.046,.045),(.105,.994,-.369,.040,.040)],"68555b","matte")

for joint, finishes in m.parts.items():
    for finish,pieces in finishes.items():
        for points,normals,colors,uv,_ in pieces:
            x,y,z=(points+m.joints[joint]).T
            uv[:,0]={"matte":.125,"lens":.5,"signal":.875}[finish]
            if joint=="Head" and finish=="signal" and np.mean(y)>.949:
                # Veins wrap each antler's circumference; purple at the root,
                # olive in recesses and yellow-green along upper ridges and tines.
                height=np.clip((y-.948)/.275,0,1)
                ridges=.5+.5*np.cos(3.2*np.arctan2(normals[:,2],normals[:,0])+y*12+z*9)
                glow=np.clip(.47*height+.46*ridges+.12*np.maximum(normals[:,1],0),0,1)
                colors[:,:3]=rgb("728331")+(rgb("e0df65")-rgb("728331"))*glow[:,None]
                uv[:,1]=.16+.52*glow
            elif finish=="signal":
                uv[:,1]=.73
            else:
                grain=.94+.05*np.cos(z*49+x*37+y*27)*np.sin(y*48-z*24)
                colors[:,:3]*=grain[:,None]

shade_recesses(m)
m.save("wild-fissionhorn-cf")
