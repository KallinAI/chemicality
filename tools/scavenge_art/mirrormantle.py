"""Mirrormantle, a violet glass scarab carrying two high prismatic wing cases."""
import math
import numpy as np
from sculpt import rgb, unit
from faceted_scutes import PlateStudio

m=PlateStudio()


def crystal(root, tip, width, height, normal, seed, warm=False):
    """Cut a lance-shaped gem. Each face has a mineral band and a separate glint."""
    root,tip=np.array(root),np.array(tip)
    axis=unit(tip-root)
    across=unit(np.cross(normal,axis)); up=np.cross(axis,across)
    rings=[]
    for t,w,h in [(0,.15,.14),(.15,.75,.54),(.37,1,1),(.65,.90,.81),(.85,.50,.47),(1,.015,.015)]:
        center=root+(tip-root)*t+up*height*.45*math.sin(math.pi*t)
        ring=[]
        for a in np.arange(7)*math.tau/7+.23:
            ring.append(center+across*math.cos(a)*w*width+up*math.sin(a)*h*height)
        rings.append(ring)
    pieces=m.parts[m.group]["lens"]; k=len(pieces)
    m.loft(rings,"a589c9",finish="lens",flat=True)
    for p,n,c,_,_ in pieces[k:]:
        q=p+m.joints[m.group]-root
        t=q@axis/np.linalg.norm(tip-root)
        x=q@across/width
        reflect=np.clip(.46+.31*(n@up)+.24*np.sin((n@across)*6+seed)+.10*x,0,1)
        tone=rgb("563b75")+(rgb("c9acd9")-rgb("563b75"))*reflect[:,None]
        twinkle=np.clip(.4*np.cos(t*35+x*8+seed)+.6*(n@up),0,1)
        tint=rgb("e8b29f" if warm else "d0c6f5")
        c[:,:3]=tone+(tint-tone)*twinkle[:,None]
    # Cracks bridge adjoining faces in a fan. Interpolation between ridges
    # keeps the mother-of-pearl on the gem even at the steep forewing angle.
    if height>.042:
        for i,edge in [(1,1),(2,0),(2,2),(3,1),(3,3)]:
            a,b,c,d=rings[i][edge],rings[i][edge+1],rings[i+1][edge],rings[i+1][edge+1]
            rail=[]
            for f in np.linspace(.05,.95,8):
                v=.09+.79*f+.035*math.sin(f*11+seed)
                point=(a*(1-v)+b*v)*(1-f)+(c*(1-v)+d*v)*f
                radius=.0013+.0018*math.sin(math.pi*f)
                rail.append((*(point+up*.003),radius,radius))
            m.stroke(rail,"e3c3b5" if (i+edge)%2 else "a8bee4",finish="lens",sides=6)
    # Raised silver-gold inclusions are laid along two adjoining crystal facets.
    for edge in [1,2]:
        thread=[]
        for j,ring in enumerate(rings):
            rr=.002+.003*math.sin(j*math.pi/(len(rings)-1))
            thread.append((*(np.array(ring[edge])+up*.002),rr,rr))
        m.stroke(thread,"efd2b1" if warm else "c6b5e6",finish="alloy",sides=6)


m.form([(-.229,.315,.091,.080),(-.151,.358,.164,.117),(.020,.350,.199,.142),
        (.171,.347,.183,.131),(.282,.309,.125,.090),(.371,.285,.027,.042)],"4d3c58")
for j in range(5):
    z=-.111+.08*j
    m.oval((0,.280,z),(.165-.011*abs(j-2),.060,.049),"6a536d")
# Six tapering legs with a keeled amethyst cuisse and sharply recurved tarsus.
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.143,.044,.223]):
        x=s*.13; toe=s*(.308+.034*(j==1))
        bend=(j-1)*.101
        m.joint("Leg"+side+str(j),(x,.319,z))
        m.stroke([(x,.322,z,.047,.044),(s*.221,.325,z+bend*.40,.046,.048),
                  (toe,.210,z+bend,.033,.036),(toe+s*.038,.14,z+bend-.015,.022,.024),
                  (toe+s*.049,.065,z+bend-.055,.014,.018),(toe+s*.037,.014,z+bend-.079,.002,.003)],
                 "57415c",sides=10,bands=["49364f","715574","554058","7e6385","4f3952"])
        crystal((s*.165,.342,z),(toe+s*.017,.221,z+bend),.054,.034,(s*.72,.69,-.27),2+j)
        crystal((toe,.228,z+bend),(toe+s*.056,.103,z+bend-.035),.028,.022,(s*.65,.18,-.71),j+1)
    m.joint("Wing"+side,(s*.105,.430,-.111))
    # The high leading edge makes a cathedral arch when both elytra are closed.
    crystal((s*.102,.397,-.189),(s*.176,.704,.279),.121,.069,(s*.71,.70,-.09),3,True)
    crystal((s*.146,.361,-.042),(s*.257,.565,.358),.095,.050,(s*.89,.41,.10),12)
    crystal((s*.132,.344,.094),(s*.206,.450,.410),.087,.053,(s*.78,.61,.14),8)
    crystal((s*.099,.349,.192),(s*.157,.397,.454),.067,.043,(s*.64,.74,.16),5,True)
m.group="Body"
for j in range(5):
    z=-.033+.070*j
    crystal((0,.408,z),(.013*math.sin(j),.580+.059*math.sin(.65*j),z+.090),
            .060-.003*j,.047,(0,.55,-.81),j)
m.joint("Head",(0,.335,-.181))
m.form([(-.377,.277,.053,.037),(-.347,.299,.100,.066),(-.285,.327,.140,.098),
        (-.218,.352,.153,.100),(-.158,.360,.105,.088)],"64516d")
for s in [-1,1]:
    m.eye((s*.099,.335,-.320),(s*.71,.12,-.69),.051,.050,"f1dcff","8a688d",pupil="fff4fe")
    m.oval((s*.116,.349,-.348),(.014,.012,.012),"fff5ff","signal",12)
    crystal((s*.048,.398,-.246),(s*.153,.386,-.339),.043,.033,(s*.35,.84,-.39),s,True)
    m.stroke([(s*.080,.286,-.329,.032,.037),(s*.105,.257,-.391,.029,.030),
              (s*.102,.212,-.422,.018,.020),(s*.082,.185,-.434,.002,.004)],
             "654b64",finish="alloy",sides=10)
    m.stroke([(s*.098,.365,-.295,.015,.017),(s*.154,.407,-.350,.012,.013),
              (s*.174,.462,-.363,.008,.009),(s*.167,.497,-.350,.001,.002)],"9b79a2",sides=9)
for s in [-1,1]:
    m.scute((s*.026,.414,-.212),(s*.084,.355,-.352),.048,.026,(s*.49,.60,-.63),
            ("604a70","9c7caa","d0b1cc","d3b999"),finish="lens")
    m.ink([(s*.036,.307,-.358,.002),(s*.059,.315,-.351,.006),
           (s*.069,.317,-.343,.002)],(s*.39,.24,-.89),"35293a")
    m.ink([(s*.060,.373,-.324,.003),(s*.093,.385,-.310,.010),
           (s*.126,.381,-.289,.007),(s*.142,.369,-.264,.002)],(s*.6,.43,-.67),"d2afc4")
m.write("mirrormantle")
