"""Prismite, a broad violet crab with a cut-stone carapace and a large crusher claw."""
import math
import numpy as np
from field_finish import shade_recesses
from sculpt import Model, TAU, rgb

crab = Model()
JOINT, HEEL, AMETHYST = "493246", "795580", "b48ad5"


def stone(sections, color=AMETHYST, sides=8):
    crab.sweep(sections, color, sides=sides, flat=True, finish="lens")


def bead(center, radii, color, finish="matte"):
    crab.orb(center, radii, color, sides=24, rings=15, finish=finish)


# Under-shell ridges and the deep diamond cut of the shell around its widest girdle.
bead((0,.337,.037),(.327,.133,.249),"67506f")
for i in range(4):
    y=.257+i*.040
    crab.sweep([(0,y,-.16,.155,.027),(0,y,.019,.219,.038),(0,y,.198,.139,.026)],
               ["8c6b97","785a83"][i%2],sides=20)
rings=[]
for y,r,twist in [(.230,.27,.0),(.300,.76,.15),(.407,1,.0),(.431,.99,.0),
                  (.526,.70,.19),(.555,.35,.04)]:
    ring=[]
    for j in range(12):
        a = TAU*j/12 + twist
        ring.append((.371*r*math.cos(a),y+.019*r*math.cos(2*a),.028-.297*r*math.sin(a)))
    rings.append(ring)
crab.loft(rings,"b699d6",flat=True,finish="lens")

for s in [-1,1]:
    crab.group = "Body"
    # Conical eye stalks seated in collars above the front edge of the shell.
    x=s*.139
    bead((x,.502,-.085),(.058,.024,.056),"6c4e76")
    crab.sweep([(x,.486,-.085,.033,.032),(s*.156,.544,-.114,.033,.034),
                (s*.184,.651,-.143,.023,.025),(s*.191,.680,-.154,.040,.039)],HEEL,sides=16)
    center = np.array([s*.194,.685,-.163])
    bead(center,(.088,.092,.087),"724989","lens")
    bead(center+[s*.010,.005,-.043],(.076,.079,.061),"c491d3","lens")
    bead(center+[s*.018,.008,-.072],(.057,.059,.038),"482346","lens")
    bead(center+[s*.008,.029,-.103],(.016,.015,.009),"fff2fd","signal")
    for i,z in enumerate([-.118,.050,.205]):
        crab.joint("Leg%s%d"%("L" if s<0 else "R",i),(s*.253,.33,z))
        outward=.46+.028*(i==1)
        off=(i-1)*.116
        bead((s*.278,.323,z),(.058,.058,.067),JOINT)
        stone([(s*.281,.322,z,.044,.045),(s*.327,.345,z+off*.24,.068,.062),
               (s*outward,.278,z+off*.69,.059,.060),(s*(outward+.028),.239,z+off,.035,.04)],sides=7)
        bead((s*(outward+.023),.245,z+off),(.043,.044,.041),JOINT)
        stone([(s*(outward+.025),.250,z+off,.045,.044),
               (s*(outward+.064),.186,z+off*1.05,.058,.065),
               (s*(outward+.080),.104,z+off*1.12,.035,.040),
               (s*(outward+.052),.025,z+off*1.32,.004,.004)],sides=7)

    # The heavy left pincer has a vaulted palm and interlocking teeth. The other
    # pincer is a smaller, narrow grasping tool.
    crab.joint("Claw%s"%("L" if s<0 else "R"),(s*.254,.342,-.136))
    strength = 1.20 if s < 0 else .70
    def claw_point(x,y,z):
        return (s*(.254+x*strength),.342+y*strength,-.136+z*strength)
    def claw(path):
        stone([(*claw_point(x,y,z),r*strength,h*strength) for x,y,z,r,h in path])
    bead(claw_point(.025,0,-.015),(.064,.065,.063),JOINT)
    claw([(.015,-.005,-.010,.044,.044),(.128,.015,-.054,.068,.071),
          (.201,.038,-.139,.066,.061),(.206,.035,-.185,.048,.041)])
    bead(claw_point(.201,.028,-.168),(.056*strength,.059*strength,.058*strength),HEEL)
    claw([(.204,.025,-.160,.048,.047),(.216,.037,-.206,.106,.100),
          (.190,.055,-.312,.137,.125),(.159,.048,-.391,.102,.108),
          (.187,.037,-.442,.063,.066),(.200,.034,-.493,.028,.038),
          (.205,.034,-.536,.004,.008)])
    claw([(.114,.061,-.331,.072,.067),(.055,.082,-.394,.055,.059),
          (.050,.094,-.444,.041,.040),(.076,.085,-.492,.018,.024),
          (.100,.078,-.526,.003,.005)])
    for j in range(3):
        x=.108+.008*j
        claw([(x,.066,-.399-.027*j,.015,.020),(x+.025,.058,-.411-.027*j,.003,.004)])

for group, finishes in crab.parts.items():
    for finish, pieces in finishes.items():
        for points,normals,colors,uv,_ in pieces:
            uv[:,0]={"matte":.125,"lens":.50,"signal":.875}[finish]
            if finish=="signal":
                uv[:,1]=.72
            if finish=="lens" and (np.allclose(colors[0,:3],rgb(AMETHYST)) or np.allclose(colors[0,:3],rgb("b699d6"))):
                # Each cut reflects a chilled violet or pink compartment of the gem.
                tint=np.clip(.48+.38*np.sin(normals[:,0]*6+normals[:,2]*5)+.14*normals[:,1],0,1)
                colors[:,:3]=rgb("8054ac")+(rgb("e3b8e5")-rgb("8054ac"))*tint[:,None]
                glint=np.clip((normals[:,1]-.23)*1.18,0,.78)
                colors[:,:3]+=(rgb("c8caf2")-colors[:,:3])*glint[:,None]
shade_recesses(crab)
crab.save("wild-prismite")
