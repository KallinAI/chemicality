"""Bogpuffer: an olive pufferfish with leaf fins, a puffed cream belly and fern thorns."""
import numpy as np
from sculpt import TAU, rgb, unit
from field_forms import FieldSculpt, tint

fish=FieldSculpt()
center=np.array([0,.456,0])
radii=np.array([.335,.306,.365])


def skin(lat, lon):
    d=np.array([np.cos(lat)*np.cos(lon),np.sin(lat),np.cos(lat)*np.sin(lon)])
    return center+d*radii


fish.oval(center,radii,"adc450",sides=64)
for points,normals,cols,_,_ in fish.parts["Body"]["matte"]:
    x,y,z=((points-center)/radii).T
    belly=np.clip((.24-y)*1.6,0,1)
    dapple=np.sin(x*18+np.cos(y*8))*np.cos(z*17+y*11)
    dark=np.clip((dapple-.20)*1.8,0,1)*np.clip(y+.72,0,1)
    cols[:,:3]=tint("87aa48","e5d77c",belly)
    cols[:,:3]+=(rgb("688b48")-cols[:,:3])*dark[:,None]*.52
# Low hornlets punctuate the belly and flanks. Each thorn grows out of a raised shield.
for lat,count in [(-.87,8),(-.35,13),(.16,13),(.68,8)]:
    for i in range(count):
        a=TAU*i/count+lat*1.45
        base=skin(lat,a);n=unit((base-center)/radii**2)
        if base[2]<-.245 or (abs(base[0])>.29 and abs(base[1]-.44)<.11):
            continue
        length=.045+.023*(.5+.5*np.cos(a*7+lat))
        fish.sweep([(*(base-n*.009),.034,.030),(*(base+n*.016),.030,.027),
                    (*(base+n*length+[0,-.008,.009]),.011,.010),
                    (*(base+n*(length+.016)+[0,-.011,.017]),.002,.002)],
                   "b7a353",sides=12,bands=["91a44b","cbbe6a","a78145"])
# The dorsal fern has a swept central blade flanked by a pair of younger curled fronds.
for s,height,tip in [(0,.211,.135),(-1,.138,.058),(1,.151,.064)]:
    x=s*.105;z=.015+.033*abs(s)
    base=skin(1.20,.6) if not s else np.array([x,.72,z])
    fish.sweep([(x,.696,z,.039,.068),(x+s*.014,.759,z+.003,.051,.079),
                (x+s*.033,.755+height*.57,z+.04,.040,.058),
                (x+s*.058,.751+height*.86,z+.081,.024,.031),
                (x+s*.066,.742+height,z+tip,.002,.002)],"678535",sides=18)
    fish.filament([(x,.735,z-.043,.009),(x+s*.019,.752+height*.38,z-.026,.006),
                   (x+s*.047,.750+height*.72,z+.052,.002)],"b4ca54")
# Bulging orbital rims slope forward. The large green eyes have golden lower irises.
for s in [-1,1]:
    p=np.array([s*.175,.539,-.252])
    n=np.array([s*.48,.11,-.86])
    for off,size,shade,finish in [(0,(.104,.104,.091),"798b37","matte"),(.024,(.094,.094,.076),"3c542d","lens"),
                                  (.042,(.084,.084,.066),"b1c84f","lens"),(.071,(.062,.069,.047),"313f2e","lens")]:
        fish.oval(p+n*off,size,shade,finish)
    fish.oval(p+n*.104+[-.013,.021,-.007],(.019,.019,.011),"ffedc1","signal")
    fish.oval(p+n*.106+[.014,-.014,0],(.006,.007,.005),"c9dc86","lens")
# Annular lips curl back into the dark interior; two nostrils sit above.
rings=[]
for w,h,z in [(.043,.030,-.336),(.063,.050,-.359),(.058,.041,-.387),
              (.037,.028,-.392),(.029,.020,-.375),(.009,.010,-.365)]:
    rings.append([(w*np.cos(a),.416+h*np.sin(a),z) for a in -np.arange(32)*TAU/32])
fish.loft(rings,"d4be65",bands=["ccb65f","e1c87b","99743c","675034","383528"])
for s in [-1,1]:
    fish.oval((s*.043,.482,-.361),(.010,.007,.006),"746139",sides=14)


def leaf_fin(start,end,breadth,axis):
    """A pleated, lobed fan with translucent-looking interradial panels."""
    start,end=np.array(start),np.array(end)
    along=unit(end-start)
    width=unit(np.array(axis)-along*np.dot(axis,along));normal=np.cross(along,width)
    rows=[]
    for t,w in [(0,.08),(.13,.28),(.36,.62),(.62,.94),(.80,1),(.94,.70),(1,.01)]:
        ring=[]
        for a in np.arange(56)*TAU/56:
            v=np.cos(a); lobe=np.cos(4.5*v*np.pi)*t*t
            ring.append(start+(end-start)*(t+.043*lobe)+width*v*breadth*w+
                        normal*np.sin(a)*(.007+.022*w+.008*lobe))
        rows.append(ring)
    count=len(fish.parts[fish.group]["matte"])
    fish.loft(rows,"b6ca54")
    for p,_,c,_,_ in fish.parts[fish.group]["matte"][count:]:
        rel=p+fish.joints[fish.group]-start
        u=rel@along / np.linalg.norm(end-start)
        v=rel@width/(breadth*np.maximum(.17,np.sin(np.clip(u,0,1)*np.pi*.86)))
        c[:,:3]=tint("748d43","dce47e",.50+.39*np.cos(v*12)**2-.28*u)
for s in [-1,1]:
    base=(s*.272,.432,.010)
    fish.joint("Flipper%s"%("L" if s<0 else "R"),base)
    leaf_fin(base,(s*.524,.459,.096),.116,(0,1,0))
fish.joint("Tail",(0,.433,.264))
fish.sweep([(0,.439,.252,.130,.104),(0,.449,.339,.087,.079),(0,.473,.415,.054,.049)],"81a349",sides=22)
leaf_fin((0,.464,.383),(.011,.486,.655),.169,(0,1,0))
fish.bake("bogpuffer")
