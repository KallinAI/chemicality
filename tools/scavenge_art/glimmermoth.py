"""Glimmermoth: four cambered copper wings, moon eyes and feather antennae."""
import math
import numpy as np

from field_finish import shade_recesses
from sculpt import Model, TAU, rgb, unit

moth = Model()


def vein(path, color, sides=9):
    moth.sweep([(*p, radius, radius) for p, radius in path], color, sides=sides)


def moon_wing(side, fore):
    """A closed wing lobe, with matching registered marks on its dorsal and ventral faces."""
    root = np.array([side*.059,.497 if fore else .435,-.077 if fore else .006])
    tip = np.array([side*(.607 if fore else .389),.644 if fore else .210,.119 if fore else .247])
    span = tip-root
    # Face the forward oblique view. The underside retreats visibly toward the thorax.
    width_axis = unit(np.cross([side*.20,.12,-.97],span))
    if width_axis[1] < 0:
        width_axis = -width_axis
    normal = unit(np.cross(span,width_axis))
    if normal[2] > 0:
        normal = -normal
    breadth = .171 if fore else .145

    def surface(u,v,depth):
        # The outer scallop and rounded body of the lobe remain visible edge on.
        t = .5 + .5*u
        curve = .034*(1-u*u) - .037*v*v + .028*u*v
        return root+span*t + width_axis*breadth*v*(.95+.18*u) + normal*(curve+depth)

    def mixed(a,b,w):
        w = min(1,max(0,w))
        return a*(1-w)+b*w

    points, pigments, glow, faces = [], [], [], []
    sectors, rows = 72, 23
    for side_of_wing in [1,-1]:
        for i in range(rows+1):
            r = max(.002,i/rows)
            for j in range(sectors):
                angle = j*TAU/sectors
                u,v = r*math.cos(angle),r*math.sin(angle)
                scallop = 1-.034*(.5+.5*math.cos(angle*9))*(r**4)
                u *= scallop
                v *= scallop
                cushion = .007+.025*(1-r*r)
                points.append(surface(u,v,side_of_wing*cushion))
                # Honey-coloured central window surrounded by ochre and russet powder.
                d = math.hypot((u-.12)/.47, (v-.02)/.48)
                base = mixed(rgb("dd9c66"),rgb("f4c995"), .40+.30*v+.19*math.cos(angle*3))
                base = mixed(base,rgb("ad774f"),math.exp(-((r-.76)/.020)**2)*.72)
                base = mixed(base,rgb("6e4a42"),min(1,max(0,(r-.84)*8)))
                base = mixed(base,rgb("e9a63e"),math.exp(-((d-.96)/.20)**2))
                base = mixed(base,rgb("fff0b5"),max(0,min(1,(.92-d)*6)))
                # A dusting of gold flecks between the outer veins, sampled on both surfaces.
                flecks = max(0, math.cos(angle*15+.9))**5 * math.exp(-((r-.835)/.024)**2)
                base = mixed(base,rgb("ffe4ac"),flecks*.85)
                if side_of_wing < 0:
                    base *= .80
                pigments.append(np.r_[base,1])
                glow.append(max(0,1-d)**.6*.95)
    def index(face,row,col):
        return (face*(rows+1)+row)*sectors+col%sectors
    for face in range(2):
        for i in range(rows):
            for j in range(sectors):
                a,b,c,d = index(face,i,j),index(face,i+1,j),index(face,i+1,j+1),index(face,i,j+1)
                faces.extend([(a,b,c),(a,c,d)] if face==0 else [(a,c,b),(a,d,c)])
    # Outward winding depends on which side of the body carries the wing.
    for j in range(sectors):
        a,b,c,d = index(0,rows,j),index(1,rows,j),index(1,rows,j+1),index(0,rows,j+1)
        faces.extend([(a,b,c),(a,c,d)])
    faces = np.asarray(faces)
    if np.dot(np.cross(span,width_axis),normal)<0:
        faces=faces[:,::-1]
    moth.surface(points, faces, "ffffff", finish="signal")
    _,_,colors,uv,_ = moth.parts[moth.group]["signal"][-1]
    colors[:] = pigments
    uv[:,0] = .875
    uv[:,1] = glow

    # Raised tubular veins fork from the costa and trace around the moon spot.
    for branch in [-1,1]:
        path = []
        for u,v,r in [(-.93,0,.009),(-.65,.24,.008),(-.26,.49,.006),(.15,.59,.0045),(.68,.60,.002)]:
            path.append((surface(u,v*branch,.008+.025*(1-u*u-v*v)),r))
        vein(path, "b68660")
        path = []
        for u,v,r in [(-.22,.5,.005),(-.03,.66,.004),(.16,.87,.002),(.21,.94,.001)]:
            path.append((surface(u,v*branch,.008+.025*(1-u*u-v*v)),r))
        vein(path, "c18e68")


