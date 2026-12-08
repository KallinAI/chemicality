"""Glassweaver, a violet jumping spider carrying a many-faceted geode abdomen."""
import math
import numpy as np
from sculpt import Model, TAU, rgb
from field_finish import shade_recesses

spider=Model()
SOCKET="513352"
GLASS="aa84c8"
ROSE="b772a9"


def jewel(path, color=GLASS, sides=8):
    spider.sweep(path,color,sides=sides,flat=True,finish="lens")


def round_form(center,radii,color,finish="matte"):
    spider.orb(center,radii,color,finish=finish,sides=26,rings=18)


# A dark articulated waist connects the cephalothorax and trailing spinnerets.
round_form((0,.374,-.033),(.171,.124,.211),"785477")
for i in range(3):
    z=.019+.041*i
    round_form((0,.373,z),(.134,.124,.043),"ac81af" if i%2 else "79547e")
for s in [-1,1]:
    spider.sweep([(s*.066,.374,.315,.046,.044),(s*.082,.359,.408,.041,.038),
                  (s*.084,.344,.450,.026,.024),(s*.082,.340,.466,.013,.012)],"785481",sides=15)
    for j in [-1,0,1]:
        round_form((s*.085+j*.008,.341,.465),(.0035,.0035,.0045),"ce9dc6")

# The gem bears alternating triangular star facets rather than concentric bands.
# Twelve azimuths, staggered at the crown, give the abdomen a deep cushion cut.
center=np.array([0,.584,.134])
rings=[]
for elevation,rx,rz,rotation in [
    (-.202,.082,.096,.07),(-.150,.184,.211,.04),(-.046,.245,.263,.23),
    (.066,.247,.257,.04),(.169,.172,.188,.22),(.213,.070,.087,.06)]:
    rings.append([center + [rx*math.cos(a+rotation),elevation,-rz*math.sin(a+rotation)]
                  for a in np.arange(12)*TAU/12])
spider.loft(rings,GLASS,flat=True,finish="lens")
# Pick a separate near-violet reflection for each triangular face, then paint a
# warm band into its lower portion. The underside stays purple at grazing angles.
palette=[rgb(c) for c in ["8168a5","af87c1","ca9cce","bfacf2","dcb9e5","a38ad1","e5c8e4"]]
for points,normals,colors,_,_ in spider.parts["Body"]["lens"]:
    n=normals
    band=np.clip((points[:,1]-.44)/.40,0,1)
    ix=np.mod(np.floor((n[:,0]*5.9+n[:,2]*7.2+n[:,1]*3.6)*2).astype(int),len(palette))
    for i,col in enumerate(palette):
        colors[ix==i,:3]=col
    colors[:,:3]*=(.69+.31*band[:,None])
# Selected pale striations wrap a pair of neighboring facets on either flank.
for start in [1,5,8,10]:
    picks=[rings[1][start], rings[2][start], rings[3][(start+1)%12], rings[4][(start+1)%12]]
    crystal_line=[]
    for i,p in enumerate(picks):
        p=center+(p-center)*1.009
        r=[.0012,.0030,.0028,.0012][i]
        crystal_line.append((*p,r,r))
    spider.sweep(crystal_line,"e3c7ef",sides=7,finish="signal")

# Eight angular load-bearing legs, with tapered hollow-looking lavender tibiae
# and dark flexion membranes. Rear pairs lean back from the round abdomen.
for s in [-1,1]:
    for i,(z,knee_z,toe_z,knee_y,span) in enumerate([
        (-.145,-.240,-.369,.481,.385),(-.085,-.088,-.151,.559,.475),
        (.005,.125,.157,.538,.481),(.087,.263,.394,.463,.407)]):
        x=.112
        spider.joint("Leg%s%d"%("L" if s<0 else "R",i),(s*x,.379,z))
        knee=s*span
        root=s*.138
        end=s*(span+.048)
        round_form((root,.375,z),(.043,.043,.046),SOCKET)
        jewel([(root,.368,z,.032,.032),(s*.205,.399,z+(knee_z-z)*.24,.046,.042),
               (s*(span-.039),knee_y-.006,knee_z-.007,.035,.035),
               (knee,knee_y,knee_z,.024,.024)],"a281bd")
        round_form((knee,knee_y,knee_z),(.042,.041,.043),"80608d")
        jewel([(knee,knee_y,knee_z,.029,.035),(s*(span+.034),knee_y-.072,
                knee_z+(toe_z-knee_z)*.20,.066,.062),(s*(span+.068),knee_y-.166,
                knee_z+(toe_z-knee_z)*.46,.065,.057),(s*(span+.079),.149,
                toe_z-.012,.043,.041),(end,.058,toe_z,.019,.019)])
        jewel([(end,.069,toe_z,.022,.022),(end-s*.018,.029,toe_z-.009,.013,.013),
               (end-s*.033,.016,toe_z-.015,.003,.003)],"70586f")

spider.joint("Head",(0,.377,-.137))
round_form((0,.396,-.178),(.174,.149,.155),"b979ac")
# The facial mask blends into a darker lower rim behind the fangs.
for points,_,colors,_,_ in spider.parts["Head"]["matte"]:
    x,y,z=(points+spider.joints["Head"]).T
    high=np.clip((y-.309)/.199,0,1)
    colors[:,:3]=rgb("975d94")+(rgb("ce8ac2")-rgb("975d94"))*high[:,None]
for s in [-1,1]:
    # Forward eyes are larger and sunk into the mask. Side ocelli catch movement.
    round_form((s*.074,.411,-.302),(.049,.049,.038),"8b5782")
    round_form((s*.078,.411,-.319),(.038,.039,.028),"422a47","lens")
    round_form((s*.078,.416,-.339),(.027,.027,.014),"2b1e32","lens")
    round_form((s*.071,.429,-.348),(.010,.010,.004),"ffe6ef","signal")
    round_form((s*.136,.430,-.251),(.025,.024,.025),"624465","lens")
    round_form((s*.143,.437,-.269),(.008,.007,.006),"e7c5dc","lens")
    # Chelicerae sit below the head, with inward-hooked pale glass fangs.
    round_form((s*.061,.325,-.286),(.043,.053,.042),"8e5d90")
    jewel([(s*.068,.322,-.308,.029,.027),(s*.072,.279,-.328,.023,.024),
           (s*.060,.254,-.337,.014,.013),(s*.038,.247,-.334,.003,.003)],"e2b6d7")
    spider.sweep([(s*.107,.344,-.258,.022,.024),(s*.148,.322,-.282,.023,.024),
                  (s*.148,.301,-.320,.031,.029),(s*.140,.307,-.346,.018,.018)],"b37da9",sides=14)

for joint,finishes in spider.parts.items():
    for finish,pieces in finishes.items():
        for points,normals,colors,uv,_ in pieces:
            uv[:,0]={"matte":.125,"lens":.5,"signal":.875}[finish]
            if finish=="signal":
                uv[:,1]=.38
            elif joint.startswith("Leg") and finish=="lens":
                k=np.clip(.46+.35*normals[:,1]+.15*np.sin(6*normals[:,0]+5*normals[:,2]),0,1)
                colors[:,:3]=colors[:,:3]*(.62+.38*k[:,None])+(rgb("f2d6ec")-colors[:,:3])*.40*k[:,None]
shade_recesses(spider)
spider.save("wild-glassweaver")
