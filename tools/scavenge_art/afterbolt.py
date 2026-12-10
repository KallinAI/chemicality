"""Afterbolt, a needle-billed bird with upswept obsidian wings and copper flight vanes."""
import math
import numpy as np
from sculpt import TAU, rgb, unit
from terrestrial_studio import Studio

m=Studio()
def vane(a,b,w,normal,seed):
    a,b=np.array(a),np.array(b);d=unit(b-a)
    u=unit(np.cross(normal,d));v=np.cross(d,u);rings=[]
    for t,k in [(.01,.23),(.15,.74),(.39,1),(.65,.82),(.84,.49),(.96,.15),(1,.012)]:
        c=a+(b-a)*t+v*w*.28*math.sin(math.pi*t)
        rings.append([c+u*w*k*math.cos(h)+v*w*.23*k*math.sin(h) for h in np.arange(14)*TAU/14])
    batch=m.parts[m.group]["alloy"];first=len(batch);m.loft(rings,"513746",finish="alloy")
    for p,_,col,_,_ in batch[first:]:
        rel=p+m.joints[m.group]-a;t=np.clip(rel@d/np.linalg.norm(b-a),.01,1)
        width=np.interp(t,[.01,.15,.39,.65,.84,.96,1],[.23,.74,1,.82,.49,.15,.012])*w
        x=rel@u/width
        edge=np.clip((abs(x)-.52)*2.6+.16*t+.12*np.sin(33*t+seed),0,1)
        col[:,:3]=rgb("513849")+(rgb("e6a13c")-rgb("513849"))*edge[:,None]
m.form([(-.191,.451,.041,.056),(-.120,.447,.094,.102),(-.032,.432,.126,.131),
        (.091,.409,.104,.099),(.222,.386,.073,.061),(.306,.379,.015,.020)],"66505a")
for k in range(12):
    a=k*TAU/12
    x,z=math.sin(a),math.cos(a)
    vane((.078*x,.483,.065*z),(.117*x,.345,.107*z+.12),.044,(x,.24,z),k)
m.joint("Tail",(0,.386,.207))
for k in range(-3,4):
    vane((k*.012,.393,.161),(k*.044,.210-.017*(3-abs(k)),.626-.033*abs(k)),.035,
         (0,1,.28),k)
for s,side in [(-1,"L"),(1,"R")]:
    m.joint("Wing"+side,(s*.079,.473,.026))
    # Flight feathers are raised along a diagonal over the back. Shorter coverts
    # bridge the shoulder and the primaries, keeping a deep V in rear silhouette.
    for row,(count,span) in enumerate([(8,.402),(7,.291),(5,.176)]):
        for k in range(count):
            f=k/(count-1)
            x=s*(.078+.074*f+.014*row);y=.458+.104*f+.013*row;z=-.037+.171*f
            vane((x,y,z),(x+s*span*(.38+.25*f),y+span*(.87-.36*f),z+span*(.38+.52*f)),
                 .046+.003*row,(s,.29,-.30),k+row)
m.joint("Head",(0,.486,-.118))
m.form([(-.293,.478,.024,.021),(-.258,.494,.063,.049),(-.203,.515,.094,.066),
        (-.142,.523,.093,.068),(-.093,.509,.062,.051)],"6b535d")
for s in [-1,1]:
    m.eye((s*.071,.520,-.212),(s*.69,.15,-.71),.030,.022,"eeab4a","503543")
    for j in range(4):
        vane((s*(.019+.017*j),.561-.014*j,-.218),
             (s*(.071+.025*j),.706-.022*j,-.023+.028*j),.027,(s*.5,.81,-.39),j)
m.stroke([(0,.485,-.266,.040,.024),(0,.471,-.327,.026,.016),
          (0,.442,-.417,.014,.009),(0,.403,-.544,.0014,.0015)],"ce9456",
         sides=14,bands=["93714e","cc985a","815c45"])
m.write("afterbolt")
