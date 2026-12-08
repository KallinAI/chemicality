"""Sculpt Brineback's orange salt-toad form, nose toward -Z, in metres."""
import math

import numpy as np

from field_finish import shade_recesses
from sculpt import Model, TAU, rgb


SKIN = "de813c"
BELLY = "f5c87f"
AMBER = "e9a027"
LIP = "95512c"
EYE = "34251e"
m = Model()


def oval(center, radii, color, finish="matte", sides=26):
    m.orb(center, radii, color, sides=sides, rings=16, finish=finish)


def ridge(sections, color, finish="matte"):
    m.sweep(sections, color, sides=12, finish=finish)


def salt_cluster(x, y, z, width, height, depth, rotation):
    """Short, broad salt nodules with a weathered base and fractured cream crown."""
    n = 8
    rings = []
    for scale, h in [(.78, -.16), (1, .18), (.92, .46), (.67, .79), (.31, 1)]:
        ring = []
        for j in range(n):
            a = rotation + j * TAU/n
            rim = scale*(1 + .09*math.sin(3*a + z*19))
            ring.append((x+width*rim*math.cos(a)+width*.11*h,
                         y+height*(h+.09*math.sin(2*a+rotation)*scale),
                         z-depth*rim*math.sin(a)+depth*.06*h))
        rings.append(ring)
    m.loft(rings, "c0987c", flat=True,
           bands=["ad7f63", "d7b49a", "f2d7bb", "f8e8d4"])


def throat_point(u, v, lift=0):
    # Coordinates on the exposed front of the round vocal sac.
    return (.284*u, .333+.197*v,
            -.377-.189*math.sqrt(max(.01, 1-u*u-v*v))-lift)


