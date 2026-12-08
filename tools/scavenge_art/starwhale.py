"""Starwhale, sculpted around the blunt rostrum and high, curling flukes of Xe's first form."""
import numpy as np
from scipy.interpolate import PchipInterpolator

from field_finish import shade_recesses
from sculpt import Model, TAU, rgb

m = Model()
# Nose-to-peduncle cross sections: axial position, centre height, width and height.
sections = np.array([
    [-.67,.586,.012,.016],[-.652,.585,.115,.103],[-.60,.582,.224,.190],
    [-.48,.574,.316,.266],[-.33,.563,.363,.306],[-.16,.546,.378,.323],
    [.045,.525,.357,.300],[.225,.513,.298,.240],[.38,.516,.215,.166],
    [.52,.551,.135,.108],[.60,.589,.100,.088],[.656,.635,.067,.062],
])
profile = PchipInterpolator(sections[:,0], sections[:,1:], axis=0)


def skin(z, angle, relief=0):
    cy, w, h = profile(z).T
    cs, sn = np.cos(angle), np.sin(angle)
    # Pleats run with the throat and peter out before the root of the flukes.
    jaw = np.clip((.15-sn)*3.8,0,1)*np.clip((.32-z)*3.5,0,1)
    folds = .007 * jaw * np.clip((z + .665) / .17, 0, 1) * np.cos(19*angle + z*1.3)
    return np.stack(((w+relief+folds)*cs, cy+(h+relief+folds)*sn, np.broadcast_to(z, cs.shape)), axis=-1)


rings = []
angles = np.linspace(0, TAU, 100, endpoint=False)
for z in np.linspace(-.67,.656,85):
    rings.append(skin(z,angles))
m.loft(rings, "58448f")
for points, normals, colors, uv, _ in m.parts["Body"]["matte"]:
    x, y, z = points.T
    cy,w,h = profile(z).T
    a = np.arctan2((y-cy)/h,x/w)
    sn = np.sin(a)
    cloud = .5 + .25*np.sin(2*a+8*z) + .25*np.cos(5*a-9*z)
    cols = rgb("40366d") + (rgb("9159a5")-rgb("40366d"))*cloud[:,None]
    # The lip line sweeps upward over the nose, then falls away behind the eye.
    line = -.18 + .37*np.clip((-.22-z)/.40,0,1) - .50*np.clip((z+.17)/.63,0,1)
    throat = np.clip((line-sn)*12,0,1)*np.clip((.55-z)*6,0,1)
    ivory = rgb("d6abd1")+(rgb("f0d9e4")-rgb("d6abd1"))*np.clip(-sn,0,1)[:,None]
    ribs = 1 - .18*np.clip((z+.64)/.14,0,1)*(.5-.5*np.cos(19*a+z*1.3))
    colors[:,:3] = cols + (ivory*ribs[:,None]-cols)*throat[:,None]
    lip = np.exp(-((sn-line)/.055)**2)*np.clip((.22-z)*4,0,1)
    colors[:,:3] *= 1-.45*lip[:,None]

# Constellations are small raised marks that hug the curved flanks.
rng = np.random.default_rng(54)
for side in [-1,1]:
    for i in range(62):
        z = rng.uniform(-.52,.45)
        a = rng.uniform(.06,1.52)
        a = a if side>0 else np.pi-a
        large = i%11 == 0
        span = rng.uniform(.006,.013)*(2.4 if large else 1)
        base = skin(z,np.array(a),.002)
        vertices = [base]
        for j in range(8):
            t = TAU*j/8
            r = span*(.29 if large and j%2 else 1)
            vertices.append(skin(z+r*np.sin(t),np.array(a+r*np.cos(t)/.27),.003))
        m.surface(vertices,[(0,j+1,(j+1)%8+1) for j in range(8)],"f9d9fb" if large else "d5a6e0","signal")


def oval(at,radii,color,finish="matte"):
    m.orb(at,radii,color,sides=24,rings=15,finish=finish)


for side in [-1,1]:
    eye = np.array((side*.296,.641,-.434))
    normal = np.array((side*.81,.17,-.56))
    across = np.array((side*.57,0,.82))
    up = np.array((0,1,0))
    ring_list = []
    for width,height,depth in [(.089,.093,0),(.080,.083,.018),(.067,.071,.029),
                                (.049,.054,.040),(.031,.039,.048),(.006,.008,.051)]:
        ring = [eye+across*width*np.cos(t)+up*height*np.sin(t)+normal*depth for t in angles[::4]]
        ring_list.append(ring if side<0 else ring[::-1])
    m.loft(ring_list,"341f4b",finish="lens",bands=["443053","3b2047","bc5897","ed8ebe","261b39"])
    oval(eye+normal*.051+up*.022-across*.014,(.012,.014,.010),"fceafc","signal")

    # Broad tapered pectoral fins with a lifted leading edge and pearly undersides.
    origin = (side*.26,.453,-.14)
    m.joint("FlipperL" if side<0 else "FlipperR",origin)
    path = [(side*.248,.465,-.17,.081,.053),(side*.33,.409,-.125,.121,.057),
            (side*.427,.331,-.025,.121,.048),(side*.505,.255,.095,.086,.035),
            (side*.561,.229,.189,.045,.022),(side*.576,.235,.240,.004,.003)]
    m.sweep(path,"9764b5",guide=(0,0,1),sides=26)
    for points,normals,colors,_,_ in m.parts[m.group]["matte"]:
        fraction=np.clip((np.abs(points[:,0]+origin[0])-.26)/.33,0,1)
        colors[:,:3]=rgb("665190")+(rgb("ecb5da")-rgb("665190"))*(.62*fraction+.27*np.clip(-normals[:,1],0,1))[:,None]
    m.group="Body"

# Paired blowholes sit inside a subtle crest above the brow.
for s in [-1,1]:
    oval((s*.026,.863,-.283),(.012,.007,.028),"59416f")
m.joint("Tail",(0,.55,.49))
m.sweep([(0,.555,.494,.13,.105),(0,.599,.606,.107,.095),
         (0,.675,.696,.082,.079),(0,.767,.738,.065,.064),
         (0,.832,.747,.050,.045)],"805b9e",sides=30)
for s in [-1,1]:
    m.sweep([(0,.786,.733,.076,.051),(s*.081,.836,.758,.140,.048),
             (s*.182,.893,.811,.153,.049),(s*.284,.957,.846,.103,.034),
             (s*.348,1.019,.854,.036,.022),(s*.367,1.062,.849,.003,.003)],
            "b088c9",guide=(0,.72,.70),sides=28)
for joint,finishes in m.parts.items():
    for finish,pieces in finishes.items():
        for points,normals,colors,uv,_ in pieces:
            if joint=="Tail":
                y=(points+m.joints[joint])[:,1]
                hue=np.clip((y-.61)*2.3 + .16*normals[:,1],0,1)
                colors[:,:3]=rgb("66518d")+(rgb("d397c7")-rgb("66518d"))*hue[:,None]
            uv[:,0]={"matte":.125,"lens":.5,"signal":.875}[finish]
            if finish=="signal":
                uv[:,1]=.87
shade_recesses(m)
m.save("wild-starwhale")
