"""Bellroot as a young ivory elephant with scalloped, bell-flower ears."""
import numpy as np
from sculpt import TAU, rgb
from terrestrial_studio import Studio, blend

m=Studio()
milk, ivory, honey="f3d9b3","e4bc8d","e8a540"
m.form([(-.38,.50,.13,.15),(-.31,.483,.239,.232),(-.15,.468,.282,.275),
        (.04,.457,.288,.261),(.236,.444,.259,.252),(.343,.457,.179,.212),(.41,.464,.046,.068)],ivory,
       paint=lambda p,n:blend(rgb("c99a71"),rgb("f2d5ad"),.58+.40*n[:,1]))
for s in [-1,1]:
    for rear in [0,1]:
        x=s*.169; z=.196 if rear else -.214
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.365,z))
        m.stroke([(x,.407,z,.097,.110),(x,.315,z+.012,.098,.108),(x,.198,z+.008,.085,.092),
                  (x,.107,z,.085,.093),(x,.050,z-.022,.095,.106),(x,.012,z-.022,.092,.099)],
                 ivory,sides=25,bands=[ivory,"e6c69f","dfb88c","dcb585","cda476"])
        for toe in range(3):
            a=(toe-1)*.49
            m.oval((x+.086*np.sin(a),.045,z-.018-.097*np.cos(a)),(.023,.027,.013),"efce94",detail=14)
m.joint("Tail",(0,.45,.33))
m.stroke([(0,.47,.335,.043,.040),(.044,.423,.403,.034,.033),(.103,.335,.45,.025,.026),
          (.149,.278,.441,.021,.022),(.177,.264,.408,.018,.017),(.179,.30,.382,.013,.016)],"be936d")
m.oval((.174,.313,.381),(.027,.040,.023),"be926d")

m.joint("Head",(0,.566,-.244))
m.form([(-.568,.600,.079,.100),(-.531,.622,.155,.181),(-.472,.640,.209,.21),
        (-.367,.648,.239,.233),(-.263,.643,.206,.202),(-.199,.609,.091,.136)],milk)
# Supple, pendulous trunk curls back at its tip. Gold folds interrupt its underside.
trunk=[(0,.622,-.518,.095,.095),(0,.553,-.557,.092,.089),(.006,.466,-.589,.082,.084),
       (.019,.399,-.620,.076,.074),(.038,.352,-.667,.067,.063),(.064,.335,-.716,.057,.059),
       (.091,.345,-.757,.053,.055),(.102,.367,-.772,.048,.042)]
m.stroke(trunk,ivory,sides=28)
for k,(x,y,z,w,d) in enumerate(trunk[1:5]):
    m.stroke([(x-w*.74,y+.004,z-d*.56,.0015,.002),(x-w*.35,y-.007,z-d*.84,.0025,.003),
              (x,y-.010,z-d*.98,.003,.003),(x+w*.48,y-.005,z-d*.77,.002,.002),
              (x+w*.75,y+.003,z-d*.54,.001,.001)],"bb987b",sides=7)
for s in [-1,1]:
    m.oval((.101+s*.017,.380,-.796),(.011,.008,.010),"927056",detail=14)
    m.eye((s*.145,.672,-.504),(s*.57,.12,-.82),.046,.058,"a76e3b","ae7d59")
    # Bell-shaped pinna. Scallops deepen at the broad lower edge with a luminous rim.
    rings=[]; az=np.arange(84)*TAU/84
    for scale,depth in [(.03,.072),(.61,.055),(.93,.019),(1,-.015),(.956,-.031),(.86,-.034),(.62,-.019),(.16,.014)]:
        ring=[]
        for a in az:
            sin=np.sin(a);cos=np.cos(a);lobes=(.011+.013*(-sin))*np.cos(7*a+.45)
            spread=(.151+.038*(-sin))*cos
            y=.603+(.268+lobes)*sin*scale
            x=s*(.285+(.040*(-sin)+spread)*scale)
            z=-.350+depth+.10*spread*scale+.027*np.cos(7*a+.45)*(.3+.7*scale)*max(0,-sin)
            ring.append((x,y,z))
        rings.append(ring[::-1] if s==1 else ring)
    m.loft(rings,"e9c393",bands=[ivory,ivory,"cf9d69","ffdc76","fae4ad","efca99","e5b788"])
    for j in range(4):
        a=(-.92+j*.55)
        m.stroke([(s*(.270+.042*np.sin(a)),.696,-.346,.004,.004),
                  (s*(.29+.069*np.sin(a)),.598,-.37,.005,.004),
                  (s*(.311+.104*np.sin(a)),.477,-.379,.003,.003),
                  (s*(.331+.12*np.sin(a)),.411+.035*abs(a),-.381,.001,.001)],"f2d5a1",sides=8)
m.group="Body"
# The small warm metal bell is tucked into the folds of the chest.
m.stroke([(0,.323,-.367,.041,.031),(0,.288,-.378,.055,.036),(0,.256,-.378,.071,.045),
          (0,.243,-.378,.066,.042)],honey,finish="lens",sides=20)
m.oval((0,.237,-.383),(.018,.019,.017),"ffc965","signal",detail=14)
m.write("bellroot")
