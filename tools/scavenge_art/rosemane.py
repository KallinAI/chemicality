"""Rosemane's first form: a cream-bellied, dappled rose fawn with pricked ears."""
import numpy as np
from sculpt import rgb
from terrestrial_studio import Studio, blend

m=Studio(); coat="dfa06c"; cream="fae4c3"
def dapple(p,n):
    x,y,z=p.T
    c=blend(rgb("e5a170"),rgb("ffdbad"),np.clip(-n[:,1],0,1)+.25)
    for row in range(3):
        for j in range(5):
            spot=np.exp(-((z-(-.12+j*.073+row*.011))/.027)**2-((y-(.529+row*.036+.035*np.cos(z*7)))/.020)**2)
            c=blend(c,rgb("fff0cc"),.93*spot*np.clip((abs(x)-.07)*15,0,1))
    return c
m.form([(-.30,.553,.072,.093),(-.23,.544,.147,.181),(-.12,.533,.160,.185),
        (.05,.538,.140,.141),(.20,.545,.166,.166),(.31,.539,.146,.138),(.375,.539,.034,.049)],coat,paint=dapple)
m.stroke([(0,.543,-.216,.15,.143),(0,.665,-.235,.124,.113),(0,.755,-.259,.095,.09),
          (0,.832,-.294,.104,.094)],"edbe8f",sides=28)
for i in range(5):
    x=(i-2)*.033
    m.stroke([(x,.681,-.320,.041,.038),(x*1.13,.601,-.339,.051,.036),
              (x*1.34,.535,-.335,.034,.024),(x*1.39,.495+abs(x)*.6,-.327,.004,.005)],cream)
for s in [-1,1]:
    for rear in [0,1]:
        x=s*(.105+.016*rear);z=.21 if rear else -.18
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.456,z))
        m.stroke([(x,.51,z,.072,.093),(x,.405,z-.017,.064,.065),(x,.309,z-.052*rear,.045,.047),
                  (x,.222,z+.059*rear,.031,.035),(x,.119,z+.036*rear,.023,.027),
                  (x,.058,z+.016*rear,.025,.029)],coat,bands=[coat,"e4b78b","e9c9a4","edcfae","b39371"])
        for toe in [-1,1]:
            m.stroke([(x+toe*.013,.008,z-.016,.016,.032),(x+toe*.015,.027,z-.013,.019,.033),
                      (x+toe*.012,.057,z+.006,.014,.022)],"80583f",sides=12)
m.joint("Tail",(0,.592,.295))
m.stroke([(0,.588,.269,.061,.049),(0,.626,.354,.082,.079),(.018,.683,.406,.075,.080),
          (.028,.717,.422,.046,.058),(.031,.750,.437,.005,.006)],cream,bands=[coat,coat,"edc39c",cream])
m.joint("Head",(0,.762,-.262))
m.form([(-.551,.790,.022,.021),(-.533,.793,.059,.045),(-.480,.807,.093,.061),(-.415,.855,.134,.109),
        (-.333,.863,.156,.139),(-.250,.867,.137,.12),(-.194,.861,.042,.047)],"edbf91")
m.oval((0,.806,-.542),(.040,.027,.021),"774f45","lens")
for s in [-1,1]:
    m.eye((s*.116,.867,-.436),(s*.82,.12,-.55),.055,.046,"9b5b33","865f4a")
    m.ear((s*.093,.916,-.277),(s*.286,1.127,-.249),.084,coat,"e9a6a5",outward=(s*.20,.18,-1))
    # First-form rose quartz buds have three visible triangular facets.
    m.stroke([(s*.063,.968,-.252,.026,.026),(s*.065,1.015,-.247,.027,.024),
              (s*.077,1.066,-.234,.004,.004)],"e6adc1",finish="lens",flat=True,sides=6)
    for k in range(2):
        m.stroke([(s*(.023+k*.025),.952,-.327,.034,.027),(s*(.034+k*.034),.977,-.304,.037,.031),
                  (s*(.060+k*.038),1.001-k*.007,-.27,.003,.004)],"f5d2ae")
m.write("rosemane")
