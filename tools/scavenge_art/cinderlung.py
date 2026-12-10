"""Cinderlung: an armored kiln larva with orange cheek vents and a hollow flue."""
import numpy as np
from sculpt import TAU, rgb, unit
from terrestrial_studio import Studio
from porcelain import MaskSurface, fired_clay

m=Studio()
# Each ivory hoop overlaps the next one, exposing small triangles of soft gray hide.
m.form([(-.360,.220,.166,.125),(-.255,.245,.215,.186),(-.040,.259,.232,.207),
        (.175,.231,.208,.178),(.342,.178,.133,.118),(.437,.136,.035,.044)],"786d69")
for i,(z,w,h,cy) in enumerate([(-.167,.244,.234,.280),(-.034,.241,.229,.282),
                                (.096,.223,.210,.262),(.214,.192,.180,.236),
                                (.314,.150,.145,.200),(.389,.104,.103,.169)]):
    ring=[]
    for t,r in [(-1,.76),(-.86,.94),(-.51,1),(-.05,1.01),(.42,.98),(.80,.91),(1,.72)]:
        row=[]
        for a in np.arange(46)*TAU/46:
            top=np.sin(a); side=np.cos(a)
            point=.022*np.cos(a*4+.24*i)+.021*np.cos(a*3)
            row.append((side*w*r,cy+h*r*top,z+.094*t+point*(.6+.4*t)))
        ring.append(row)
    first=len(m.parts["Body"]["matte"])
    m.loft(ring,"ded4c8")
    for p,n,c,_,_ in m.parts["Body"]["matte"][first:]:
        t=(p[:,2]-z)/.094
        fleck=.53+.15*np.sin(p[:,0]*24+p[:,1]*22+i)+.08*np.sin(61*p[:,0]+26*p[:,2])
        shade=np.clip(fleck+.19*n[:,1]-.23*np.maximum(t,0),0,1)
        c[:,:3]=rgb("a99a91")+(rgb("f0e5d8")-rgb("a99a91"))*shade[:,None]
    for side in [-1,1]:
        # Tiny amber inclusions and two short hairline fractures in each plate.
        p=np.array([side*w*.91,cy+h*.40,z-.013])
        m.oval(p,(.008,.015,.012),"e59d53","alloy",detail=12)
        pts=[]
        for a,dr in [(.67,-.010),(.83,.012),(.92,.001),(1.12,.019)]:
            pts.append((side*w*np.cos(a)*1.005,cy+h*np.sin(a)*1.005,z-.01+dr,.0025,.0024))
        m.stroke(pts,"b9aa9a",sides=6)
# Separate joints give the thick lava-grub feet a small shuffle as it follows.
for side,hand in [(-1,"L"),(1,"R")]:
    for j,(z,reach) in enumerate([(-.27,.171),(-.102,.211),(.075,.207),(.226,.156)]):
        root=(side*reach*.77,.194,z)
        m.joint("Leg%s%d"%(hand,j),root)
        m.stroke([(*root,.058,.063),(side*reach,.134,z-.012,.055,.060),
                  (side*(reach+.017),.074,z-.020,.047,.054),
                  (side*(reach+.028),.038,z-.041,.039,.045)],"675c5b",sides=16)
        m.oval((side*(reach+.024),.042,z-.038),(.047,.039,.059),"8e7e73",detail=18)
        m.oval((side*(reach+.033),.034,z-.070),(.027,.024,.030),"b2a195",detail=14)
m.joint("Head",(0,.260,-.206))
skull=[(-.504,.230,.023,.023),(-.479,.240,.079,.039),(-.449,.251,.112,.061),
       (-.401,.276,.159,.111),(-.334,.294,.203,.151),(-.257,.289,.207,.155),(-.191,.272,.136,.112)]
m.form(skull,"d2beac",paint=fired_clay)
mask=MaskSurface(skull)
# A darker, laid-back mandible under the projecting paired labial pads.
m.oval((0,.202,-.443),(.092,.035,.079),"82716a")
for side in [-1,1]:
    mask.eye(m,side,-.398,1.28,.054,.44)
    mask.ridge(m,side,[(-.481,.17,.008,.005),(-.451,.23,.009,.013),(-.414,.32,.010,.021),
                       (-.372,.29,.017,.029),(-.335,.42,.009,.021),(-.303,.48,.001,.006)],"d4c1ae")
    mask.ridge(m,side,[(-.468,.36,.005,.003),(-.442,.52,.006,.005),(-.405,.55,.005,.005),
                       (-.384,.57,.003,.002)],"9a8173")
    m.oval((side*.035,.230,-.480),(.054,.034,.048),"c3b09c",detail=20)
    m.oval((side*.031,.249,-.518),(.012,.009,.008),"644d48",detail=15)
    m.stroke([(0,.213,-.526,.004,.005),(side*.027,.206,-.518,.005,.004),
              (side*.064,.207,-.502,.004,.004),(side*.081,.214,-.482,.002,.002)],"62514f",sides=10)
    # Incandescent cheek pouch framed by a raised ceramized gill collar.
    p=np.array([side*.185,.263,-.267])
    m.oval(p,(.047,.091,.089),"6d574a",detail=24)
    m.oval(p+[side*.020,.002,0],(.044,.082,.079),"d67838",detail=24)
    m.oval(p+[side*.037,0,-.004],(.033,.065,.061),"fa9c26",detail=24)
    for j in range(5):
        a=j*2.40
        m.oval(p+[side*.067,.039*np.sin(a),.041*np.cos(a)],(.005,.013,.009),"ffdd6a","signal",detail=12)
    m.stroke([(side*.058,.351,-.405,.019,.014),(side*.105,.369,-.384,.025,.020),
              (side*.164,.352,-.351,.024,.018),(side*.184,.334,-.329,.005,.004)],
             "eadfcb",sides=14)
    m.stroke([(side*.073,.402,-.345,.026,.023),(side*.080,.464,-.325,.017,.016),
              (side*.109,.562,-.275,.010,.009),(side*.132,.617,-.230,.001,.001)],
             "855c49",bands=["83654f","a97750","d7a267"],sides=11)
# Recessed dark opening and an inner ember underneath a rolled brass rim.
m.group="Body"
vent=[]
for height,r in [(.474,.056),(.507,.057),(.515,.042),(.547,.036),(.552,.048),(.567,.049),
                 (.572,.044),(.572,.033),(.560,.031),(.540,.027)]:
    vent.append([(r*np.cos(a),height,.006-r*np.sin(a)) for a in np.arange(30)*TAU/30])
m.loft(vent,"80644e",bands=["6c5b4f","c19560","826957","a77d54","a78254","c39a68",
                             "e0ba80","654c43","4d3b34"],finish="alloy")
m.oval((0,.542,.006),(.023,.003,.023),"bc6731","signal",detail=16)
for i in range(3):
    x=(i-1)*.013
    m.bar((x,.545,-.013),(x,.545,.025),.0026,"5a4133",sides=8)
m.write("cinderlung")
