"""Chalkshell: interlocking rounded slabs on a low, broad limestone tortoise."""
import math

import numpy as np
from scipy.spatial import SphericalVoronoi

from field_finish import shade_recesses
from sculpt import Model, TAU, rgb, unit

m = Model()
shell_center = np.array([0,.286,.10])
shell_size = np.array([.368,.399,.465])


def bead(p,r,c,finish="matte"):
    m.orb(p,r,c,sides=24,rings=14,finish=finish)


def mineral_tile(loop,center,row):
    # Chamfer each corner in the shell's tangent plane, then drape the
    # entire slab over the dome so the joints wrap down its flanks.
    outline=[]
    for i,corner in enumerate(loop):
        outline.extend([unit(.84*corner+.16*neighbor) for neighbor in (loop[i-1],loop[(i+1)%len(loop)])])
    if np.dot(np.cross(outline[1]-outline[0],outline[2]-outline[1]),center)<0:
        outline.reverse()
    rings=[]
    for spread,elevation in [(1,-.005),(.985,.012),(.925,.033),(.845,.045),(.72,.050),(.54,.059),(.06,.079)]:
        dirs=np.array([unit(center+(v-center)*spread) for v in outline])
        # Pale chalk shelves and mineral cleavage break the specular highlights.
        n=dirs/shell_size
        n/=np.linalg.norm(n,axis=1)[:,None]
        lift=elevation*(.83 if row>11 else 1)
        rings.append(shell_center+dirs*shell_size+n*lift)
    m.loft(rings,"debda1",bands=["937c66","b99777","dcc2ab","eedac3",
                                 "ead1ba","f3deca" if row%4 else "e7cdbb"])


# A dark stone seam beneath each slab also closes the underside of the shell.
bead(shell_center,(.370,.398,.464),"9b826a")
sites=[np.array([0.,1.,0.])]
for elevation,count,phase in [(.87,5,.34),(.56,9,.65),(.175,12,.2)]:
    for j in range(count):
        h=elevation+.025*math.sin(j*2.1)
        a=TAU*(j+phase+.05*math.sin(j*3.4))/count
        sites.append(np.array([math.sqrt(1-h*h)*math.cos(a),h,math.sqrt(1-h*h)*math.sin(a)]))
all_sites=np.concatenate([sites,np.array(sites)*[1,-1,1]])
voronoi=SphericalVoronoi(all_sites)
voronoi.sort_vertices_of_regions()
for i,p in enumerate(sites):
    mineral_tile(voronoi.vertices[voronoi.regions[i]],p,i)

# Replace the low underside of the dome with the animal's plastron and pebbled limbs.
# The hidden lower ellipsoid is flattened where it would extend below the legs.
for points,_,_,_,_ in m.parts["Body"]["matte"]:
    below=points[:,1]<.286
    points[below,1]=.286+(points[below,1]-.286)*.32
bead((0,.227,.078),(.338,.114,.421),"b59c72")
for s in [-1,1]:
    for rear in [0,1]:
        x=s*(.241 if rear else .232)
        z=.331 if rear else -.179
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.245,z))
        m.sweep([(x,.275,z,.094,.101),(x+s*.018,.218,z-.012,.101,.104),
                 (x+s*.044,.157,z-.043,.088,.087),(x+s*.059,.089,z-.082,.090,.097),
                 (x+s*.058,.044,z-.088,.093,.100)],"d5ad79",sides=20)
        for k in [-1,0,1]:
            bead((x+s*.055+k*.050,.042,z-.160+.014*abs(k)),(.031,.035,.041),"d6a65f")
        for j in range(6):
            xx=x+s*(.017+j%3*.031)
            yy=.116+j//3*.035
            bead((xx,yy,z-.139+.012*(j%3)),(.021,.019,.012),"efd19a")
m.joint("Tail",(0,.226,.442))
m.sweep([(0,.24,.428,.069,.053),(.015,.207,.508,.053,.039),
         (.024,.189,.579,.027,.023),(.038,.196,.617,.002,.003)],"bd9d73",sides=16)
m.joint("Head",(0,.247,-.244))
m.sweep([(0,.242,-.191,.099,.092),(0,.240,-.287,.122,.099),
         (0,.246,-.367,.148,.121),(0,.253,-.425,.153,.131),
         (0,.244,-.501,.122,.105),(0,.239,-.547,.068,.062),
         (0,.244,-.553,.035,.038)],"e8c499",sides=32)
for s in [-1,1]:
    bead((s*.092,.277,-.491),(.050,.057,.045),"c99b72")
    bead((s*.099,.278,-.505),(.041,.045,.039),"473323","lens")
    bead((s*.102,.274,-.529),(.028,.031,.018),"bb8345","lens")
    bead((s*.105,.281,-.536),(.023,.024,.015),"352925","lens")
    bead((s*.100-.009,.292,-.548),(.007,.008,.005),"ffefd7","lens")
    bead((s*.034,.257,-.546),(.010,.006,.008),"987960")
    m.sweep([(0,.221,-.553,.003,.003),(s*.031,.212,-.551,.004,.004),
             (s*.075,.218,-.537,.004,.004),(s*.103,.230,-.517,.002,.002)],"a88267",sides=8)
    for j in range(4):
        bead((s*(.071+.015*j),.328+.004*(j%2),-.472+.017*j),(.015,.009,.012),"f0d8b9")

for joint,finishes in m.parts.items():
    for finish,pieces in finishes.items():
        for points,_,colors,uv,_ in pieces:
            uv[:,0]=.5 if finish=="lens" else .125
            if joint=="Body" and finish=="matte":
                x,y,z=points.T
                vein=np.exp(-((np.sin(x*18+z*24+y*8+.7*np.sin(z*27)))/.13)**2)
                colors[:,:3]*=(1-.13*vein[:,None])
shade_recesses(m)
m.save("wild-chalkshell")
