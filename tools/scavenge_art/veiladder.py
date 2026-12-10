"""Veiladder, a lavender coil with a pleated, green-edged cobra veil and a forked tongue."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from sculpt import TAU, unit
from field_forms import FieldSculpt, tint
from field_finish import save_field_sculpt
from woodland_shapes import eyes

m=FieldSculpt()


def scaled_spine(points, ventral=False):
    """Parallel-transported sections carry crossing rows of pale, iridescent scales."""
    controls=np.array(points); distances=np.r_[0,np.cumsum(np.linalg.norm(np.diff(controls[:,:3],axis=0),axis=1))]
    length=distances[-1]
    ts=np.linspace(0,length,max(22,int(length*106)))
    rows=PchipInterpolator(distances,controls,axis=0)(ts)
    tangents=np.gradient(rows[:,:3],axis=0)
    angles=np.arange(42)*TAU/42
    rings=[]; colors=[]
    lateral=np.array([1.,0.,0.])
    for t,(x,y,z,w,h),direction in zip(ts,rows,tangents):
        f=unit(direction)
        lateral=unit(lateral-f*np.dot(f,lateral))
        vertical=np.cross(f,lateral)
        rad=np.cos(angles)[:,None]*lateral+np.sin(angles)[:,None]*vertical
        rings.append([x,y,z]+w*np.cos(angles)[:,None]*lateral+h*np.sin(angles)[:,None]*vertical)
        # Cross-hatched pigment follows the tapered spine even where the coil turns over.
        bands=np.maximum(np.cos(8*angles+t*81),np.cos(8*angles-t*81))
        edge=np.clip((bands-.76)*4,0,1)
        grain=.5+.5*np.cos(3*angles-9*t+np.sin(t*7))
        c=tint("a071b4","d7a3ce",.17+.49*grain+.38*edge)
        if ventral:
            belly=np.clip((-rad[:,2]-.12)*1.5,0,1)
            bellycolor=tint("bb98b0","efd6bd",.55+.29*np.cos(t*86)+edge*.14)
            c=c*(1-belly[:,None])+bellycolor*belly[:,None]
        colors.append(c)
    start=len(m.parts[m.group]["matte"])
    m.loft(rings,"bf8fbd")
    pieces=m.parts[m.group]["matte"][start:]
    pieces[0][2][:,:3]=np.concatenate(colors)
    pieces[1][2][:,:3]=colors[0];pieces[2][2][:,:3]=colors[-1]


# One broad sloping coil anchors the hood; the slender terminal coil lifts off the floor.
angle=np.linspace(-.74*np.pi,1.29*np.pi,18)
path=[]
for j,a in enumerate(angle):
    t=j/(len(angle)-1)
    path.append((.295*np.cos(a)*(1-.19*t),.111+.115*t+.024*np.sin(a),
                 .245*np.sin(a)+.020,.079+.029*t,.077+.029*t))
path += [(-.060,.292,-.199,.089,.091),(.006,.365,-.174,.079,.082),
         (.025,.448,-.115,.076,.074)]
scaled_spine(path)
start=path[0]
m.joint("Tail",start[:3])
scaled_spine([start,(-.297,.093,-.076,.067,.065),(-.326,.069,.059,.050,.048),
              (-.238,.065,.173,.036,.033),(-.105,.086,.226,.026,.023),
              (-.032,.122,.235,.017,.015),(-.051,.163,.212,.009,.008),
              (-.099,.184,.187,.001,.001)])

m.joint("Neck",(.020,.416,-.138))
scaled_spine([(.015,.377,-.161,.080,.084),(.026,.451,-.119,.083,.082),
              (.018,.539,-.086,.101,.091),(-.006,.623,-.093,.111,.096),
              (-.017,.697,-.136,.105,.090),(0,.750,-.209,.079,.070)],True)

# Fan panels share the neck pivot. Their ruffled, translucent-looking border
# curls forward above the shoulders; it falls away towards the front of the neck.
for s in [-1,1]:
    verts=[]; triangles=[]; shades=[]
    levels=33; width_steps=18
    for i in range(levels):
        t=i/(levels-1)
        span=(np.sin(np.pi*t)**.64)*(.17+.09*t)
        rootx=.060+.012*np.sin(t*np.pi)
        rootz=-.113+.063*np.sin(t*np.pi)-.082*t**3
        y=.415+.386*t
        for j in range(width_steps):
            u=j/(width_steps-1)
            pleat=np.sin(t*6*np.pi-u*2.6+.5)
            tipfold=.039*np.sin(t*4*np.pi+.8)*u**2
            v=(s*(rootx+span*u),y+.042*u*np.sin(np.pi*t)+.013*pleat*u*u,
               rootz+.143*u+.032*pleat*u+tipfold)
            verts.append(v)
            mix=np.clip(1.55*(u-.24)+.12*np.sin(t*16-u*5),0,1)
            mullion=(.5+.5*np.cos(t*6*np.pi-u*2.6+.5))**7
            base=tint("865c9d","bba2c4",.3+.48*mullion)
            green=tint("73866f","c6c99a",.23+.53*mullion+.13*u)
            shades.append(base*(1-mix)+green*mix)
    for i in range(levels-1):
        for j in range(width_steps-1):
            a=i*width_steps+j;b=a+width_steps
            triangles.extend([(a,b,a+1),(a+1,b,b+1)])
    # Closed skins give each fan a visible edge when the snake turns away.
    verts=np.array(verts);triangles=np.array(triangles)
    if s<0: triangles=triangles[:,::-1]
    for back in [False,True]:
        m.surface(verts+[0,0,.012 if back else 0],triangles[:,::-1] if back else triangles,"aa91b6")
        m.parts[m.group]["matte"][-1][2][:,:3]=np.array(shades)*(.84 if back else 1.)
    outer=verts[width_steps-1::width_steps]
    m.filament([(*v,.005+.002*np.sin(i*np.pi/(levels-1))) for i,v in enumerate(outer)],"b1bb90",sides=8)
    for i in [6,12,18,24,29]:
        ray=[verts[(i-max(0,j//6))*width_steps+j] for j in range(0,width_steps,2)]
        m.filament([(*(v-[0,0,.004]),.004*(1-j/len(ray))+.001) for j,v in enumerate(ray)],
                   "b5a4b6",sides=6)

m.joint("Head",(-.002,.719,-.172))
m.sweep([(0,.730,-.366,.012,.009),(0,.741,-.344,.059,.027),(0,.751,-.303,.103,.042),
         (0,.766,-.252,.132,.064),(0,.774,-.19,.134,.076),(0,.768,-.125,.104,.063),
         (0,.756,-.096,.058,.035)],"b28abc",sides=32)
m.sweep([(0,.725,-.353,.021,.006),(0,.721,-.313,.074,.014),
         (0,.722,-.251,.104,.024),(0,.729,-.174,.084,.028)],"c5a2ba",sides=20)
for s in [-1,1]:
    p=np.array([s*.092,.770,-.290]); n=unit((s*.70,.28,-.66))
    eyes(m,p,n,.042,.029,"dc9ccb",pupil="42334e",sclera="70506e",slit=.30)
    m.sweep([(s*.034,.797,-.320,.007,.005),(s*.079,.808,-.278,.022,.011),
             (s*.105,.817,-.227,.026,.014),(s*.112,.830,-.178,.022,.011),
             (s*.127,.859,-.112,.001,.002)],"c9a1ce",sides=12)
    for j in range(3):
        x=s*(.024+.035*j)
        m.sweep([(x,.812,-.248+j*.012,.011,.008),(x,.838-j*.007,-.195,.022,.013),
                 (x+s*.005,.842-j*.007,-.146,.017,.012),
                 (x+s*.018,.849-j*.004,-.098+j*.006,.002,.002)],"baa0c9",sides=12)
    m.oval((s*.039,.761,-.336),(.005,.004,.005),"755375")
m.filament([(0,.728,-.344,.006),(0,.720,-.384,.006),(.014,.696,-.415,.004)],"d891c0")
for s in [-1,1]:
    m.filament([(.014,.696,-.415,.004),(.015+s*.011,.686,-.435,.003),
                (.015+s*.018,.688,-.454,.0008)],"dc9fc9")
save_field_sculpt(m,"veiladder",joint_parents={"Head":"Neck"})
