"""A six-legged indigo reef beast carrying a swept rack of faceted ice sails."""
import math
import numpy as np
from sculpt import rgb,unit
from faceted_scutes import PlateStudio
m=PlateStudio()
amethyst=("343752","595d8f","a2aacb","9ba7cb")
def crystal(start,tip,w,d,seed):
    p,q=np.array(start),np.array(tip);axis=unit(q-p);across=unit(np.cross((0,1,0),axis))
    forward=np.cross(axis,across); rings=[]
    # An off-center wedge catches light from multiple directions. Cyan fractures
    # cut across the longest purple facets, including those facing backwards.
    for t,swell in [(0,.49),(.18,.98),(.43,1),(.68,.72),(.87,.39),(1,.014)]:
        c=p+t*(q-p); rings.append([c+across*w*swell*x+forward*d*swell*y for x,y in
                                   [(1,0),(.43,.89),(-.22,1),(-1,.15),(-.65,-.85),(.21,-1)]])
    first=len(m.parts[m.group]["lens"])
    m.loft(rings,"9daadd",flat=True,finish="lens")
    for pts,n,c,_,_ in m.parts[m.group]["lens"][first:]:
        r=pts+m.joints[m.group]-p;t=r@axis/np.linalg.norm(q-p);x=(r@across)/w
        tone=np.clip(.49+.20*n[:,1]+.16*np.sin(x*4+t*15+seed)+.12*np.cos(14*x+4*t),0,1)
        col=rgb("706caa")+(rgb("bed5ee")-rgb("706caa"))*tone[:,None]
        fracture=np.clip(1-abs(x+.49-t*1.72)*4,0,1)
        c[:,:3]=col+(rgb("a4ecf3")-col)*fracture[:,None]
m.form([(-.256,.256,.051,.059),(-.172,.295,.149,.124),(.005,.302,.185,.144),
        (.163,.282,.174,.117),(.289,.243,.100,.079),(.353,.235,.025,.031)],"535479")
for s,side in [(-1,"L"),(1,"R")]:
    for k,z in enumerate([-.140,.020,.176]):
        x=s*.122
        m.joint("Leg"+side+str(k),(x,.244,z))
        m.stroke([(x,.259,z,.061,.063),(s*.193,.189,z+.020,.062,.054),
                  (s*.207,.108,z-.017,.035,.038),(s*.234,.038,z-.050,.027,.034)],
                 "69668d",sides=8,flat=True)
        crystal((s*.155,.235,z+.026),(s*.223,.131,z-.013),.049,.035,k)
        for j in [-1,1]:
            m.stroke([(s*.225+j*.015,.062,z-.039,.022,.028),(s*.242+j*.020,.025,z-.075,.023,.033),
                      (s*.247+j*.020,.019,z-.108,.003,.004)],"999abd",sides=7)
    m.group="Body"
    for k,z in enumerate([-.178,-.065,.050,.161,.260]):
        m.scute((s*.097,.338,z),(s*.208,.284,z+.104),.059,.027,(s,.31,.03),amethyst)
        crystal((s*.124,.323,z),(s*(.224+.025*k),.487+.033*math.sin(k),z+.162),.061,.067,k)
for k,(z,h) in enumerate([(-.136,.48),(-.068,.64),(.010,.87),(.101,.69),(.197,.50)]):
    crystal((0,.362,z),(.025*math.sin(k),h,z+.169),.071,.081,k+4)
m.joint("Head",(0,.289,-.145))
m.form([(-.395,.294,.019,.022),(-.353,.303,.071,.041),(-.280,.319,.120,.075),
        (-.190,.326,.144,.093),(-.115,.307,.106,.071)],"686a99")
for s in [-1,1]:
    m.eye((s*.088,.329,-.286),(s*.72,.12,-.69),.036,.021,"78daeb","595276")
    m.scute((s*.022,.348,-.336),(s*.137,.417,-.122),.057,.031,(s*.46,.85,-.20),amethyst)
    crystal((s*.077,.334,-.244),(s*.206,.406,-.078),.036,.036,2)
m.stroke([(0,.306,-.318,.041,.039),(0,.315,-.374,.033,.022),
          (0,.322,-.488,.018,.014),(0,.326,-.642,.001,.002)],"a8dfee",finish="signal",sides=6,flat=True)
m.write("keelspire")
