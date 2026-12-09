"""Veilslug: a violet nudibranch with rippling gold hems and fan-shaped rhinophores."""
import math
import numpy as np
from sculpt import TAU, rgb
from faceted_scutes import PlateStudio
from terrestrial_studio import blend
from woodland_shapes import finish

m=PlateStudio()

def skin(p,n):
    x,y,z=p.T
    tissue=blend(rgb("592275"),rgb("aa53ca"),.50+.19*np.cos(z*31+x*26)+.13*n[:,1])
    cyan=np.clip((.24-y)*3.7+.28*np.cos(43*z+17*x-y*32),0,.87)
    return blend(tissue,rgb("548ac2"),cyan)

m.form([(-.275,.294,.103,.107),(-.184,.284,.166,.151),(-.044,.226,.196,.173),
        (.103,.180,.198,.134),(.242,.149,.169,.097),(.373,.106,.102,.055),
        (.435,.084,.015,.018)],"862ba6",paint=skin)
# Three gathering seams around the mantle. A two-sided flounce falls over the
# muscular foot, rolling into waves all the way around the tail.
for layer,(cx,cy,cz,rx,rz) in enumerate([(0,.179,.055,.195,.348),(0,.270,.018,.174,.292),(0,.317,.080,.096,.202)]):
    def membrane(u,a):
        swell=.87+.13*math.sin(a)
        wave=math.sin(7*a+layer*.94+u*1.12)
        corr=math.cos(5*a+layer*.6-u*.7)
        x=(rx*(.68+.63*u)+.028*u*wave)*math.cos(a)*swell
        z=cz+rz*(.84+.23*u)*math.sin(a)
        y=cy-.123*math.sin(a)*(.77-.11*layer)+u*(.018+.040*wave+.021*corr)
        if layer==2:
            y+=u*.064
        return (x,y,z)
    surface=[]
    angles=np.arange(84)*TAU/84
    # rings run outwards, then return under the edge.
    for u,h in [(.02,0),(.25,.005),(.52,.009),(.79,.009),(.96,.006),(1,0),(.96,-.006),(.73,-.011),(.38,-.009),(.02,-.006)]:
        surface.append([(x,y+h,z) for x,y,z in (membrane(u,a) for a in angles)])
    first=len(m.parts["Body"]["matte"])
    m.loft(surface,"9e50af")
    for points,n,c,_,_ in m.parts["Body"]["matte"][first:]:
        x,y,z=points.T
        a=np.arctan2((z-cz)/rz,x/rx)
        wash=.49+.24*np.cos(a*25+3*np.sin(a*4))+.17*np.sin(y*40)
        c[:,:3]=blend(rgb("70318a"),rgb("d485bc"),wash)
    rim=[(*membrane(1,a),.0055,.0055) for a in np.linspace(0,TAU,100)]
    m.stroke(rim,"e1ca76",sides=7)
for s in [-1,1]:
    for row in range(2):
        for j in range(8):
            z=-.152+.057*j
            base=np.array([s*(.094+.033*row),.200,z])
            n=np.array([s*.45,.87,.05])
            p=base+n*m.clearance([base],n)[0]
            m.oval(p+n*.006,(.011,.008,.014),"c1a8df","lens",12)
for a in np.arange(31)*TAU/31:
    p=np.array([.149*math.cos(a),.322-.08*math.sin(a),.045+.214*math.sin(a)])
    m.oval(p,(.007,.006,.009),"bfe8df","lens",12)
m.joint("Head",(0,.320,-.195))
m.form([(-.396,.338,.044,.040),(-.367,.348,.096,.063),(-.304,.374,.136,.110),
        (-.233,.363,.138,.121),(-.160,.320,.077,.073)],"a049ac",paint=skin)
parents={}
for s,side in [(-1,"L"),(1,"R")]:
    m.eye((s*.105,.382,-.332),(s*.70,.17,-.69),.030,.026,"cb87df","803c88")
    m.ink([(s*.017,.320,-.380,.002),(s*.077,.318,-.363,.004),(s*.115,.334,-.330,.002)],
          (s*.45,-.10,-.88),"7c427c")
    n=np.array([s*.69,.43,-.58])
    m.ink([(s*.039,.408,-.360,.005),(s*.080,.429,-.338,.009),
           (s*.119,.425,-.302,.009),(s*.132,.408,-.282,.003)],n,"bd76c0")
    for j in range(9):
        base=np.array([s*(.018+.026*(j%4)),.387+.018*(j//4),-.328+.023*(j//4)])
        point=base+n*m.clearance([base],n)[0]
        m.oval(point+n*.004,(.006,.005,.006),"ddb7e4","lens",10)
    m.joint("Ear"+side,(s*.075,.424,-.249))
    parents["Ear"+side]="Head"
    m.stroke([(s*.076,.423,-.255,.020,.019),(s*.091,.505,-.251,.013,.013),
              (s*.106,.595,-.239,.010,.010),(s*.132,.651,-.259,.007,.007),
              (s*.165,.671,-.307,.002,.003)],"9653af",sides=11)
    m.oval((s*.165,.671,-.307),(.012,.009,.012),"eed995","lens",12)
    for k in range(4):
        z=-.226+.023*k; h=.062+.014*k
        path=[(s*.079,.442,z,.019,.010),(s*.107,.462+h*.30,z+.016,.032,.015),
              (s*.131,.472+h*.65,z+.026+.009*k,.033,.014),(s*.154,.472+h,z+.032+.014*k,.006,.006)]
        m.stroke(path,"c77ca8",sides=14,bands=["793c8d","ba76b9","e5ba8c"])
finish(m,"veilslug",parents)
