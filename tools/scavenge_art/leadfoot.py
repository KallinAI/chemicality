"""A ponderous lead pillbug with a blunt beak, plated dome and broad digging toes."""
import math
import numpy as np
from faceted_scutes import PlateStudio
from porcelain import MaskSurface
from opal import mask_plate
from sculpt import rgb
from veined_scutes import scute

m=PlateStudio()
m.oval((0,.315,.063),(.262,.235,.340),"514b51")

def dome(t,a,lift=0):
    return np.array([( .280+lift)*np.cos(t)*np.sin(a),
                     .290+(.297+lift)*np.cos(t)*np.cos(a),
                     .045+(.382+lift)*np.sin(t)])

def slab(t0,t1,a0,a1,seed):
    # Beveled lead plaques wrap the back and sweep down to the shoulder seam.
    ts=(t0+t1)/2; aa=(a0+a1)/2
    outline=[(-.86,-1),(.73,-1),(1,-.73),(1,.66),(.78,.94),(-.53,1),(-.96,.76),(-1,-.74)]
    rings=[]
    for r,h in [(.10,-.009),(.86,-.006),(1,.002),(.96,.010),(.88,.021),(.66,.031),(.30,.039),(.025,.043)]:
        ring=[]
        for u,v in outline:
            t=ts+u*(t1-t0)*.50*r
            a=aa+v*(a1-a0)*.50*r
            t+=.087*(np.cos(a)-np.cos(aa))
            ring.append(dome(t,a,h))
        rings.append(ring)
    first=len(m.parts["Body"]["alloy"])
    m.loft(rings,"817e81",finish="alloy")
    for p,n,c,_,_ in m.parts["Body"]["alloy"][first:]:
        x,y,z=p.T
        mottled=.48+.22*np.sin(42*x+8*np.cos(z*13))+.15*np.cos(65*y-24*z)+.1*np.sin(seed+x*109)
        c[:,:3]=rgb("51505c")+(rgb("a6a3a2")-rgb("51505c"))*mottled[:,None]
        tarnish=np.clip((np.sin(23*x+18*z+seed)+np.cos(28*y-31*z)-1.02),0,.58)
        c[:,:3]+=(rgb("b68f69")-c[:,:3])*tarnish[:,None]
    line=[(*v,.004,.004) for v in rings[3]+[rings[3][0]]]
    m.stroke(line,"ae8a66",finish="alloy",sides=7)

# A wide dorsal crown flanked by aprons of progressively smaller scales.
for row,(a0,a1) in enumerate([(-1.80,-1.08),(-1.09,-.39),(-.40,.40),(.39,1.09),(1.08,1.80)]):
    bounds=[-1.36,-.72,-.13,.51,1.38] if row%2==0 else [-1.34,-.93,-.37,.26,.79,1.37]
    for j,(t0,t1) in enumerate(zip(bounds,bounds[1:])):
        slab(t0,t1,a0,a1,j+row)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.144,.047,.242]):
        x=s*(.178+.018*(j==1))
        m.joint("Leg"+side+str(j),(x,.241,z))
        m.stroke([(x,.276,z,.086,.082),(x+s*.032,.198,z+.012,.081,.074),
                  (x+s*.035,.127,z-.012,.066,.069),(x+s*.038,.085,z-.041,.068,.069)],
                 "70666a",bands=["524c55","75696b","60585c"],sides=16)
        scute(m,(x+s*.044,.227,z+.024),(x+s*.070,.140,z-.044),.054,(s,.46,-.29),
              "5f595e","9f9290","aa876b",depth=.24,seed=j)
        for toe in [-1,1]:
            xx=x+s*(.042+.028*toe)
            m.stroke([(xx,.087,z-.048,.043,.041),(xx,.072,z-.089,.043,.037),
                      (xx,.049,z-.117,.031,.027),(xx,.026,z-.130,.008,.009)],
                     "aa9685",sides=14,bands=["786e70","b39f8d","9d8b80"])
m.joint("Head",(0,.274,-.211))
sections=[(-.431,.239,.022,.029),(-.400,.250,.075,.060),(-.349,.285,.135,.098),
          (-.285,.308,.165,.129),(-.209,.310,.145,.119),(-.151,.281,.075,.079)]
m.form(sections,"7b7374")
mask=MaskSurface(sections)
for s in [-1,1]:
    mask_plate(m,mask,s,(-.415,-.193),(.23,.62),.35,.026,("695e62","a9a1a0","bc946c"))
    mask_plate(m,mask,s,(-.378,-.194),(.95,1.12),.22,.024,("666470","97939b","bc976f"))
    mask_plate(m,mask,s,(-.351,-.180),(1.83,1.57),.22,.016,("524e56","8c7c73","aa805b"))
    m.eye((s*.108,.292,-.350),(s*.67,.18,-.72),.049,.044,"19b6d6","4d424d")
    mask.ridge(m,s,[(-.414,.96,.004,.003),(-.404,1,.006,.007),(-.394,1.05,.003,.003)],"493f45")
    m.stroke([(s*.049,.238,-.403,.024,.026),(s*.044,.211,-.409,.019,.015),
              (s*.033,.195,-.411,.005,.006)],"75636a",sides=11)
m.write("leadfoot")
