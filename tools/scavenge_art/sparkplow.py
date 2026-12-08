"""A low six-footed cerium beetle under a purple, copper-edged divided shell."""
import math
import numpy as np
from sculpt import TAU, rgb
from faceted_scutes import PlateStudio, muzzle_paint
from woodland_shapes import finish

m=PlateStudio()
peel=("46344d","755482","c4a4c6","d39757")
copper=("77493f","c39769","edc187","d6a171")
m.form([(-.270,.255,.099,.099),(-.194,.268,.183,.135),(-.039,.273,.234,.180),
        (.140,.270,.234,.176),(.259,.235,.173,.125),(.345,.231,.046,.050)],"514253")


def shell(t,a,lift):
    swell=.62+.44*math.sin(math.pi*max(.02,min(.98,.092+.84*t)))**.71
    return np.array([(.253*swell+lift)*math.sin(a),
                     .268-.035*t+(.213*swell+lift)*math.cos(a),-.245+.62*t])


# Each band curves over the dorsum to a pointed outer lip. The front of the
# following band is tucked underneath it, leaving a stepped outline in profile.
for s in [-1,1]:
    for j in range(3):
        rings=[]
        for f in np.linspace(0,1,19):
            ring=[]
            for a in np.linspace(.025,1.74,18):
                t=-.025+j*.313+f*(.354+.042*math.sin(a*2.2))-.035*math.cos(a)
                lift=.010+.019*j+.026*f+.015*math.sin(a*2+.2)*math.sin(math.pi*f)
                if j==2:
                    lift-=.082*f**2
                ring.append(shell(t,s*a,lift))
            low=[p-np.array([s*.009,.016,0]) for p in reversed(ring)]
            rings.append((ring+low)[::-1] if s>0 else (ring+low))
        pieces=m.parts["Body"]["alloy"];first=len(pieces)
        m.loft(rings,"8b729d",finish="alloy")
        for p,n,c,_,_ in pieces[first:]:
            x,y,z=p.T
            f=(z+.245)/.62+.025-j*.313
            glitter=.44+.19*np.sin(z*34+5*x)*np.cos(y*24+x*30)+.15*np.sin(31*x+z*17)
            color=rgb("574268")+(rgb("b098ba")-rgb("574268"))*glitter[:,None]
            glaze=np.clip(1-abs(f-.270-.055*np.cos(x*15))*35,0,1)
            fire=np.clip(1-abs(f-.173-.046*np.cos(x*22))*44,0,1)*.60
            color+=(rgb("e4a55c")-color)*(glaze*.85)[:,None]
            c[:,:3]=color+(rgb("69bad2")-color)*fire[:,None]
    # A slightly raised copper rim traces each transverse armor seam.
    for j in range(3):
        rim=[]
        for a in np.linspace(.04,1.70,21):
            f=.94
            t=-.025+j*.313+f*(.354+.042*math.sin(a*2.2))-.035*math.cos(a)
            lift=.010+.019*j+.026*f+.015*math.sin(a*2+.2)*math.sin(math.pi*f)
            if j==2:
                lift-=.082*f**2
            r=.003+.002*math.sin(a*1.7)
            rim.append((*shell(t,s*a,lift+.002),r,r))
        m.stroke(rim,"bb8b70",sides=6,finish="alloy")
    for j,z in enumerate([-.16,.027,.195]):
        m.joint("Leg"+("L" if s<0 else "R")+str(j),(s*.157,.249,z))
        drive=[-.085,-.011,.081][j]
        m.stroke([(s*.153,.264,z,.052,.061),(s*.224,.263,z+drive*.27,.061,.067),
                  (s*.295,.197,z+drive*.63,.069,.065),(s*.300,.138,z+drive,.043,.052)],
                 "705778",bands=["524556","927c9a","69526f"])
        m.scute((s*.221,.259,z+drive*.20),(s*.307,.143,z+drive),.054,.026,
                 (s*.83,.48,-.34),peel)
        m.stroke([(s*.30,.157,z+drive,.045,.047),(s*.319,.102,z+drive-.019,.048,.044),
                  (s*.319,.056,z+drive-.051,.032,.031),(s*.302,.013,z+drive-.072,.004,.005)],
                 "a17257",bands=["825f60","c49468","91684f"])
    m.group="Body"
m.joint("Head",(0,.277,-.19))
head=[(-.433,.239,.032,.033),(-.399,.252,.106,.066),(-.336,.281,.174,.107),
      (-.254,.297,.178,.122),(-.191,.289,.139,.094)]
m.form(head,"6d5470",paint=muzzle_paint("463b54","8c718b","b38c77",-.32,.23))
for s in [-1,1]:
    m.iris((s*.122,.283,-.356),(s*.63,.08,-.77),.052,.042)
    m.scute((s*.025,.335,-.391),(s*.174,.359,-.266),.048,.026,(s*.4,.66,-.62),copper)
    m.scute((s*.037,.374,-.268),(s*.051,.298,-.402),.049,.030,(s*.32,.83,-.45),peel)
    m.scute((s*.042,.334,-.384),(s*.136,.395,-.244),.044,.027,(s*.48,.63,-.55),peel)
    m.ink([(s*.047,.239,-.415,.003),(s*.087,.234,-.391,.005),(s*.146,.247,-.351,.002)],
          (s*.5,-.10,-.86),"43333e")
    m.joint("Mandible"+("L" if s<0 else "R"),(s*.082,.217,-.326))
    m.stroke([(s*.073,.217,-.328,.033,.037),(s*.101,.200,-.373,.042,.045),
              (s*.113,.162,-.405,.036,.039),(s*.099,.125,-.435,.024,.032),
              (s*.077,.104,-.447,.002,.004)],"ab795b",bands=["624d60","ad805d","b9885c","795545"])
    m.group="Head"
finish(m,"sparkplow",{"MandibleL":"Head","MandibleR":"Head"})
