"""Forkcrest, a lean young raptor with a hooked gold bill and swept knife-feather crown."""
import numpy as np
from faceted_scutes import PlateStudio
from sculpt import rgb

m=PlateStudio()
silver=("414052","768198","c0c9d5","cf9b62")
flight=("202d47","3e597d","639ccd","8c816c")
teal=("33465e","5083a0","7db8dc","92aec1")
cream=("77665e","bca78e","f0d6b2","c3a281")
def down(p,n):
    chest = np.clip(-n[:,2]*.89+.20,0,1)
    barbs = .8+.2*np.cos(56*p[:,1]+21*abs(p[:,0]))
    return rgb("57556a")+(rgb("c7b298")-rgb("57556a"))*(chest*barbs)[:,None]


m.form([(-.181,.371,.044,.102),(-.114,.352,.144,.201),(.035,.347,.186,.223),
        (.169,.339,.152,.18),(.25,.32,.077,.092)],"726560",paint=down)
# Staggered throat hackles wrap the keel and continue under both folded wings.
for level in range(4):
    for j in range(-3,4):
        a=j*.38+(.09 if level%2 else 0)
        n=np.array([np.sin(a),.0,-np.cos(a)])
        root=np.array([.161*np.sin(a),.514-level*.064,-.143*np.cos(a)])
        m.scute(root,root+[.035*np.sin(a),-.12,.035*level-.026*np.cos(a)],.042,.024,n,cream,finish="matte")
for row in range(3):
    for k in range(-2,3):
        x=k*.043
        m.scute((x,.480-.069*row,.148+.019*row),(x*1.25,.363-.062*row,.222+.008*row),
                .040,.021,(k*.22,.21,1),silver if row==0 else flight,finish="matte")
m.joint("Tail",(0,.317,.161))
for j in range(-2,3):
    m.scute((j*.031,.327,.143),(j*.049,.179+.014*abs(j),.459-.038*abs(j)),.043,.023,(0,1,.10),flight)
for s,side in [(-1,"L"),(1,"R")]:
    m.joint("Wing"+side,(s*.129,.46,.032))
    m.oval((s*.144,.366,.108),(.067,.125,.166),"424758",detail=24)
    for j in range(5):
        root=(s*(.157+.013*j),.388+.022*j,.005+.029*j)
        tip=(s*(.208+.015*j),.183+.012*j,.227+.047*j)
        m.scute(root,tip,.043,.022,(s,.20,.05),flight)
    for layer in range(2):
        for j in range(4):
            root=(s*(.152+.012*j),.47-.047*layer-.017*j,-.030+.047*j)
            tip=(s*(.232+.006*j),.380-.078*layer-.022*j,.075+.056*j)
            m.scute(root,tip,.044,.024,(s,.45,0),teal if layer==0 else flight)
    m.joint("Leg"+side+"0",(s*.075,.212,.022))
    m.stroke([(s*.074,.214,.029,.037,.036),(s*.086,.135,.027,.028,.027),
              (s*.089,.074,-.011,.021,.022)],"bc853e",sides=16)
    for j in [-1,0,1,2]:
        x=s*(.090+(.045*j if j!=2 else 0))
        dz=-.111+.020*abs(j) if j!=2 else .068
        m.stroke([(s*.089,.067,-.014,.021,.022),(x,.053,dz*.63,.019,.020),
                  (x+s*.008,.042,dz,.016,.016)],"c9934a")
        m.stroke([(x+s*.008,.045,dz,.017,.016),(x+s*.011,.035,dz*1.17,.013,.013),
                  (x+s*.012,.015,dz*1.27,.002,.002)],"544238",finish="lens")
m.joint("Head",(0,.481,-.055))
m.form([(-.275,.551,.059,.061),(-.217,.588,.143,.125),(-.104,.603,.176,.157),
        (.005,.591,.150,.133),(.082,.575,.067,.073)],"686373")
m.stroke([(0,.563,-.196,.065,.044),(0,.565,-.255,.074,.042),(0,.549,-.315,.047,.027),
          (0,.524,-.340,.012,.008)],"80633b",finish="alloy",sides=20)
m.stroke([(0,.582,-.184,.072,.050),(0,.585,-.258,.078,.045),(0,.573,-.31,.052,.031),
          (0,.545,-.348,.023,.022),(0,.513,-.349,.005,.005)],"d9a44c",finish="alloy",sides=20)
for s in [-1,1]:
    m.oval((s*.046,.610,-.271),(.008,.006,.008),"55422d")
    m.iris((s*.113,.604,-.229),(s*.62,.03,-.79),.061,.052,pupil=False)
    for j in range(3):
        m.scute((s*.107,.579-j*.022,-.224+j*.026),(s*(.188-.007*j),.586-j*.039,-.075+j*.032),
                .036,.022,(s,.20,-.46),silver,finish="matte")
    for j in range(3):
        m.scute((s*(.044+.038*j),.670-.020*j,-.202+.012*j),
                (s*(.105+.036*j),.785-.037*j,.093+.028*j),.041,.027,(s*.43,.76,-.44),silver)
    m.scute((s*.048,.631,-.249),(s*.151,.681,-.177),.023,.012,(s*.4,.6,-.7),silver)
m.scute((0,.669,-.218),(0,.81,.068),.047,.027,(0,.87,-.49),silver)
for k in range(-2,3):
    m.scute((k*.044,.682-.008*abs(k),.019),(k*.052,.563-.017*abs(k),.086),
            .041,.023,(k*.24,.38,1),silver,finish="matte")
for s in [-1,1]:
    m.ink([(s*.042,.649,-.240,.004),(s*.079,.658,-.231,.013),
           (s*.119,.667,-.221,.016),(s*.156,.664,-.177,.003)],
          (s*.43,.55,-.74),"ae927b","matte")
m.write("forkcrest")
