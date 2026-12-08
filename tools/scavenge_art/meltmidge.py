"""Meltmidge, a reflective gallium droplet supported on six liquid-metal feet."""
import numpy as np
from sculpt import TAU, rgb
from field_forms import FieldSculpt, tint
from woodland_shapes import eyes

m = FieldSculpt()


def pool_skin(x, y, z):
    # Broad, flowing changes of tint follow the ripples in the molten surface.
    phase = x * 5.7 + z * 4.9 + np.sin(y * 8 - z * 5.3)
    value = .5 + .5 * np.cos(phase)
    silver = tint("717a9c", "e5dfeb", value)
    gold = np.exp(-((y-.31-.041*np.sin(phase*1.7))/.048)**2)
    blue = np.exp(-((y-.42-.062*np.cos(phase*1.65))/.054)**2)
    return (silver*(1-gold[:,None])+rgb("efa64b")*gold[:,None])*(1-blue[:,None])+rgb("669dd1")*blue[:,None]


# A single leaning, domed mantle, flowing into a scalloped liquid rim.
rings = []
for v in np.linspace(-1.565, 1.565, 41):
    row = []
    for a in np.arange(72)*TAU/72:
        r = np.cos(v)
        shimmer = 1 + .025*np.cos(4*a+v*2) + .016*np.sin(a*3-v*4)
        x = .338*r*np.cos(a)*shimmer
        z = .357*r*np.sin(a)*shimmer - .04*np.sin(v)
        h = np.sin(v)
        y = .385 + (.275 if h > 0 else .162)*h + .014*np.cos(5*a+.8)*r**3
        row.append((x,y,z))
    # The profile rises on +Y; its positive winding runs toward -Z.
    rings.append(row[::-1])
m.loft(rings, "bdc4dc", finish="alloy")
for p,_,c,_,_ in m.parts["Body"]["alloy"]:
    c[:,:3] = pool_skin(*p.T)

# Bulges, tiny dimples and a rolled lower edge carry around onto the back.
rim = []
for a in np.linspace(0,TAU,65):
    rim.append((.329*np.cos(a), .354+.025*np.cos(5*a+.8), .346*np.sin(a), .013))
m.filament(rim, "c3bec9", "alloy")
for s, side in [(-1,"L"),(1,"R")]:
    for j,(x,z) in enumerate([(.184,-.217),(.272,.005),(.173,.211)]):
        m.joint(f"Leg{side}{j}", (s*x,.311,z))
        endx = x + [.025,.079,.074][j]
        endz = z + [-.082,.027,.078][j]
        m.sweep([(s*x,.325,z,.094,.090),(s*(x+.012),.274,z,.070,.066),
                 (s*(endx-.014),.207,.5*(z+endz),.033,.035),
                 (s*endx,.152,endz,.023,.027),(s*endx,.115,endz+.013,.033,.034),
                 (s*endx,.084,endz+.009,.056,.055),(s*endx,.055,endz,.057,.052),
                 (s*endx,.024,endz-.01,.039,.035),(s*endx,.016,endz-.014,.012,.013)],
                "b3bfd3",finish="alloy",sides=26)
        for p,_,c,_,_ in m.parts[m.group]["alloy"]:
            X,Y,Z=(p+m.joints[m.group]).T
            c[:,:3]=tint("76768e","d4d8ee",.48+.43*np.sin(X*34+Z*12+Y*17))
            warm=np.exp(-((Y-.049)/.024)**2)*.75
            c[:,:3]=c[:,:3]*(1-warm[:,None])+rgb("d9a469")*warm[:,None]

m.group="Body"
for s in [-1,1]:
    n = np.array([s*.58,.17,-.80])
    center = np.array([s*.204,.422,-.279])
    m.oval(center,(.102,.093,.08),"8e8394","alloy",32)
    eyes(m,center+n*.079,n,.081,.077,"39cef2",pupil="0b6197",sclera="403447",slit=.73)
    m.filament([(s*.112,.479,-.313,.010),(s*.177,.512,-.318,.019),
                (s*.231,.509,-.286,.021),(s*.266,.479,-.236,.014),
                (s*.280,.451,-.205,.003)],"e4d6c8","alloy")
m.bake("meltmidge")
