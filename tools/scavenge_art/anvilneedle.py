"""Anvilneedle, a dart-shaped tungsten swimmer with four swept blades and an ion tail."""
import numpy as np
from faceted_scutes import PlateStudio
from opal import mask_plate
from porcelain import MaskSurface
from sculpt import rgb, unit

m=PlateStudio()
steel=("353748","656477","9b98a3","c99752")
head=[(-.438,.382,.008,.009),(-.397,.382,.062,.040),(-.324,.383,.131,.076),
      (-.217,.376,.186,.113),(-.084,.372,.205,.126),(.065,.375,.161,.105),
      (.175,.376,.112,.067),(.278,.374,.069,.044)]
m.form(head,"494b59",paint=lambda p,n: rgb("363642")+(rgb("777689")-rgb("363642"))*(.45+.19*n[:,1]+.18*np.cos(33*p[:,2]))[:,None])
mask=MaskSurface(head)
for s in [-1,1]:
    mask_plate(m,mask,s,(-.424,-.048),(.19,.58),.34,.033,("5a596d","9393a0","d9a45e"))
    mask_plate(m,mask,s,(-.396,.039),(.68,1.09),.24,.025,("535362","7e7d8e","bc884d"))
    mask_plate(m,mask,s,(-.390,.073),(1.94,2.07),.31,.024,("434457","676579","ba8c5e"))
    mask_plate(m,mask,s,(-.295,.173),(2.67,2.64),.28,.023,steel[:3])
    m.iris((s*.114,.378,-.343),(s*.78,.02,-.61),.047,.032)
    m.scute((s*.136,.412,-.327),(s*.173,.443,-.118),.047,.023,(s*.8,.49,-.22),steel)
    for j in range(3):
        z0=.052+.053*j
        mask.ridge(m,s,[(z0,1.68,.009,.002),(z0+.013,1.58,.012,.009),
                        (z0+.036,1.48,.011,.009),(z0+.049,1.44,.007,.002)],"427dae")
    for j in range(3):
        z=-.038+j*.075
        m.scute((s*.136,.426,z),(s*(.154-.027*j),.412,z+.133),.051,.027,(s*.8,.37,0),steel)

    m.joint("Flipper"+("L" if s<0 else "R"),(s*.118,.373,.057))
    for k,up in enumerate([1,-1]):
        start=(s*.107,.375+up*.052,-.045+k*.043)
        end=(s*(.295+.016*k),.375+up*(.216-.022*k),.402-.018*k)
        n=(s*.59,.79*up,-.20)
        m.scute(start,end,.103,.046,n,steel,sweep=s*.008)
        # The forward lip is a distinct chamfer, with amber inlay breaking across it.
        base,tip=np.asarray(start),np.asarray(end)
        direction=unit(tip-base)
        above=unit(n-direction*np.dot(n,direction))
        across=unit(np.cross(above,direction))
        points=[]
        for t,f in [(.09,-.13),(.26,.18),(.42,.35),(.52,-.20),(.67,-.36),(.80,-.10),(.91,.07)]:
            swell=np.sin(t*np.pi)
            w=np.interp(t,[0,.16,.36,.60,.80,.94,1],[.3,.78,1,.83,.53,.19,.012])
            h=np.interp(t,[0,.16,.36,.60,.80,.94,1],[.2,.73,1,.86,.59,.25,.035])
            pos=base+(tip-base)*t+across*(.008*s*swell+f*.103*w)+above*.046*(.4*swell+h*(1-.4*abs(f))+.06)
            r=.002+.0038*swell
            points.append((*pos,r,r*.68))
        m.stroke(points,"eab66b",finish="alloy",sides=7)
    m.group="Body"
# A recessed thruster under the tail armor emits an icy lance.
m.joint("Tail",(0,.374,.152))
m.sweep([(0,.375,.157,.110,.071),(0,.375,.196,.118,.078),(0,.375,.233,.111,.069),
         (0,.375,.265,.091,.056)],"716b78",sides=12,finish="alloy",bands=["454552","ac8553","525263"])
m.sweep([(0,.375,.256,.083,.044),(0,.375,.321,.071,.034),(0,.375,.391,.042,.018),
         (0,.375,.474,.002,.002)],"357df1",sides=10,finish="signal",bands=["9cdfff","518bf0","363ba9"])
m.write("anvilneedle")
