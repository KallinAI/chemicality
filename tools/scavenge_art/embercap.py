"""Shingled russet tortoise shell with moss seams and a gilled golden lantern cap."""
import math
import numpy as np
from sculpt import Model, TAU, rgb
from woodland_shapes import oval,lock,blend,eyes,finish

m=Model()
RX,RZ=.353,.415
def roof(x,z):
    return .354+.256*np.sqrt(np.maximum(.005,1-(x/RX)**2-((z-.052)/RZ)**2))
def weather(p,n):
    x,y,z=p.T
    return blend(rgb("798442"),rgb("b8b061"), .50+.24*np.cos(11*x+z*13)+.13*y)
oval(m,(0,.300,.045),(.303,.202,.337),"939349",detail=48,paint=weather)
oval(m,(0,.354,.052),(RX,.25,RZ),"69543c",detail=48)
# Interlocking scutes share boundary curves on the shell and rise into worn bosses.
sites=np.array([(0,-.65),(0,-.05),(0,.57),(-.47,-.48),(.47,-.48),(-.50,.17),(.50,.17),
                (-.40,.63),(.40,.63)]+[(.92*math.cos(a),.92*math.sin(a)) for a in np.linspace(0,TAU,16,endpoint=False)])
def half_plane(poly,normal,offset):
    new=[]
    for a,b in zip(poly,np.roll(poly,-1,axis=0)):
        va=np.dot(a,normal)-offset;vb=np.dot(b,normal)-offset
        if va<=0:new.append(a)
        if (va<0)!=(vb<0):new.append(a+(b-a)*va/(va-vb))
    return np.array(new)
for i,c in enumerate(sites):
    polygon=np.array([(math.cos(a),-math.sin(a)) for a in np.linspace(0,TAU,72,endpoint=False)])
    for k,other in enumerate(sites):
        if k!=i:polygon=half_plane(polygon,other-c,(np.dot(other,other)-np.dot(c,c))/2)
    # Subdivide polygon edges so plates follow the shell even at the rim.
    loop=np.vstack([[a,(a+b)*.5] for a,b in zip(polygon,np.roll(polygon,-1,axis=0))])
    center=loop.mean(axis=0)
    rings=[]
    for scale,lift in [(.98,-.004),(.97,.007),(.88,.020),(.47,.023),(.09,.028)]:
        x,z=(center+(loop-center)*scale).T
        x*=RX;z=z*RZ+.052
        rings.append(np.column_stack((x,roof(x,z)+lift,z)))
    m.loft(rings,"975c40",bands=["75533b","b48251","a56847","ac7550"])
# Moss cushions snuggle into depressions around the base of the mushroom.
rng=np.random.default_rng(61)
for i in range(53):
    a=rng.uniform(0,TAU);dist=rng.uniform(.12,.77)
    x=RX*dist*math.cos(a);z=.05+RZ*dist*math.sin(a)
    y=roof(x,z)+.026;r=rng.uniform(.022,.042)
    oval(m,(x,y,z),(r,.012+r*.24,r*1.12),["88943c","a2a946","b3aa46"][i%3],detail=12)
for s in [-1,1]:
    for rear in [0,1]:
        x=s*.236;z=.24 if rear else -.163
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.272,z))
        lock(m,[(x,.294,z,.074,.081),(x+s*.036,.201,z,.089,.082),
                (x+s*.055,.105,z-.030,.062,.066),(x+s*.054,.058,z-.049,.069,.066)],"9c994d")
        for j in [-1,0,1]:
            oval(m,(x+s*.053+j*.037,.043,z-.099+.014*abs(j)),(.023,.028,.039),"d5c494",detail=14)
m.joint("Tail",(0,.258,.341))
lock(m,[(0,.26,.329,.061,.051),(.015,.236,.405,.049,.040),(.025,.205,.468,.012,.013)],"9b9b55")
m.joint("Head",(0,.299,-.221))
oval(m,(0,.309,-.352),(.173,.143,.163),"b3ae62",detail=44,paint=weather)
oval(m,(0,.266,-.413),(.151,.069,.107),"dcc795")
for s in [-1,1]:
    eyes(m,(s*.113,.338,-.458),(s*.54,.04,-.84),.044,.047,"b47b34")
    oval(m,(s*.036,.303,-.511),(.008,.005,.005),"685c42",detail=12)
lock(m,[(-.105,.260,-.482,.002,.002),(-.064,.252,-.509,.003,.003),(0,.260,-.525,.003,.003),
        (.064,.252,-.509,.003,.003),(.105,.260,-.482,.002,.002)],"806142",sides=8)
m.joint("Cap",(0,.584,.084))
lock(m,[(0,.581,.084,.084,.073),(-.016,.633,.088,.059,.054),
        (-.013,.708,.098,.050,.048),(.008,.769,.087,.075,.071)],"d4b543")
rings=[]
for rad,h in [(.025,.740),(.082,.751),(.150,.757),(.204,.749),(.218,.757),(.211,.775),
              (.193,.797),(.146,.830),(.087,.855),(.027,.864),(.005,.865)]:
    rings.append([(.008+rad*math.cos(a),h+.005*math.cos(5*a)*rad/.22,.087-rad*.91*math.sin(a)) for a in np.arange(42)*TAU/42])
m.loft(rings,"dc9f31",bands=["d39727","e8bb48","efc863","c27a22","c38222","e4a334","eaae36","f1bf4d","edbc4e","facf63"])
for j in range(27):
    a=TAU*j/27;dx,dz=math.cos(a),-math.sin(a)*.91
    m.sweep(
            [(.008+.059*dx,.741,.087+.059*dz,.003,.005),(.008+.127*dx,.746,.087+.127*dz,.004,.006),
            (.008+.197*dx,.746,.087+.197*dz,.002,.003)],"ffe09a",finish="signal",sides=7)
for j in range(18):
    a=j*2.39996;r=.17*math.sqrt((j+.55)/18)
    h=np.interp(r,[0,.027,.087,.146,.193],[.865,.864,.855,.830,.797])
    oval(m,(.008+r*math.cos(a),h+.002,.087-r*.91*math.sin(a)),(.012,.004,.010),"ffe8a4","signal",10)
finish(m,"embercap")