# The abdomen narrows towards the tail and its transverse bands continue underneath.
moth.sweep([(0,.437,-.119,.093,.099),(0,.432,-.01,.125,.131),(0,.421,.085,.120,.115),
            (0,.410,.154,.109,.103),(0,.395,.225,.097,.086),(0,.39,.300,.079,.068),
            (0,.391,.362,.051,.045),(0,.409,.407,.010,.010)],"cf9f78",
           bands=["f4dbb1","dab798","b69077","ddba95","b28a70","d9b18b","997961"],sides=28)
for z,r in [(.115,.109),(.191,.095),(.265,.078),(.326,.058)]:
    moth.sweep([(0,.416-.07*z,z-.014,r,r*.90),(0,.416-.07*z,z,r*1.04,r*.95),
                (0,.416-.07*z,z+.012,r*.97,r*.88)], "d2a281",sides=22)
# Mohair shoulder mantle over the wing bases.
moth.orb((0,.469,-.082),(.142,.147,.166),"e5c5a0",sides=28,rings=18)
for i in range(13):
    a=TAU*i/13
    x,z=.119*math.sin(a),.117*math.cos(a)
    moth.sweep([(x*.72,.524,-.081+z*.72,.038,.046),
                (x,.491,-.081+z,.053,.044),
                (x*1.13,.439,-.081+z*1.16,.029,.030),
                (x*1.22,.395-.017*math.cos(a*3),-.081+z*1.27,.002,.003)],
               ["f1d5af","dfbfa1","ead0af"][i%3],sides=12)

for s in [-1,1]:
    moth.joint("Wing%s"%("L" if s<0 else "R"),(s*.067,.494,-.035))
    moon_wing(s,False)
    moon_wing(s,True)
    for j in range(3):
        x,z=.074*s,-.120+j*.088
        moth.joint("Leg%s%d"%("L" if s<0 else "R",j),(x,.413,z))
        vein([((x,.419,z),.024),((x+s*.044,.359,z+.012),.023),
              ((x+s*.087,.309,z-.017),.017),((x+s*.079,.254,z-.056),.011),
              ((x+s*.061,.248,z-.091),.004)], "956f59")

moth.joint("Head",(0,.525,-.149))
moth.orb((0,.548,-.166),(.136,.135,.124),"f0d8b3",sides=32,rings=18)
for s in [-1,1]:
    moth.orb((s*.075,.561,-.265),(.045,.048,.030),"6b4d3f",sides=24,rings=14)
    moth.orb((s*.077,.564,-.271),(.039,.042,.029),"30252a",finish="lens",sides=26,rings=16)
    moth.orb((s*.080-.009,.581,-.294),(.010,.012,.005),"fff1d2",finish="lens",sides=16,rings=10)
    moth.orb((s*.08+.007,.551,-.296),(.004,.004,.003),"b49a87",finish="lens",sides=12,rings=8)
    # Feather antenna: a bowed shaft with paired amber pectinations.
    root = np.array([s*.055,.647,-.178])
    def stalk(t):
        return root + [s*(.20*t+.049*t*t), .264*t+.039*math.sin(math.pi*t), .061*t*t]
    vein([(stalk(t),.010-.006*t) for t in np.linspace(0,1,13)], "a37439")
    for i in range(13):
        t=.09+i*.063
        p=stalk(t)
        length=.061*math.sin(math.pi*t)**.68
        for fringe in [-1,1]:
            direction=np.array([s*(.74+fringe*.68),.88-fringe*.72,.15*fringe])
            q=p+direction*length
            moth.sweep([(*p,.003,.003),(*(p+direction*length*.40),.009,.005),
                        (*(p+direction*length*.76),.007,.004),(*q,.001,.001)],
                       "dd9e44" if i%3 else "f0bf66",sides=8)
    moth.orb((s*.028,.507,-.275),(.030,.022,.023),"f8e5c6",sides=16,rings=10)

for surfaces in moth.parts.values():
    for finish,pieces in surfaces.items():
        if finish=="signal":
            continue
        for _,_,_,uv,_ in pieces:
            uv[:,0] = .5 if finish=="lens" else .125
shade_recesses(moth)
moth.save("wild-glimmermoth")
