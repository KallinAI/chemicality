"""Stepglass is a seated bismuth fox with prismatic ears and a curled, mineral tail."""
import math
import numpy as np
from terrestrial_studio import Studio,blend
from sculpt import rgb,unit
from porcelain import MaskSurface
from opal import mask_plate
from woodland_shapes import finish,paw

m=Studio()
def fur(p,n):
    x,y,z=p.T
    value=np.clip(.48+.20*np.cos(y*43+abs(x)*18)+.15*n[:,1],0,1)
    return blend(rgb("ae8a83"),rgb("fce2b7"),value)

def jewel(base,tip,w,d,n,seed):
    p,q=np.array(base),np.array(tip); long=unit(q-p); u=unit(np.cross(n,long)); v=np.cross(long,u)
    sections=[(.002,.10,.11),(.19,.77,.76),(.46,1,1),(.72,.72,.78),(.995,.025,.030)]
    rings=[]
    for j,(t,r,h) in enumerate(sections):
        a=np.arange(6)*math.tau/6+.15*math.sin(j+seed)
        ring=[p+(q-p)*t+u*(w*r*math.cos(b))+v*(d*h*math.sin(b)) for b in a]
        rings.append(ring)
    palette=["7063a1","b675b9","64afc5","938bc2","d996c0","b5c3de","8265ab"]
    # Separate warm bevels on the long facet edges; each broad facet has its own mineral inclusion.
    for j in range(4):
        for k in range(6):
            a,b,c,e=rings[j][k],rings[j][(k+1)%6],rings[j+1][(k+1)%6],rings[j+1][k]
            pts=[a,b,c,e]; center=np.mean(pts,axis=0)
            facet=[center+(pnt-center)*.88 for pnt in pts]
            m.surface(pts+facet,[(0,1,5),(0,5,4),(1,2,6),(1,6,5),(2,3,7),(2,7,6),
                                 (3,0,4),(3,4,7)],"dfb67f",finish="alloy")
            m.surface(facet,[(0,1,2)],palette[(j*3+k+seed)%7],finish="lens")
            m.surface(facet,[(0,2,3)],palette[(j*2+k+seed+1)%7],finish="lens")
m.form([(-.160,.321,.093,.116),(-.082,.301,.154,.187),(.067,.269,.165,.201),
        (.197,.217,.167,.167),(.289,.184,.122,.114),(.330,.174,.047,.055)],"ba9d92",paint=fur)
# A pale bib cascades over the sitting chest.
for s in [-1,1]:
    for k in range(4):
        x=s*(.022+k*.039); z=-.131+.022*k
        m.stroke([(x,.393,z,.038,.033),(x+s*.011,.333,z-.026,.041,.037),
                  (x+s*.012,.251+.018*k,z-.040,.027,.021),(x,.212+.025*k,z-.027,.003,.004)],
                 ["f0d5b1","e1bf9e","f5dfbd","cfae95"][k],sides=13)
    for k in range(3):
        jewel((s*.096,.368-.025*k,-.038+.068*k),(s*.173,.332-.021*k,.101+.061*k),
              .056,.029,(s,.55,.1),k+1)
# A saddle of bismuth rhombs extends from the shoulder blades to the outside of the haunch.
for s in [-1,1]:
    for row in range(2):
        for j in range(4):
            z=-.035+.068*j
            x=s*(.077+.063*row)
            y=.447-.077*row-.063*j/3
            jewel((x,y,z),(x+s*.058,y-.046,z+.109),.050,.032,(s*.72,.69,.1),j+row)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.092,.177]):
        x=s*(.111+.037*j)
        m.joint("Leg"+side+str(j),(x,.254,z))
        m.stroke([(x,.272,z,.062+.03*j,.066+.03*j),(x+s*.017,.173,z+.016*j,.055+.026*j,.057+.03*j),
                  (x+s*.016,.079,z-.036,.037,.039)],"a9848f",sides=18)
        jewel((x+s*(.053+.017*j),.226,z+.006),(x+s*(.071+.014*j),.141,z-.017),
              .030,.019,(s,.25,-.24),j+2)
        paw(m,x+s*.017,.039,z-.056,.043+.012*j,.052,"a48a89","e5c6a0")
m.joint("Tail",(0,.173,.244))
path=np.array([[0,.176,.240],[.105,.159,.299],[.205,.145,.260],[.263,.134,.157],
               [.265,.125,.023],[.226,.118,-.091],[.139,.113,-.182]])
m.sweep([(*p,r,r*.84) for p,r in zip(path,[.041,.049,.050,.056,.061,.052,.025])],"8a698f",sides=16)
for j in range(5):
    a=path[j];b=path[j+2]
    jewel(a+[0,.008,0],b+[0,.034,0],.113 if j>1 else .084,.127 if j>1 else .097,(.3,1,0),j)
m.joint("Head",(0,.397,-.088))
sect=[(-.356,.424,.021,.020),(-.325,.431,.069,.038),(-.263,.467,.113,.073),
      (-.179,.497,.160,.117),(-.093,.503,.156,.120),(-.028,.478,.116,.088),(.023,.464,.050,.048)]
m.form(sect,"e1c4a1",paint=fur)
mask=MaskSurface(sect)
for j in range(9):
    a=(j-4)*.29
    n=np.array([math.sin(a),math.cos(a),.24])
    root=np.array([.145*np.sin(a),.495+.125*np.cos(a),-.111])
    jewel(root,root+n*.014+[0,-.018,.126],.037,.025,n,1+j%6)
for s in [-1,1]:
    m.eye((s*.114,.505,-.226),(s*.63,.19,-.76),.057,.050,"23b0df","886379")
    mask_plate(m,mask,s,(-.278,-.082),(.34,.73),.32,.023,("d4b18e","f7e0ae","ac8092"))
    for k in range(3):
        root=mask.point(s,-.193+.031*k,1.38-.29*k,.004)
        jewel(root,root+[s*(.078-.008*k),.026+.023*k,.109],.041,.029,(s,.3,0),k)
    mask.ridge(m,s,[(-.344,1.83,.003,.002),(-.317,1.95,.006,.004),(-.278,1.91,.005,.002)],"876470")
m.oval((0,.437,-.347),(.023,.014,.016),"91565f","lens",16)
parents={}
for s,side in [(-1,"L"),(1,"R")]:
    ear=(s*.091,.553,-.108);m.joint("Ear"+side,ear);parents["Ear"+side]="Head"
    jewel(ear,(s*.206,.812,-.027),.082,.057,(s*.35,.10,-1),2 if s<0 else 4)
    jewel((s*.086,.579,-.141),(s*.190,.777,-.079),.042,.022,(s*.35,.10,-1),3)
finish(m,"stepglass",parents)
