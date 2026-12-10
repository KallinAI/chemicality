"""Convex mineral scutes with a beveled lip and branching surface inclusions."""
import math
import numpy as np
from sculpt import rgb, unit


def scute(model, start, tip, width, normal, base="596589", light="9d9db8", vein="d9ab60",
          depth=.32, arch=.38, seed=0, finish="alloy"):
    start, tip = np.asarray(start), np.asarray(tip)
    tangent = unit(tip - start)
    across = unit(np.cross(normal, tangent))
    up = unit(np.cross(tangent, across))

    def surface(t, lateral):
        swell = math.sin(t*math.pi)**.79
        span = width*swell*(1.35-.67*t)
        keel = 1-abs(lateral)
        return (start+(tip-start)*t + across*span*lateral
                + up*width*swell*(arch+depth*keel))

    rings = []
    for t in np.linspace(.005,.997,14):
        upper = [surface(t,v) for v in np.linspace(-1,1,9)]
        lower = [surface(t,v)-up*width*math.sin(t*math.pi)**.79*(.13+depth*(1-abs(v)))
                 for v in np.linspace(1,-1,9)]
        rings.append((upper+lower)[::-1])
    offset = len(model.parts[model.group][finish])
    model.loft(rings, base, finish=finish)
    for p,n,c,_,_ in model.parts[model.group][finish][offset:]:
        world = p + model.joints[model.group] - start
        t = world@tangent/np.linalg.norm(tip-start)
        v = world@across/width
        facets = .5 + .17*np.cos(t*17+v*6+seed) + .10*np.sin(v*18-t*13+seed)
        mix = np.clip(facets + .21*(n@up) - .25*abs(v), 0, 1)
        c[:,:3] = rgb(base)+(rgb(light)-rgb(base))*mix[:,None]
        facet = np.clip(1-abs(v+.24+.25*t)*3.8,0,1)*np.clip(1-abs(t-.4)*2,0,1)
        c[:,:3] *= 1+facet[:,None]*.34
    # Gilding hugs the edge. Short, forked inclusions stop within the mineral.
    for lo,hi,a,b in [(.06,.965,-.91,-.95),(.22,.63,-.93,.17),(.44,.68,-.41,-.14)]:
        path = []
        for t in np.linspace(lo,hi,9):
            f = (t-lo)/(hi-lo)
            v = a+(b-a)*f+.036*math.sin(math.pi*2*f+seed)*math.sin(math.pi*f)
            r = width*(.015+.045*math.sin(math.pi*f)**.48)
            path.append((* (surface(t,v) + up*r*.3), r,r))
        model.sweep(path, vein, sides=5, finish=finish)
