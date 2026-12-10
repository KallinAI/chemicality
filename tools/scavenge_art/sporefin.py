"""Sporefin's lantern mushroom, speckled turquoise skin and broad caudal paddle."""
import math
import numpy as np

from sculpt import Model, TAU, rgb
from sunbelly import ellipsoid, eye, finish_model


def mushroom(m, origin, scale):
    local = np.array(origin)
    def at(x,y,z):
        return local + np.array([x,y,z])*scale
    # The luminous lamellae flare from the stalk and curl up under the teal rim.
    m.sweep([(*at(0,0,0),.036*scale,.031*scale),(*at(.005,.055,0),.035*scale,.034*scale),
             (*at(.008,.107,.004),.045*scale,.039*scale),(*at(.009,.146,.004),.085*scale,.074*scale)],
            "afcc68",sides=24)
    rings=[]
    for y,r in [(.117,.026),(.124,.075),(.141,.133),(.151,.145),(.169,.136),(.193,.10),(.208,.061),(.211,.012)]:
        ring=[]
        for a in np.linspace(0,TAU,48,endpoint=False):
            scallop=1+.033*math.sin(a*12)
            ring.append(at(.009+r*scallop*math.cos(a),y+.013*math.sin(a)*r/.14,-r*.83*scallop*math.sin(a)))
        rings.append(ring)
    m.loft(rings,"308d81",bands=["d6dc88","b8d180","7ac6ab","2c8679","309381","51aa87","64b18a"])
    for j in range(20):
        a=j*TAU/20; dx=math.cos(a);dz=-.83*math.sin(a)
        m.sweep([(*at(.005+dx*.027,.094,dz*.027),.003*scale,.003*scale),
                 (*at(.006+dx*.053,.119,dz*.053),.005*scale,.004*scale),
                 (*at(.008+dx*.096,.130,dz*.096),.004*scale,.004*scale),
                 (*at(.009+dx*.128,.14+.012*math.sin(a),dz*.128),.001*scale,.002*scale)],
                "d8df8e",finish="signal",sides=8)


def build():
    m=Model()
    teal="3f9e90"
    ellipsoid(m,(0,.266,.093),(.191,.155,.329),teal,detail=36)
    ellipsoid(m,(0,.222,.039),(.172,.114,.243),"a7cbbc",detail=32)
    for side in [-1,1]:
        for hind in [0,1]:
            x=side*(.133 if hind else .149); z=.250 if hind else -.121
            m.joint("Leg%s%d"%("L" if side<0 else "R",hind),(x,.259,z))
            m.sweep([(x,.271,z,.077,.064),(side*.202,.229,z+.024,.075,.066),
                     (side*.252,.168,z+.056,.056,.051),(side*.261,.115,z+.007,.045,.04),
                     (side*.281,.058,z-.064,.034,.029)],teal,sides=20)
            for j in range(3):
                toe=side*(.282+.042*(j-1)); tz=z-.128+abs(j-1)*.01
                m.sweep([(side*.281,.065,z-.057,.024,.024),(toe,.037,tz+.023,.016,.013),
                         (toe+side*.011*(j-1),.024,tz,.011,.008)],"65bcab",sides=12)
                ellipsoid(m,(toe+side*.011*(j-1),.025,tz),(.016,.012,.020),"8bcec0",detail=14)
        m.group="Body"
        # Broken rows of bioluminescent pore spots beneath a dark teal stripe.
        for j in range(9):
            z=-.136+j*.058
            for row in range(2):
                y=.289+.042*row+.01*math.cos(1.8*j)
                x=.191*math.sqrt(max(.02,1-((z-.093)/.329)**2-((y-.266)/.155)**2))
                r=.006+.004*(j%3)
                ellipsoid(m,(side*x,y,z),(.006,r,r*1.2),"c0dc7e" if row else "92bf9e",detail=10)
    mushroom(m,(0,.404,.024),1.03)
    mushroom(m,(-.068,.377,.192),.43)
    mushroom(m,(.073,.368,.211),.32)

    m.joint("Head",(0,.296,-.148))
    ellipsoid(m,(0,.322,-.225),(.201,.139,.194),teal,detail=38)
    ellipsoid(m,(0,.283,-.272),(.185,.093,.167),"b9d8c4",detail=32)
    for s in [-1,1]:
        ellipsoid(m,(s*.124,.351,-.274),(.083,.103,.089),"56afa0",detail=24)
        eye(m,(s*.132,.361,-.344),(s*.39,.08,-1),.067,.072,"d2cf5d","58ab98")
        ellipsoid(m,(s*.054,.324,-.409),(.009,.008,.007),"35665a",detail=12)
        for j in range(5):
            x=s*(.043+.025*j); z=-.239-.038*math.sin(j*1.26)
            y=.322+.139*math.sqrt(max(.03,1-(x/.201)**2-((z+.225)/.194)**2))
            ellipsoid(m,(x,y,z),(.010,.005,.013),"b8d884",detail=12)
    mouth=[]
    for x in np.linspace(-.134,.134,21):
        y=.28+.012*(x/.134)**2
        z=-.272-.167*math.sqrt(max(.01,1-(x/.185)**2-((y-.283)/.093)**2))
        mouth.append((x,y,z-.002,.003,.003))
    m.sweep(mouth,"466e61",sides=10)

    m.joint("Tail",(0,.255,.315))
    # Crooked trunk grows into a flattened, luminous leaf-shaped paddle.
    path=[(0,.252,.212,.129,.09),(.027,.246,.336,.119,.095),
          (.077,.214,.444,.083,.078),(.155,.169,.518,.054,.050),
          (.238,.131,.519,.056,.034),(.302,.115,.453,.072,.038),
          (.311,.111,.372,.080,.041),(.279,.127,.300,.067,.033),
          (.241,.152,.265,.042,.024),(.178,.166,.246,.004,.004)]
    m.sweep([(x, y, z, thickness, width) for x, y, z, width, thickness in path],
            teal, guide=(0,1,0), sides=28)
    # Countershade each tail section from a dark rim to mint and pale gold.
    for points,normals,colors,uv,_ in m.parts["Tail"]["matte"]:
        pos=points+m.joints["Tail"];x,y,z=pos.T
        fin=np.clip((x-.157)/.13,0,1)
        light=fin*np.clip((.53-z)/.22,0,1)*np.clip(.55+.5*normals[:,1],0,1)
        colors[:,:3]=rgb("378f85")+(rgb("c9df82")-rgb("378f85"))*light[:,None]
    for j in range(3):
        dx=.018*(j-1)
        m.sweep([(.175,.207,.51,.003,.003),(.246+dx,.165,.496,.006,.005),
                 (.296+dx,.155,.435,.004,.005),(.293+dx,.151,.376,.003,.003),
                 (.270+dx,.155,.327,.002,.002)],"c4de81",sides=10,finish="signal")
    finish_model(m,"sporefin")


if __name__=="__main__":
    build()
