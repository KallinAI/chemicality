"""Etchweaver suspends a double curve of acid-tipped, beetle-green blades above its violet throat."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from faceted_scutes import PlateStudio
from sculpt import TAU, unit, rgb
from woodland_shapes import finish

m = PlateStudio()
# Coordinates run from the tail fan to the jaw. The turning radius opens up at
# the shoulder so the two coils still read as distinct shapes from three quarters.
knots = np.array([
    [.08,.116,-.16,.010], [.01,.110,.12,.037], [-.09,.174,.30,.046],
    [-.16,.274,.23,.054], [-.13,.342,-.01,.063], [-.04,.406,-.24,.070],
    [.06,.512,-.28,.071], [.11,.583,-.13,.066], [.09,.627,.14,.061],
    [.02,.695,.24,.060], [-.033,.797,.17,.065], [-.043,.842,-.065,.071]])
curve = PchipInterpolator(np.arange(len(knots)), knots)
derivative = curve.derivative()
plates = [
    ("243938","315b55","33ae9c","c4ee36"),
    ("472d51","61455f","b68f70","e6f34a"),
    ("213e41","326563","4da092","d6e846")]

def frame(t):
    p = curve(t)
    forward = unit(derivative(t)[:3])
    flank = unit(np.cross(forward, [.12,1,.02]))
    top = unit(np.cross(flank, forward))
    return p[:3],p[3],forward,flank,top

def segment(lo, hi):
    rings = []
    for t in np.linspace(lo,hi,round((hi-lo)*9)+1):
        p,r,d,l,v = frame(t)
        rings.append([p+r*(l*np.cos(a)-v*.88*np.sin(a)) for a in np.arange(24)*TAU/24])
    m.loft(rings,"7a3988","matte")
    for pts,n,c,_,_ in m.parts[m.group]["matte"]:
        x,y,z=(pts+m.joints[m.group]).T
        band=.28+.32*(.5+.5*np.cos(107*y+19*z+9*x))+.21*n[:,0]
        c[:,:3]=rgb("462650")+(rgb("c04ad7")-rgb("462650"))*band[:,None]
    for k,t in enumerate(np.arange(lo+.16,hi-.04,.41)):
        p,r,d,l,v=frame(t)
        for side in [-1,1]:
            for row,angle in enumerate([.08,.89]):
                n=unit(l*side*np.cos(angle)+v*np.sin(angle))
                base=p+n*r*.85+d*r*.65
                tip=p+n*r*(1.65 if row else 1.93)-d*r*(2.18 if row else 2.45)+v*r*.26
                m.scute(base,tip,r*(.70 if row else .83),r*.24,n,plates[(k+row)%3],sweep=side*r*.31)

segment(3.4,8.75)
m.joint("Tail",knots[3,:3])
segment(0,3.46)
for side in [-1,1]:
    for j in range(3):
        m.scute((.067,.122,-.10),(.10+side*(.045+j*.038),.14+.028*j,-.32+j*.021),
                .035,.012,(side*.22,1,0),plates[(j+1)%3],sweep=.027*side)
m.joint("Neck",knots[9,:3])
segment(8.63,11)
m.joint("Head",(-.043,.838,-.040))
sections=[(-.405,.794,.009,.012),(-.363,.819,.035,.025),(-.294,.837,.066,.044),
          (-.216,.853,.089,.061),(-.133,.852,.094,.065),(-.056,.838,.071,.050),
          (.021,.828,.019,.024)]
m.form(sections,"79406a")
for s in [-1,1]:
    m.eye((s*.064,.853,-.277),(s*.74,.20,-.65),.033,.023,"ee72cb","4a2a45")
    m.scute((s*.014,.847,-.379),(s*.086,.910,-.135),.033,.025,(s*.53,.80,-.28),plates[0])
    m.scute((s*.021,.804,-.364),(s*.084,.825,-.151),.022,.012,(s*.78,-.31,-.18),plates[1])
    for j in range(5):
        base=np.array([s*(.034+.009*j),.901-.021*j,-.183+.009*j])
        tip=base+[s*(.066+.016*j),.121-.043*j,.200+.017*j]
        m.scute(base,tip,.047-.003*j,.021,(s*.65,.74-.23*j,-.21),plates[(j+1)%3],
                sweep=s*(.045-.004*j))
    m.stroke([(s*.030,.840,-.357,.003,.003),(s*.034,.845,-.343,.006,.004),
              (s*.037,.846,-.337,.002,.002)],"2b2739",sides=8)
finish(m,"etchweaver-ts",{"Head":"Neck"})
