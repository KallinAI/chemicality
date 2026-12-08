"""Dreamdrift's pearlescent scalloped bell and freely twisting ribbon tentacles."""
import numpy as np
from sculpt import TAU, rgb, unit
from field_forms import FieldSculpt, tint

jelly=FieldSculpt()
angles=np.arange(104)*TAU/104


def bell(a,t):
    # The sides rise continuously from the pendant lobes to a smooth pink crown.
    # t is latitude from lip to crown. Keep the lobes at the margin.
    r=np.cos(t)
    lobe=.5+.5*np.cos(a*10+.24)
    rr=r*(.92+.115*lobe*np.exp(-6*t))
    return np.stack([.394*rr*np.cos(a),.570+.344*np.sin(t)-.043*lobe*np.exp(-7*t),
                     -.363*rr*np.sin(a)],axis=-1)

rings=[]
for r,h in [(.02,.559),(.32,.549),(.58,.542),(.77,.542),(.93,.551)]:
    rings.append([(r*.388*np.cos(a),h-.036*r**3*(.5+.5*np.cos(10*a+.24)),-r*.359*np.sin(a)) for a in angles])
for t in np.linspace(0,1.567,49):
    rings.append(bell(angles,t))
jelly.loft(rings,"d49acb")
for pts,_,cols,uv,_ in jelly.parts["Body"]["matte"]:
    x,y,z=pts.T
    a=np.arctan2(-z/.363,x/.394)
    r=np.hypot(x/.394,z/.363)
    top=np.clip((y-.53)/.38,0,1)
    underside=np.clip((.565-y)*46,0,1)
    wash=.54+.21*np.sin(a*3.0+top*4)+.16*np.cos(a*6.0-top*6)
    color=tint("c281bd","edb3db",wash)
    lip=.583-.043*(.5+.5*np.cos(a*10+.24))
    rim=np.exp(-((y-lip)/.012)**2)
    # Faint radial canals beneath the surface and opalescent rings along the veil.
    radial=np.exp(-((np.sin(a*5+.08*np.sin(top*10)))/.10)**2)*r**2
    color+=(rgb("ffe1eb")-color)*np.clip(.58*rim+.18*radial,0,1)[:,None]
    color+=(rgb("b483bd")-color)*(.65*underside)[:,None]
    cols[:,:3]=color

# A sleepy eyelash on each side bends with the face shell, not a flat overlay.
# Front is at a=pi/2; positive offset traces toward local -X.
for s in [-1,1]:
    path=[]
    for j,t in enumerate(np.linspace(0,1,13)):
        az=np.pi/2+s*(.205+.272*t)
        lat=.323-.085*np.sin(np.pi*t)+.019*t
        p=bell(np.array(az),np.array(lat))
        n=unit([np.cos(az)*np.cos(lat),np.sin(lat),-np.sin(az)*np.cos(lat)])
        path.append((*(p+n*.002),.002+.008*np.sin(np.pi*t)**.65))
    jelly.filament(path,"69416e",sides=12)
    a=np.pi/2+s*.435
    p=bell(np.array(a),np.array(.274))
    jelly.filament([(*p,.006),(*(p+[s*.014,.008,-.001]),.005),(*(p+[s*.020,.017,.001]),.001)],"805077")
mouth=[]
for u in np.linspace(-1,1,17):
    az=np.pi/2+u*.102
    lat=.167+.032*np.cos(u*np.pi*2)
    p=bell(np.array(az),np.array(lat))
    n=unit([np.cos(az)*np.cos(lat),np.sin(lat),-np.sin(az)*np.cos(lat)])
    mouth.append((*(p+n*.003),.002+.0025*(1-abs(u))))
jelly.filament(mouth,"985980")
# Small opal iridophores are clustered high on the crown, clear of the face.
for a in [1.36,2.56,3.72,5.41]:
    for da,lat,sz in [(0,.92,.018),(.15,.79,.009),(-.11,1.05,.008)]:
        p=bell(np.array(a+da),np.array(lat))
        jelly.oval(p,(sz,sz*.64,sz),"f9dced","lens",sides=14)
# A soft mouth in the underside, surrounded by short oral arms.
jelly.oval((0,.503,0),(.135,.057,.123),"b784bc")
for i in range(4):
    a=i*TAU/4+.34
    d=np.array([np.cos(a),0,np.sin(a)]); across=np.array([-d[2],0,d[0]])
    path=[]
    for y,r,l,w in [(.541,.066,0,.042),(.490,.092,.012,.043),(.438,.091,.035,.048),
                    (.391,.061,.052,.035),(.355,.072,.058,.021),(.350,.092,.045,.004)]:
        path.append((*(r*d+l*across+[0,y,0]),w,w*.67))
    jelly.sweep(path,"d29dce",sides=20)
# Each arm hangs in a different S curve, flattening into a gently helical ribbon
# with a darker core, pale borders and a turned-up tip.
for i in range(7):
    a=TAU*i/7+.20
    d=np.array([np.cos(a),0,np.sin(a)]); across=np.array([-d[2],0,d[0]])
    pivot=d*.217+[0,.552,0]
    jelly.joint("Tendril%d"%i,pivot)
    phase=.88*i
    length=.39+.095*(.5+.5*np.sin(phase*2))
    rings=[]
    ts=np.linspace(0,1,30)
    for t in ts:
        center=pivot+across*(.066*np.sin(t*TAU+.46*phase)-.066*np.sin(.46*phase)) + d*(.067*np.sin(t*4.6)-.029*t)
        center[1]-=length*t-.046*t**7
        w=np.interp(t,[0,.18,.38,.62,.81,1],[.034,.054,.041,.048,.031,.002])
        twist=.75*np.sin(t*6+phase)+t*.7
        u=d*np.cos(twist)+across*np.sin(twist)
        v=across*np.cos(twist)-d*np.sin(twist)
        rings.append([center+w*np.cos(angle)*u+w*.55*np.sin(angle)*v for angle in np.arange(22)*TAU/22])
    jelly.loft(rings,"cc93d0")
    for pts,normals,colors,_,_ in jelly.parts[jelly.group]["matte"]:
        y=(pts+pivot)[:,1]
        pigment=.45+.30*(normals@across)+.17*np.cos(y*19+phase)
        colors[:,:3]=tint("a878ba","ecc5e6",pigment)
jelly.bake("dreamdrift")