def build():
    # Pear-shaped back slopes up from the hindquarters to the two large brow ridges.
    oval((0,.362,.097),(.425,.304,.429),SKIN,sides=40)
    for side in [-1,1]:
        # Hind feet fold around the flanks, immediately recognizable in profile.
        x = side*.292
        m.joint("Leg%s1" % ("L" if side < 0 else "R"), (x,.273,.244))
        oval((x,.242,.275),(.177,.169,.218),"c97334")
        ridge([(x+side*.038,.271,.203,.100,.094),(x+side*.108,.185,.190,.091,.081),
               (x+side*.105,.105,.294,.047,.044),(x+side*.095,.063,.418,.038,.038)],
              "cf7634")
        oval((side*.379,.059,.352),(.075,.047,.122),"d98a49")
        for j in range(3):
            tx=side*(.341+j*.042)
            ridge([(side*.377,.066,.337,.034,.031),(tx,.046,.299,.025,.022),
                   (tx+side*.013,.026,.234+.016*abs(j-1),.013,.012)],"e39751")
            oval((tx+side*.013,.027,.231+.016*abs(j-1)),(.023,.019,.030),"e7a463",sides=14)

        m.group = "Body"
        for i in range(4):
            z=.32-i*.11
            # Dorsolateral granular glands echo the shallow arc of the salt crust.
            oval((side*(.365+.033*math.sin(i*.9)),.445+.032*i,z),
                 (.053,.052,.062),"c97336",sides=16)
        # The forelimbs support the throat, with stout elbows and flat splayed toes.
        m.joint("Leg%s0" % ("L" if side < 0 else "R"), (side*.317,.349,-.161))
        ridge([(side*.29,.370,-.17,.092,.092),(side*.36,.319,-.171,.103,.091),
               (side*.399,.239,-.200,.095,.088),(side*.370,.165,-.275,.063,.060),
               (side*.363,.093,-.330,.051,.049),(side*.352,.064,-.363,.045,.046)],SKIN)
        oval((side*.365,.067,-.363),(.088,.059,.085),"dd8a48")
        for j in range(3):
            tx=side*(.308+j*.054)
            tz=-.464+.020*(j-1)**2
            ridge([(side*.366,.068,-.362,.029,.031),(tx,.047,-.397,.028,.022),
                   (tx+side*(j-1)*.013,.032,tz,.015,.010)],"e59c58")
            oval((tx+side*(j-1)*.013,.032,tz),(.026,.022,.034),"eab271",sides=16)
        for j in range(4):
            oval((side*(.377+.018*math.sin(j)), .296+.020*(j%2),-.244+.030*j),
                 (.019,.014,.019),"f2b463",sides=12)

    m.group="Body"
    # The central crown and lower alternating rows are distinct from all sides.
    salt_cluster(0,.638,.025,.123,.134,.139,.05)
    salt_cluster(.006,.604,.224,.105,.099,.107,.43)
    salt_cluster(-.018,.535,.382,.074,.066,.081,-.12)
    for side in [-1,1]:
        for i,(x,y,z,w,h,d) in enumerate([
                (.174,.596,-.027,.095,.103,.108), (.186,.580,.153,.097,.101,.098),
                (.153,.524,.327,.080,.078,.087), (.284,.511,.274,.070,.057,.071),
                (.293,.545,.072,.074,.085,.086)]):
            salt_cluster(side*x,y,z,w,h,d,side*(.14+i*.38))
        for i in range(12):
            z = -.10+i*.044
            x = math.sqrt(max(.02,1-((z-.097)/.429)**2))*.414
            y = .365+.043*math.sin(i*1.9)
            oval((side*x,y,z),(.010,.008,.011),"ecc47f",sides=10)

    m.joint("Head",(0,.433,-.237))
    oval((0,.485,-.271),(.357,.191,.237),SKIN,sides=38)
    # Belly sac with pale rim and a warm translucent-looking centre.
    oval((0,.318,-.348),(.309,.208,.175),"ddaa6c")
    start=len(m.parts["Head"]["matte"])
    oval((0,.333,-.377),(.284,.197,.189),BELLY,sides=48)
    for points,_,colors,uv,_ in m.parts["Head"]["matte"][start:]:
        x,y,z=(points+m.joints["Head"]).T
        centre=np.clip((-.393-z)/.175,0,1)
        glow=np.clip(centre*(1-np.abs((y-.333)/.197)*.22),0,1)[:,None]
        colors[:,:3] = rgb("edc391")+(rgb("f7b739")-rgb("edc391"))*glow
    # Fine branching veins wrap with the sac instead of sitting on a flat disk.
    branches=[[(0,-.24),(-.15,-.14),(-.22,.03),(-.42,.09),(-.55,.27)],
              [(-.22,.03),(-.13,.21),(-.23,.36),(-.18,.57)],
              [(-.42,.09),(-.54,-.02),(-.71,.04)],
              [(0,-.24),(.17,-.15),(.27,.01),(.44,.07),(.57,.27)],
              [(.27,.01),(.18,.20),(.27,.37),(.23,.57)],
              [(.44,.07),(.58,-.055),(.74,.00)],
              [(0,-.24),(.017,-.41),(-.13,-.55)]]
    for branch in branches:
        sections=[]
        for j,(u,v) in enumerate(branch):
            r=.0035 if j<len(branch)-1 else .001
            sections.append((*throat_point(u,v,.002),r,r))
        ridge(sections,"ffe79a","signal")
    for side in [-1,1]:
        # Raised orbital hood: the iris and glossy pupil look forwards and slightly out.
        cx=side*.204
        oval((cx,.547,-.366),(.136,.136,.132),"d77731")
        direction = np.array((side*.38,.07,-.920))
        across=np.array((.925,0,side*.381))
        up=np.cross(across,direction)
        eye=np.array((side*.225,.558,-.451))
        rings=[]
        for width,height,relief in [(.098,.090,.029),(.094,.082,.035),(.082,.073,.041),
                                    (.065,.059,.052),(.046,.041,.059),(.016,.014,.063)]:
            ring=[]
            for j in range(36):
                a = -TAU*j/36
                ring.append(eye+across*(width*math.cos(a))+up*(height*math.sin(a))+direction*relief)
            rings.append(ring)
        m.loft(rings,EYE,finish="lens",bands=["b8692b","6b4723","e6a232","f2b64a",EYE])
        oval(eye+direction*.066+across*(-.017)+up*.017,(.012,.011,.008),"fff1c8", "lens",sides=16)
        # Small sockets and swept marbling tie the eyes into the muzzle.
        for j in range(4):
            oval((side*(.298+.011*math.cos(j)),.493-.010*j,-.397+.023*j),
                 (.012,.013,.013),"f8bd6c",sides=12)
        oval((side*.083,.500,-.494),(.013,.009,.009),"935b30",sides=12)
        lip=[]
        for j in range(25):
            x = .331*j/24
            y = .471-.025*math.sin(x/.331*math.pi)**2+.003*math.cos(x/.331*TAU)
            jaw = -.271-.237*math.sqrt(max(0, 1-(x/.357)**2-((y-.485)/.191)**2))
            sac = -.377-.189*math.sqrt(max(0, 1-(x/.284)**2-((y-.333)/.197)**2))
            orbit = -.366-.132*math.sqrt(max(0, 1-((x-.204)/.136)**2-((y-.547)/.136)**2))
            r=.0055*(1-.7*(j/24)**5)
            lip.append((side*x,y,min(jaw,sac,orbit)-.002,r,r))
        ridge(lip,LIP)
    salt_cluster(0,.646,-.205,.077,.064,.078,.28)
    for side in [-1,1]:
        salt_cluster(side*.134,.641,-.175,.060,.054,.069,side*.66)

    for joint,surfaces in m.parts.items():
        for finish,pieces in surfaces.items():
            for points,_,colors,uv,_ in pieces:
                if finish=="matte" and np.array_equal(colors[0,:3],rgb(SKIN)):
                    x,y,z=(points+m.joints[joint]).T
                    # Blotchy ochre mantle and scattered shallow cream freckles.
                    marble=.5+.5*np.sin(z*36 + np.sin(x*37)*1.8 + y*18)
                    spots=np.clip((np.cos(z*93+np.sin(x*46))*np.cos(y*87+x*16)-.60)*3,0,1)
                    colors[:,:3]*=(.91+.12*marble[:,None])
                    colors[:,:3]+=(rgb("f7ba67")-colors[:,:3])*spots[:,None]*.57
                uv[:,0]={"matte":.125,"lens":.5,"signal":.875}[finish]
                if finish=="signal":
                    uv[:,1]=.52
    shade_recesses(m)
    m.save("wild-brineback")


if __name__=="__main__":
    build()
