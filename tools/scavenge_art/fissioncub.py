"""Fissioncub: a stocky chocolate cub with golden ear rims and shoulder reactors."""
import numpy as np
from sculpt import TAU,rgb,unit
from terrestrial_studio import Studio,blend

m=Studio(); chocolate="674b41"; warm="99754e"; sand="e3b67b"
m.form([(-.329,.385,.095,.107),(-.248,.405,.212,.207),(-.112,.416,.238,.226),
        (.045,.403,.218,.204),(.190,.385,.241,.193),(.286,.389,.188,.167),(.360,.396,.071,.084)],chocolate,
       paint=lambda p,n:blend(rgb("574241"),rgb("957259"),.21+.41*np.clip(n[:,1],0,1)))
# A ring of overlapping ruff locks under each of the two shoulder cores.
for s in [-1,1]:
    p=np.array((s*.192,.457,-.108));normal=unit((s*.90,.36,-.20))
    u=unit(np.cross((0,1,0),normal));v=unit(np.cross(normal,u))
    for j in range(11):
        a=TAU*j/11;r=u*np.cos(a)+v*np.sin(a)
        root=p+r*.048;mid=p+r*.091+normal*.023;tip=p+r*.120+normal*.010
        m.stroke([(*root,.028,.032),(*mid,.031,.035),(*tip,.003,.004)],"a38638",sides=9)
    rings=[]
    for w,h in [(.092,0),(.084,.035),(.063,.046),(.041,.059),(.005,.064)]:
        rings.append([p+normal*h+(u*np.cos(a)+v*np.sin(a))*w for a in np.arange(30)*TAU/30])
    m.loft(rings,"e8ad29",bands=["a48531","e6b63a","ffd854","ffe97e"],finish="signal")
for s in [-1,1]:
    for rear in [0,1]:
        x=s*(.148 if rear else .144);z=.194 if rear else -.197
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.321,z))
        m.stroke([(x,.365,z,.104,.108),(x+s*.013,.258,z,.111,.110),
                  (x+s*.024,.143,z+.026*rear,.090,.102),(x+s*.023,.073,z-.017,.078,.096)],
                 chocolate,bands=[chocolate,"695045","61483c"],sides=22)
        m.oval((x+s*.018,.068,z-.044),(.087,.061,.113),"705245")
        for j in [-1,0,1]:
            dx=j*.043;dz=.009*abs(j)
            m.stroke([(x+s*.019+dx,.080,z-.122+dz,.021,.023),
                      (x+s*.019+dx,.054,z-.160+dz,.024,.024),
                      (x+s*.019+dx,.024,z-.186+dz,.007,.010)],"eac38e",finish="lens",sides=12)
m.joint("Tail",(0,.385,.30))
m.oval((0,.411,.350),(.072,.069,.071),"795c4b")
m.joint("Head",(0,.500,-.183))
m.form([(-.530,.602,.031,.042),(-.499,.614,.140,.111),(-.431,.641,.207,.165),
        (-.337,.650,.235,.195),(-.243,.642,.215,.177),(-.178,.620,.163,.134),
        (-.133,.576,.051,.060)],chocolate,paint=lambda p,n:blend(rgb("785748"),rgb("a67a53"),.32+.26*n[:,1]))
m.oval((0,.573,-.480),(.118,.085,.087),"e2b581")
for s in [-1,1]:
    # Rounded outer rim with a deep cocoa ear cup.
    p=np.array((s*.166,.778,-.271));n=unit((s*.31,.17,-1))
    u=unit(np.cross((0,1,0),n));v=unit(np.cross(n,u))
    rings=[]
    for r,d in [(.07,-.045),(.72,-.040),(1,-.008),(.96,.019),
                (.77,.039),(.62,.034),(.52,.018),(.06,-.006)]:
        rings.append([p + u*np.cos(a)*.098*r + v*np.sin(a)*.108*r + n*d
                      for a in np.arange(44)*TAU/44])
    m.loft(rings,sand,bands=["765749","9e7654","dbb789","e3bf8d","d7ad7e","6b4a3e","624137"])
    m.eye((s*.119,.661,-.465),(s*.53,.13,-.84),.045,.052,"dd9237","705044")
    m.stroke([(s*.057,.727,-.464,.003,.004),(s*.087,.746,-.456,.015,.011),
              (s*.114,.743,-.440,.019,.012),(s*.138,.727,-.421,.004,.004)],"b88a59",sides=13)
    # Golden cheek sparks spread over the outer cheek and remain visible from the flanks.
    for j,(x,y,z,r) in enumerate([(.149,.598,-.458,.021),(.173,.605,-.439,.016),
                                   (.193,.626,-.408,.015),(.166,.582,-.435,.010),(.210,.617,-.378,.009)]):
        m.oval((s*(x+.012),y,z-.023),(r,r*.82,r*.64),"f6d44c" if j else "ffe866","signal",16)
    m.stroke([(0,.558,-.560,.003,.003),(s*.028,.549,-.558,.004,.004),
              (s*.060,.552,-.550,.003,.003),(s*.079,.563,-.536,.002,.002)],"815840",sides=8)
    for j in range(3):
        m.stroke([(s*(.119+j*.030),.717-j*.019,-.229,.043,.038),
                  (s*(.156+j*.028),.752-j*.019,-.177,.044,.039),
                  (s*(.179+j*.025),.788-j*.023,-.123,.004,.004)],"81614d")
m.stroke([(0,.569,-.559,.009,.009),(0,.589,-.557,.035,.020),(0,.608,-.554,.037,.020),
          (0,.619,-.551,.017,.014)],"4b3330",finish="lens",sides=20)
for j in range(5):
    x=(j-2)*.027
    m.stroke([(x,.792,-.299,.031,.032),(x+.013,.831,-.285,.037,.038),
              (x+.038,.855,-.247,.028,.027),(x+.059,.874,-.216,.004,.004)],
             "82644b" if j%2 else "886a51",sides=13)
m.write("fissioncub")
