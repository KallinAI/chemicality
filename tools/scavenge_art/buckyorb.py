"""Buckyorb's graphite fullerene shell has bevelled pentagons and hexagons."""
import numpy as np
from scipy.spatial import ConvexHull, SphericalVoronoi
from sculpt import TAU,unit,rgb
from terrestrial_studio import Studio,blend

m=Studio(); dark="4f485f"; carbon="72647b"
m.form([(-.360,.284,.067,.101),(-.285,.298,.193,.159),(-.093,.307,.246,.178),
        (.163,.306,.256,.157),(.316,.291,.166,.121),(.370,.273,.053,.052)],dark)
for s in [-1,1]:
    for rear in [0,1]:
        x=s*.159;z=.196 if rear else -.203
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.266,z))
        m.stroke([(x,.299,z,.084,.086),(x+s*.015,.211,z+.017,.087,.093),
                  (x+s*.024,.125,z+.010,.065,.066),(x+s*.025,.062,z-.022,.057,.069)],carbon)
        for j in [-1,0,1]:
            m.oval((x+s*.021+j*.031,.043,z-.079+.009*abs(j)),(.025,.028,.043),"bcaeb8",detail=16)
m.group="Body"
# The twelve icosahedron vertices plus its twenty face centres generate
# a pentagon/hexagon tiling. Discrete bevels meet a recessed teal seam.
phi=(1+np.sqrt(5))/2
base=[]
for a in [-1,1]:
    for b in [-phi,phi]:
        base.extend([(0,a,b),(a,b,0),(b,0,a)])
base=np.array([unit(p) for p in base])
hull=ConvexHull(base)
seeds=np.vstack((base,[unit(np.mean(base[f],axis=0)) for f in hull.simplices]))
vor=SphericalVoronoi(seeds);vor.sort_vertices_of_regions()
center=np.array((0,.425,.050));radii=np.array((.373,.356,.466))
for i,(normal,region) in enumerate(zip(seeds,vor.regions)):
    if normal[1]<-.44 or (normal[2]<-.55 and normal[1]<.03): continue
    corners=vor.vertices[region]
    if np.dot(np.cross(corners[1]-corners[0],corners[2]-corners[1]),normal)<0:
        corners=corners[::-1]
    rings=[]
    # Reverse of a peg: a flared foundation is flush with neighboring tiles;
    # above it a graphite cut stops just short of the edge, exposing the seam.
    for spread,relief in [(1.015,-.033),(1.011,-.014),(.978,-.013),(.944,.004),
                          (.874,.015),(.40,.019),(.02,.021)]:
        rings.append([center + unit(normal+(vertex-normal)*spread)*(radii+relief) for vertex in corners])
    col=["85778c","806f84","8b7d93","726c83"][i%4]
    m.loft(rings,col,bands=["434552","429991","434151","776e81",col,col])
    if normal[1]>.00:
        for j in range(len(corners)):
            if j%2:continue
            a=corners[j];b=corners[(j+1)%len(corners)]
            start=center+unit(normal+(a-normal)*1.002)*(radii-.011)
            end=center+unit(normal+((a*.59+b*.41)-normal)*1.001)*(radii-.012)
            m.stroke([(*start,.0025,.0025),(*end,.0013,.0013)],"6ce0cc",finish="signal",sides=6)
m.joint("Tail",(0,.238,.31))
m.stroke([(0,.249,.275,.069,.060),(.008,.208,.373,.061,.048),(.026,.170,.452,.045,.043),
          (.051,.135,.504,.023,.021),(.070,.139,.547,.004,.003)],carbon,sides=16,bands=[carbon,dark,carbon,dark])
m.joint("Head",(0,.259,-.256))
m.form([(-.508,.240,.044,.027),(-.477,.247,.106,.061),(-.417,.272,.159,.117),
        (-.343,.292,.181,.133),(-.248,.279,.142,.112),(-.199,.267,.069,.074)],"928396")
# Triangular forehead plate slips forward under the arched rim of the shell.
m.stroke([(0,.399,-.287,.093,.048),(0,.400,-.354,.108,.049),
          (0,.378,-.415,.092,.043),(0,.319,-.473,.049,.028),
          (0,.283,-.484,.009,.009)],"8d7f92",sides=8,flat=True)
for s in [-1,1]:
    m.eye((s*.109,.294,-.428),(s*.56,.06,-.83),.049,.054,"50d7dc","544762")
    m.oval((s*.025,.245,-.505),(.008,.005,.006),"554a59",detail=12)
m.write("buckyorb")
