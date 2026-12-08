"""An opal pigment wash and closed, beveled lamellae for iridescent field creatures."""
import math
import numpy as np
from sculpt import rgb, unit


def play_of_color(u, v, seed):
    """Interlocking pools of cool blue, honey, and pink across violet nacre."""
    a=np.sin(9*u+4*v+seed)+.49*np.cos(10*v-3*u+.5*seed)
    b=np.cos(13*u-4*v+seed*.7)+.32*np.sin(6*v+u*7)
    color=np.broadcast_to(rgb("9560a8"),(len(u),3)).copy()
    for field, tint in [(a,"73a9d5"),(b,"e487bd"),(-a-.40*b,"a27ad1"),(b+.6*a-.53,"f2c48a")]:
        weight=np.clip((field-.20)*1.3,0,.87)[:,None]
        color+=(rgb(tint)-color)*weight
    return color


def lamella(m, base, tip, width, outward, seed, *, rise=.34):
    """A pointed leaf of opal with a low keel, a warm lip and a scalloped root."""
    p,q=np.asarray(base),np.asarray(tip)
    spine=unit(q-p)
    across=unit(np.cross(outward,spine))
    normal=unit(np.cross(spine,across))
    rings=[]
    ts=np.linspace(.003,.997,16)
    for t in ts:
        swell=math.sin(t*math.pi)**.74
        w=width*swell*(1.36-.64*t)
        center=p+(q-p)*t+normal*width*swell*.30
        ring=[]
        for x,h in [(1,0),(.86,.31),(.56,.68),(.27,.86),(.03,1),(-.26,.84),
                    (-.53,.62),(-.83,.34),(-1,0),(-.84,-.16),(0,-.32),(.84,-.16)]:
            ring.append(center+across*w*x+normal*w*rise*h)
        rings.append(ring)
    offset=len(m.parts[m.group]["lens"])
    m.loft(rings,"aa78b9",finish="lens")
    for pts,_,colors,_,_ in m.parts[m.group]["lens"][offset:]:
        rel=pts+m.joints[m.group]-p
        t=np.clip(rel@spine/np.linalg.norm(q-p),.003,.997)
        w=width*np.sin(t*np.pi)**.74*(1.36-.64*t)
        x=np.clip((rel@across)/w,-1,1)
        color=play_of_color(t,x,seed)
        # Turn a forked inclusion into a thin milky streak, then shade the bevel.
        seam=np.clip(1-np.abs(x-.14-.52*np.sin(3.6*t+seed))/.17,0,.85)
        color+=(rgb("ffdcc1")-color)*seam[:,None]
        edge=np.clip((np.abs(x)-.71)*3.3,0,1)
        color+=(rgb("8a568b")-color)*edge[:,None]*.76
        rim=np.clip((np.abs(x)-.90)*10,0,1)
        color+=(rgb("e2ad88")-color)*rim[:,None]*.8
        colors[:,:3]=color


def mask_plate(model, mask, side, z_range, angles, span, height, palette):
    """Build a tapered enamel scale directly on the skull, from nose toward nape."""
    rings=[]
    for t in np.linspace(.008,.992,14):
        z=z_range[0]+(z_range[1]-z_range[0])*t
        a=angles[0]+(angles[1]-angles[0])*t
        swell=math.sin(t*math.pi)**.69
        ring=[]
        for x,h in [(1,0),(.84,.36),(.47,.72),(0,1),(-.47,.73),(-.84,.33),
                    (-1,0),(-.74,-.10),(0,-.19),(.75,-.10)]:
            ring.append(mask.point(side,z,a+span*swell*x,.006+height*swell*h+.010*t))
        rings.append(ring)
    if side<0:
        rings=[r[::-1] for r in rings]
    pieces=model.parts[model.group]["alloy"]
    first=len(pieces)
    model.loft(rings,palette[0],finish="alloy")
    # Paint by cross-section before the soft contact shadows are baked.
    cols=[palette[k] for k in [2,1,0,1,0,1,2,2,0,2]]
    section=np.array([rgb(c) for c in (cols if side>0 else cols[::-1])])
    for v,_,c,_,_ in pieces[first:]:
        c[:,:3]=np.tile(section,(len(v)//len(section),1))
