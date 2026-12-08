"""Sulfurrow: a six-legged isopod carrying fractured limestone and sulfur crystals."""
import numpy as np
from scipy.spatial import SphericalVoronoi
from sculpt import TAU, unit, rgb
from terrestrial_studio import Studio

m=Studio()
m.oval((0,.242,.041),(.269,.192,.333),"53494d",detail=34)
for s,label in [(-1,"L"),(1,"R")]:
    for j,(z,pitch) in enumerate([(-.178,-.081),(-.002,-.015),(.182,.067)]):
        hip=np.array([s*.183,.231,z])
        m.joint("Leg%s%d"%(label,j),hip)
        knee=hip+[s*(.109 if j==1 else .090),-.025,pitch*.70]
        ankle=knee+[s*.041,-.075,pitch*.67]
        claw=ankle+[s*.023,-.083,-.025]
        m.stroke([(*hip,.047,.048),(*(hip*.60+knee*.40),.052,.051),(*knee,.043,.047)],
                 "756a67",sides=15,bands=["71676a","93847b"])
        m.oval(knee,(.046,.047,.049),"aa9888",detail=15)
        m.stroke([(*knee,.039,.040),(*(knee*.59+ankle*.41),.053,.051),
                  (*ankle,.040,.036),(*(ankle*.49+claw*.51),.025,.026),(*claw,.002,.002)],
                 "665552",sides=11,bands=["554d50","94847a","695d60","493f46"])
        m.oval(ankle+[s*.023,.005,-.008],(.015,.018,.014),"e4a73c","alloy",detail=11)
m.group="Body"
origin=np.array([0,.240,.048])
radii=np.array([.267,.252,.332])
rng=np.random.default_rng(1601)
seeds=[]
# Staggered, uneven mineral polygons wrap from the crown to the lower rim.
for elevation,n in [(np.pi/2,1),(1.03,7),(.54,12),(.08,14),(-.40,12),(-1.04,7),(-np.pi/2,1)]:
    shift=rng.uniform(0,TAU)
    for j in range(n):
        phi=j*TAU/n+shift+rng.uniform(-.11,.11)
        lat=elevation+rng.uniform(-.075,.075) if n>1 else elevation
        seeds.append([np.cos(phi)*np.cos(lat),np.sin(lat),np.sin(phi)*np.cos(lat)])
sv=SphericalVoronoi(seeds)
sv.sort_vertices_of_regions()
for j,(n,region) in enumerate(zip(np.array(seeds),sv.regions)):
    if n[1]<-.31:
        continue
    corners=sv.vertices[region]
    boundary=[]
    for a,b in zip(corners,np.roll(corners,-1,axis=0)):
        boundary.extend([unit(a),unit(a*.67+b*.33),unit(a*.33+b*.67)])
    if np.dot(np.cross(boundary[1]-boundary[0],boundary[3]-boundary[1]),n)<0:
        boundary.reverse()
    rings=[]
    crown=rng.uniform(.013,.029)
    for t,lift in [(1,-.006),(.99,.002),(.91,.015),(.72,crown),(.36,crown+.006),(.035,crown+.005)]:
        row=[]
        for k,v in enumerate(boundary):
            vec=unit(n*(1-t)+v*t)
            # offset along the ellipsoid normal also opens the cracks between plates
            row.append(origin+vec*radii+unit(vec/radii)*lift)
        rings.append(row)
    col=["ded2bf","ece3d3","dac8b7","ebe0d4","cbbfb4"][j%5]
    m.loft(rings,col,bands=["756861","9c8a7b","cdbbad",col,col])
    # Cracks fork across alternate shell plates. They taper into the cortex.
    if j%3==0:
        line=[]
        for k,(t,f) in enumerate([(.89,.26),(.67,.37),(.43,.28),(.23,.36)]):
            edge=unit(corners[0]*(1-f)+corners[1]*f)
            v=unit(n*(1-t)+edge*t)
            lift=np.interp(t,[.23,.36,.72,.91],[crown+.005,crown+.006,crown,.015])
            p=origin+radii*v+unit(v/radii)*(lift+.001)
            line.append((*p,.0027-.00065*k,.0027-.00065*k))
        m.stroke(line,"aa978a",sides=7)
    if j in [0,2,5,8,10,14,17,23,29,31]:
        v=unit(n/radii); u=unit(np.cross(v,(0,0,1))); w=np.cross(v,u)
        p=origin+radii*n+v*(crown-.005)
        for k,(height,r) in enumerate([(.075,.045),(.043,.029)]):
            q=p+u*(k*.041)+w*(k*.012)
            rings=[]
            for t,rad in [(0,.65),(.23,1),(.68,.93),(1,.27)]:
                ring=[]
                for a in np.arange(6)*TAU/6:
                    ring.append(q+v*height*t+(u*np.cos(a)+w*np.sin(a))*rad*r+u*t*.012)
                rings.append(ring)
            m.loft(rings,"f4c533",bands=["ac792a","edb72c","ffe16c"],flat=True,finish="alloy")
m.joint("Head",(0,.245,-.174))
m.form([(-.405,.215,.046,.044),(-.386,.235,.103,.071),(-.345,.247,.142,.094),
        (-.285,.259,.170,.111),(-.210,.276,.171,.123),(-.155,.265,.091,.076)],"e3d6c5")
for s in [-1,1]:
    m.eye((s*.117,.251,-.346),(s*.65,.10,-.76),.055,.053,"1eabed","81756e")
    # Wedge-shaped brow plates and a projecting mandible distinguish the head
    # from the irregular dome behind it.
    m.stroke([(s*.024,.297,-.380,.016,.015),(s*.083,.326,-.340,.036,.021),
              (s*.130,.343,-.292,.047,.022),(s*.149,.321,-.226,.012,.010)],
             "e4d8c6",sides=8,flat=True,bands=["c8b9a6","f0e3cd","ccbeb1"])
    m.stroke([(s*.067,.194,-.342,.036,.032),(s*.086,.163,-.377,.027,.024),
              (s*.082,.126,-.402,.015,.012),(s*.073,.112,-.425,.002,.002)],
             "645b59",sides=12,bands=["857367","756659","a38b72"])
    m.oval((s*.033,.240,-.395),(.007,.008,.007),"867466",detail=10)
m.write("sulfurrow")
