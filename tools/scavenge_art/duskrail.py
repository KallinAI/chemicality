"""A hunched cadmium pangolin with overlapping gilded arrowhead scales and spade claws."""
import math
import numpy as np
from faceted_scutes import PlateStudio, muzzle_paint

class Duskrail(PlateStudio):
    def scute(self, root, tip, width, rise, outward, colors, **kwargs):
        pieces=self.parts[self.group]["alloy"]
        start=len(pieces)
        super().scute(root,tip,width,rise,outward,colors,**kwargs)
        # A fine rolled brass edge sweeps across one flank of each keeled scale.
        rings=pieces[start][0].reshape(-1,10,3)+self.joints[self.group]
        path=[]
        for i,ring in enumerate(rings):
            tooth=ring[1 if i<4 else 2]
            r=.0015+width*.038*np.sin(i*np.pi/(len(rings)-1))**.5
            path.append((*tooth,r,r))
        self.stroke(path,"ddb079",finish="alloy",sides=6)

m = Duskrail()
iron = ("343244","626079","ccc0c3","e3ac5e")
silver = ("534956","918793","c4bbc2","eab56b")
brass = ("704f3c","ae7645","deb882","ecc180")
m.oval((0,.330,.083),(.246,.245,.311),"57474d")
# Shingles follow the dome in latitudinal courses, with taller overlapping
# spines on the crown, and a recurved skirt that conceals the rear feet.
def shell(t,a):
    return np.array([.251*np.cos(t)*np.sin(a),.346+.247*np.cos(t)*np.cos(a),.060+.324*np.sin(t)])

for row,t in enumerate([1.16,.79,.39,-.01,-.40,-.80]):
    for j in range(-3,4):
        a=j*.52+(.075 if row%2 else -.075)
        n=np.array([np.sin(a)*np.cos(t),np.cos(a)*np.cos(t),np.sin(t)])
        root=shell(t,a)
        tip=shell(min(1.52,t+.59),a+.025*j)+n*(.064-.005*abs(j))
        m.scute(root,tip,.099-.006*abs(j),.045,n,iron if (j+row)%3 else silver,sweep=.01*np.sin(j))
m.joint("Tail",(0,.290,.285))
m.stroke([(0,.296,.256,.128,.092),(.024,.259,.336,.117,.092),
          (.088,.202,.392,.089,.064),(.143,.174,.391,.065,.038),
          (.177,.171,.353,.005,.005)],"6b5762")
for k in range(4):
    x=.031*k
    m.scute((x,.331-.031*k,.302+.018*k),(x+.052,.246-.022*k,.411-.005*k),
            .051,.026,(.27,.65,.69),iron)
for s,side in [(-1,"L"),(1,"R")]:
    for j,z in enumerate([-.156,.192]):
        x=.151 if j==0 else .167
        m.joint("Leg"+side+str(j),(s*x,.260,z))
        m.stroke([(s*x,.281,z,.080,.086),(s*(x+.048),.212,z+.016,.079,.094),
                  (s*(x+.057),.142,z-.015,.067,.063),(s*(x+.047),.084,z-.066,.066,.069)],
                 "5f5057",sides=18)
        m.scute((s*(x+.035),.241,z+.016),(s*(x+.068),.116,z-.011),.056,.024,(s,.47,-.33),iron)
        for toe in [-1,0,1]:
            xx=s*(x+.045+toe*.042); zz=z-.085+.014*abs(toe)
            m.oval((xx,.076,zz),(.034,.043,.055),"9a826d")
            m.stroke([(xx,.082,zz-.010,.032,.031),(xx,.076,zz-.051,.029,.035),
                      (xx,.056,zz-.083,.018,.022),(xx,.028,zz-.095,.004,.005)],
                     "dfb887",finish="alloy",sides=12)
m.joint("Head",(0,.340,-.149))
m.form([(-.439,.248,.021,.026),(-.404,.270,.089,.055),(-.347,.310,.141,.099),
        (-.260,.354,.181,.154),(-.174,.373,.166,.159),(-.099,.353,.076,.092)],
       "827080",paint=muzzle_paint("504454","a19096","d0ad80",-.34,.25))
# Broad leaf-shaped forehead blades radiate from the point of the snout.
for s in [-1,1]:
    for j in range(3):
        m.scute((s*(.014+.042*j),.317+.018*j,-.385+.022*j),
                (s*(.050+.054*j),.537-.034*j,-.179+.017*j),
                .052,.032,(s*(.21+.23*j),.69,-.61),silver if j<2 else iron)
    m.iris((s*.118,.320,-.352),(s*.67,.17,-.73),.058,.061)
    m.ink([(s*.061,.333,-.397,.005),(s*.097,.365,-.365,.011),
           (s*.153,.374,-.311,.012),(s*.175,.353,-.277,.004)],(s*.61,.40,-.65),"be9256","alloy")
    m.scute((s*.098,.273,-.357),(s*.189,.342,-.218),.038,.016,(s*.79,-.07,-.6),brass)
    m.ink([(s*.027,.274,-.427,.003),(s*.042,.277,-.420,.007),(s*.053,.279,-.412,.003)],
          (s*.28,.41,-.85),"382c35")
    m.ink([(0,.231,-.426,.002),(s*.049,.236,-.410,.004),(s*.100,.245,-.369,.002)],
          (s*.41,-.15,-.89),"4b343d")
m.write("duskrail")
