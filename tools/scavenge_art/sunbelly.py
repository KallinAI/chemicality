"""Sunbelly: an apricot axolotl with coral branchiae and a sun in its belly."""
import math

import numpy as np

from field_finish import shade_recesses
from sculpt import Model, TAU, rgb, unit


def ellipsoid(model, center, radii, color, finish="matte", detail=24):
    model.orb(center, radii, color, sides=detail, rings=max(9, detail // 2), finish=finish)


def eye(model, center, normal, width, height, iris, rim):
    """A domed cornea and tapered iris set into a ringed socket."""
    n = unit(normal)
    u = unit(np.cross(n, (0, 1, 0)))
    v = np.cross(u, n)
    c = np.asarray(center)
    rings = []
    for size, bulge in [(1, -.10), (.93,.03), (.81,.14), (.64,.24), (.44,.30), (.045,.32)]:
        ring=[]
        for a in np.linspace(0, -TAU, 32, endpoint=False):
            ring.append(c + u*width*size*math.cos(a) + v*height*size*math.sin(a) + n*width*bulge)
        rings.append(ring)
    model.loft(rings, rim, bands=[rim,"58452f",iris,iris,"211d1c"], finish="lens")
    ellipsoid(model,c + n*width*.32 - u*width*.19 + v*height*.20,(width*.13,)*3,"fff3d2","lens",14)


def finish_model(model, species):
    for surfaces in model.parts.values():
        for finish, parts in surfaces.items():
            for _, _, _, uv, _ in parts:
                uv[:, 0] = {"matte": .125, "lens": .5, "signal": .875}[finish]
                if finish=="signal":
                    uv[:, 1] = .72
    shade_recesses(model)
    model.save("wild-"+species)


def build():
    m=Model()
    skin="ed925d"
    belly="ffe1a3"
    ellipsoid(m,(0,.349,.035),(.285,.261,.319),skin,detail=38)
    # The bright central ember has a honey-colored outer membrane and eight pale rays.
    ellipsoid(m,(0,.300,-.162),(.220,.184,.127),"f8bd55",detail=32)
    ellipsoid(m,(0,.291,-.248),(.128,.112,.053),"ffb932","signal",32)
    ellipsoid(m,(0,.29,-.288),(.059,.055,.027),"fff4af","signal")
    for i in range(8):
        a=TAU*i/8
        path=[]
        for d,r in [(.018,.015),(.049,.013),(.076,.007),(.101,.002)]:
            x=d*math.cos(a); y=.291+d*math.sin(a)
            z=-.248-.053*math.sqrt(max(0,1-(x/.128)**2-((y-.291)/.112)**2))-.002
            path.append((x,y,z,r,r*.62))
        m.sweep(path,"fff2a1",sides=9,finish="signal")
    for side in [-1,1]:
        for hind in [False,True]:
            x=side*(.182 if hind else .188); z=.206 if hind else -.104
            m.joint("Leg%s%d"%("L" if side<0 else "R",hind),(x,.32,z))
            m.sweep([(x,.356,z,.083,.090),(side*.257,.287,z+.016,.095,.094),
                     (side*(.303 if hind else .269),.21,z+.036,.082,.079),
                     (side*.298,.139,z-.008,.047,.050),(side*.322,.085,z-.079,.055,.053)],skin,sides=22)
            for j in range(3):
                toe=side*(.284+j*.037)
                m.sweep([(side*.321,.099,z-.061,.032,.028),
                         (toe,.069,z-.109,.032,.023),(toe+side*(j-1)*.017,.042,z-.154+abs(j-1)*.012,.024,.019),
                         (toe+side*(j-1)*.022,.041,z-.17+abs(j-1)*.012,.009,.009)],"e98c56",sides=16)
        m.group="Body"
        for j in range(5):
            z=-.08+j*.063
            ellipsoid(m,(side*(.249-.027*abs(j-2)),.400+.012*math.cos(j),z),(.017,.014,.018),"ffe7aa",detail=12)
    m.joint("Head",(0,.482,-.151))
    ellipsoid(m,(0,.556,-.180),(.309,.203,.224),skin,detail=44)
    ellipsoid(m,(0,.491,-.207),(.289,.125,.201),"ffe0a7",detail=40)
    m.sweep([(-.186,.504,-.359,.003,.003),(-.115,.481,-.391,.007,.005),
             (0,.484,-.405,.009,.005),(.115,.481,-.391,.007,.005),(.186,.504,-.359,.003,.003)],"a14f43",sides=14)
    for side in [-1,1]:
        eye(m,(side*.157,.576,-.374),(side*.38,.06,-1),.061,.062,"eca44b","d99561")
        ellipsoid(m,(side*.077,.544,-.395),(.010,.007,.009),"8c5142",detail=12)
        # Curved gill stalks branch into three serrated coral fans on each cheek.
        for j in range(3):
            ang=math.radians(23 + j*37)
            root=np.array((side*.236,.568+j*.016,-.096+j*.050))
            radial=np.array((side*math.sin(ang), math.cos(ang),.34))
            toward=np.array((side*math.cos(ang),-math.sin(ang),.08))
            def stem(t):
                return root+radial*(.268*t)+np.array((side*.030*t*t,.06*t*t,.038*t*t))
            m.sweep([(*stem(t),.031*(1-t)+.003,.024*(1-t)+.003) for t in np.linspace(0,1,9)],
                    "dc6b5e",sides=14)
            for k in range(7):
                t=.12+k*.112
                for sign in [-1,1]:
                    at=stem(t); width=.063*math.sin(math.pi*t)**.65
                    end=at+toward*sign*width+radial*.047
                    mid=(end+at)/2
                    m.sweep([(*at,.012,.014),(*mid,.014,.014),(*end,.002,.003)],"d85459",sides=10)
        for j in range(6):
            x=side*(.044+j*.028);z=-.298+.031*(j%2)
            y=.556+.203*math.sqrt(max(0,1-(x/.309)**2-((z+.18)/.224)**2))
            ellipsoid(m,(x,y,z),(.011,.006,.014),"fff0b0",detail=12)
    m.joint("Tail",(0,.35,.248))
    # A tall, curling fin, compressed across its width and flame-streaked along its length.
    path=[(0,.33,.18,.127,.094),(.05,.34,.34,.121,.14),(.101,.405,.45,.098,.19),
          (.145,.522,.50,.071,.17),(.146,.644,.49,.057,.129),(.125,.751,.436,.045,.092),
          (.096,.838,.38,.025,.050),(.105,.898,.394,.008,.012),(.131,.905,.423,.002,.002)]
    m.sweep(path,"e88150",sides=36)
    for s in [-1,1]:
        for j,shade in enumerate(["ffe58d","ed945d","ffd18c"]):
            stripe=[]
            for k,(x,y,z,w,h) in enumerate(path[1:-1]):
                offset=(j-1)*.32
                stripe.append((x+s*(w*.90),y+offset*h,z-.018+j*.016,
                               .003 if k in (0,5) else .010,.007))
            m.sweep(stripe,shade,sides=10)
    finish_model(m,"sunbelly")


if __name__ == "__main__":
    build()
