"""Sunlens, a floating opaline owl-face nested in a globe of swept mineral scales."""
import numpy as np
from sculpt import TAU, unit
from field_forms import FieldSculpt

m = FieldSculpt()
center = np.array([0,.451,0]); radii = np.array([.319,.333,.316])
m.oval(center,radii,"b69acb",sides=44)
# Recess the face behind the ivory mask while preserving the back of the globe.
for points,_,_,_,_ in m.parts["Body"]["matte"]:
    dz=(points[:,2]-center[2])/radii[2]
    points[:,2]+=.120*np.clip((-dz-.15)/.85,0,1)**2


def point(lat, lon):
    return center+radii*[np.cos(lat)*np.cos(lon),np.sin(lat),np.cos(lat)*np.sin(lon)]


def facet(base, tip, n, width, variant):
    # Raised five-sided opal with a bevel, golden rim and off-center facet junction.
    axis = unit(tip-base)
    across = unit(np.cross(n,axis)); n = unit(np.cross(axis,across))
    def pt(t,u,h):
        return base+(tip-base)*t+across*u*width+n*h
    outline = [(0,0),(.26,.92),(.54,1),(.85,.51),(1,0),(.62,-.82),(.31,-.94)]
    # On this basis the outline traces clockwise looking inward.
    rings = [[pt(.48+(t-.48)*scale,u*scale,h) for t,u in outline][::-1]
             for scale,h in [(.79,-.017),(1,.001),(.91,.009)]]
    m.loft(rings,"d7afd3",bands=["8f78af","e6c39f"])
    outer=rings[-1]; ridge=pt(.46,-.13,.036)
    colors=["dcc0ef","aa96ce","efd09d","f7ddb1","b6b4ed","e1b6e7","b4a3db"]
    for i in range(len(outer)):
        m.surface([outer[i],outer[(i+1)%len(outer)],ridge],[(0,1,2)],colors[(i+variant)%len(colors)],"lens",True)


# The layered points sweep back from the face and curl down at the rear.
for row,(lat,count) in enumerate([(-1.13,8),(-.79,12),(-.41,14),(-.02,15),(.36,14),(.73,11),(1.06,8),(1.32,5)]):
    for j in range(count):
        lon=TAU*(j+.5*(row%2))/count
        start=point(lat,lon)
        if start[2] < -.09 and start[1] < .59 and abs(start[0])<.256:
            continue
        s=1 if start[0]>=0 else -1
        frontness=np.clip(-np.sin(lon),0,1)
        rise=.29*frontness + .26*(start[1]>.64) -.39*(1-frontness)
        endlat=np.clip(lat+rise,-1.51,1.52)
        tip=point(endlat,lon+s*(.51 if abs(np.cos(lat))>.4 else .78))
        n=unit((start-center)/radii**2)
        tip += n*(.040-.013*frontness)
        facet(start-n*.012,tip,n,.083 if abs(lat)<.95 else .068,row+j%3)

# The forward mask curves into a little ivory chin between the two eyes.
m.joint("Head",(0,.449,-.210))
m.sweep([(0,.231,-.190,.008,.012),(0,.269,-.211,.084,.058),(0,.337,-.230,.177,.076),
         (0,.423,-.223,.240,.093),(0,.508,-.189,.251,.111),(0,.580,-.168,.196,.104),
         (0,.627,-.155,.109,.071),(0,.658,-.124,.015,.022)],"e8cddc",sides=44)
for s in [-1,1]:
    p=np.array([s*.133,.443,-.282]); n=unit((s*.39,.055,-.92))
    u=unit(np.cross((0,1,0),n)); v=unit(np.cross(n,u))
    # Almond-shaped mineral eye set obliquely in the tilted facial disk.
    rows=[]
    for size,depth in [(1,0),(.93,.005),(.80,.010),(.61,.016),(.37,.020),(.02,.023)]:
        row=[]
        for a in np.arange(36)*TAU/36:
            x=.085*np.cos(a)*size
            y=.064*np.sin(a)*(1-.26*abs(np.cos(a)))*size-x*s*.33
            row.append(p+u*x+v*y+n*depth)
        rows.append(row)
    m.loft(rows,"553e6e",bands=["93669f","4f365f","81d4ed","67bbc9","37428b"],finish="lens")
    m.oval(p+n*.025+v*.017-u*.012,(.010,.012,.010),"fff2e7","signal",14)
    # Split eyebrow and cheek scales frame the jewel, echoing the painted mask.
    for j in range(3):
        start=np.array([s*(.026+.010*j),.49+.034*j,-.311+.016*j])
        tip=np.array([s*(.236-.014*j),.576+.056*j,-.205+.039*j])
        facet(start,tip,unit((s*.45,.36,-.82)),.041,1+j)
    for j in range(2):
        facet(np.array([s*(.17+.017*j),.365-.039*j,-.274+.020*j]),
              np.array([s*(.251+.009*j),.383-.028*j,-.198+.029*j]),n,.026,6-j)
m.sweep([(0,.377,-.308,.021,.016),(0,.371,-.327,.019,.013),
         (0,.352,-.343,.008,.008),(0,.342,-.340,.002,.002)],"ae744e",sides=10)
m.bake("sunlens")
