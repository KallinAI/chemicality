"""A night owl with luminous eclipse eyes, long upturned brows and blue-tipped, gilded wings."""
import math
import numpy as np
from sculpt import rgb, unit
from terrestrial_studio import Studio
from woodland_shapes import finish

m=Studio()
def plume(base,tip,width,n,dark,light,shaft=False):
    """Fold each vane out of two independently lit webs around a raised, tapering rachis."""
    base,tip=np.array(base),np.array(tip)
    axis=unit(tip-base);across=unit(np.cross(n,axis));out=unit(np.cross(axis,across))
    rings=[]
    for t in np.linspace(.003,.997,13):
        flare=math.sin(math.pi*t)**.76
        center=base+(tip-base)*t+out*.27*width*flare
        ring=[]
        for x,y in [(1,0),(.65,.18),(.25,.32),(0,.49),(-.34,.27),(-.74,.09),(-1,-.04),(-.55,-.18),(0,-.28),(.64,-.16)]:
            ring.append(center+across*width*flare*x+out*width*flare*y)
        rings.append(ring)
    start=len(m.parts[m.group]["matte"])
    m.loft(rings,dark)
    for p,_,c,_,_ in m.parts[m.group]["matte"][start:]:
        rel=p+m.joints[m.group]-base;t=np.clip(rel@axis/np.linalg.norm(tip-base),0,1)
        x=rel@across/width
        w=np.clip(.05+.79*t**2+.12*np.cos(13*t+2*x)+.09*np.sin(31*t-3*x),0,1)
        c[:,:3]=rgb(dark)+(rgb(light)-rgb(dark))*w[:,None]
    if shaft:
        path=[]
        for t in np.linspace(.08,.90,9):
            r=.001+.0035*(1-t)
            p=base+(tip-base)*t+out*width*.78*math.sin(math.pi*t)**.8
            path.append((*p,r,r))
        m.stroke(path,"b48a67",finish="alloy",sides=6)

m.form([(-.19,.42,.067,.081),(-.125,.447,.165,.175),(-.004,.441,.193,.203),
        (.144,.432,.162,.157),(.275,.409,.074,.082)],"443449")
for row in range(3):
    for j in range(13):
        a=(j+.4*row)*math.tau/13;x,z=math.sin(a),math.cos(a)
        start=(x*(.202-.004*row),.480+.049*row,.005+z*.215)
        tip=(x*(.210+.007*row),.302+.055*row,.004+z*.201)
        plume(start,tip,.061,(x,.18,z),"42324d","806478")
for s,side in [(-1,"L"),(1,"R")]:
    m.joint("Wing"+side,(s*.144,.536,.031))
    # A bowed leading edge frames three tiers of feathers. Outer primaries
    # droop sharply into blue flame shapes, leaving clear gaps at their ends.
    for row,(count,length,width) in enumerate([(8,.412,.061),(7,.273,.058),(7,.155,.055)]):
        for j in reversed(range(count)):
            t=j/(count-1)
            sx=.141+.275*t
            sy=.528+.112*math.sin(math.pi*t)+.057*row-.054*t
            sz=-.052+.136*t
            end=(s*(sx+length*(.43+.23*t)),sy-length*(.54+.37*t),sz+length*(.69-.37*t))
            plume((s*sx,sy,sz),end,width,(s*.49,.78,-.21),
                  ["3f324d","514057","634b5d"][row],
                  ["377bd7","575089","987767"][row],shaft=row>=1 and j%2==0)
    m.joint("Leg"+side+"0",(s*.09,.300,.022))
    x=s*.09
    m.stroke([(x,.327,.037,.052,.055),(x,.227,.050,.047,.041),(x,.185,.007,.034,.037)],
             "67515c",bands=["483748","9f7971"])
    for toe in [-1,0,1,2]:
        drift=(toe if toe!=2 else 0)*.042;reach=-.09 if toe!=2 else .083
        m.stroke([(x,.185,.004,.023,.025),(x+drift*.60,.167,reach*.44,.023,.021),
                  (x+drift,.139,reach,.017,.017),(x+drift*1.04,.105,reach*.99,.010,.011),
                  (x+drift*.98,.092,reach*.78,.002,.002)],"bea094",
                 bands=["795b60","bda496","d3c0a6","745c62"])
m.group="Body"
for k in range(12):
    a=(k+.5)*math.tau/12
    dx,dz=math.sin(a),math.cos(a)
    plume((dx*.162,.583,-.014+dz*.172),(dx*.207,.433,-.004+dz*.208),
          .059,(dx,.28,dz),"4d3c54","ae8f96")
m.joint("Tail",(0,.421,.194))
for j in range(-3,4):
    plume((j*.026,.441,.153),(j*.061,.249+.012*abs(j),.493-.030*abs(j)),
          .050,(0,.9,.23),"49374e","526397",j%2==0)
m.joint("Head",(0,.536,-.091))
head=[(-.306,.585,.042,.052),(-.265,.601,.132,.111),(-.173,.612,.172,.134),
      (-.085,.608,.170,.122),(-.006,.591,.133,.093),(.044,.574,.055,.058)]
m.form(head,"514053")
for s in [-1,1]:
    n=unit((s*.45,.10,-.89));center=np.array([s*.090,.616,-.243]);center+=n*.027
    u=unit(np.cross([0,1,0],n));v=unit(np.cross(n,u))
    for j in range(3):
        base=(s*(.026+.027*j),.654-.007*j,-.272+.012*j)
        plume(base,(s*(.142+.020*j),.698-.014*j,-.149+.014*j),.032,
              (s*.51,.44,-.72),"4d364d","b08a80",True)
    for j in range(14):
        a=j*math.tau/14
        point=center+(u*math.cos(a)+v*math.sin(a))*.064
        tip=point+(u*math.cos(a)*.043+v*math.sin(a)*.052)+n*.002
        plume(point,tip,.023,n,"53354d","bd9f89")
    for radius,d,col,fin in [(.059,.005,"6a4865","lens"),(.047,.015,"a55fa0","lens"),(.032,.022,"ffdaff","signal")]:
        rings=[]
        for r,h in [(1,0),(.76,.005),(.29,.010)]:
            rings.append([center+n*(d+h)+radius*r*(u*math.cos(a)+v*math.sin(a)) for a in np.arange(28)*math.tau/28])
        m.loft(rings,col,finish=fin)
    for j in range(3):
        plume((s*(.028+.028*j),.670-.008*j,-.245),
              (s*(.092+.043*j),.775+.020*j,-.102+.029*j),.029,(s*.38,.60,-.67),"564158","b18b78",True)
    for j in range(6):
        a=j*.28+.33
        plume((s*.143*math.sin(a),.682-.018*j,-.113+.107*math.cos(a)),
              (s*.188*math.sin(a),.592-.022*j,-.030+.162*math.cos(a)),
              .045,(s,.23,.31),"523e56","88677c")
for row in range(2):
    for j in range(8):
        a=(j-3.5+row*.31)*.34
        dx,dz=math.sin(a),math.cos(a)
        plume((dx*.158,.661-.043*row,-.091+dz*.144),
              (dx*.185,.566-.048*row,-.047+dz*.161),.046,(dx,.32,dz),
              "4e3b54","92788d")
m.stroke([(0,.601,-.277,.044,.033),(0,.587,-.313,.038,.033),
          (0,.555,-.333,.024,.029),(0,.528,-.330,.005,.006)],"b59b91",
         bands=["776576","b4a095","795f6c"])
finish(m,"rhenowl")
