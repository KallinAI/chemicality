"""Witherwing: charcoal hawkmoth with sickle veins, a bone ruff and ragged lower wings."""
import numpy as np
from sculpt import TAU, rgb
from field_forms import FieldSculpt, tint

moth=FieldSculpt()


def membrane(s, fore):
    # Rounded shoulder broadens abruptly into the leading margin. Three notches
    # bite into the trailing edge; the hindwing has a longer down-turned tip.
    rings=[]
    rows=54
    for j in range(rows):
        t=j/(rows-1)
        width=np.interp(t,[0,.13,.35,.55,.77,.90,1],[.010,.068,.146,.173,.137,.080,.004])
        wing=[]
        for a in np.arange(68)*TAU/68:
            v=np.cos(a)
            depth=np.sin(a)
            notch=max(0,-v)**3 * .035 * (.5+.5*np.sin(t*36))**3 * np.sin(np.pi*t)
            if fore:
                x=.067+.551*t; y=.529+.245*t+.047*np.sin(t*np.pi)
                z=-.045+.255*t+.067*np.sin(t*np.pi)
                wing.append((s*x,y+v*width+notch,z+v*.055 + depth*(.012+.024*np.sin(np.pi*t))))
            else:
                x=.060+.361*t; y=.426-.180*t+.028*np.sin(t*np.pi)
                z=.048+.184*t
                wing.append((s*x,y+v*width*.83+notch,z+v*.062+depth*(.012+.022*np.sin(np.pi*t))))
        # Increasing span is +X, so an oval in the YZ plane winds +X.
        rings.append(wing if s>0 else wing[::-1])
    prev=len(moth.parts[moth.group]["matte"])
    moth.loft(rings,"51413d")
    for pts,_,cols,_,_ in moth.parts[moth.group]["matte"][prev:]:
        x,y,z=(pts+moth.joints[moth.group]).T
        t=(abs(x)-(.067 if fore else .060))/(.551 if fore else .361)
        cy=(.529+.245*t+.047*np.sin(t*np.pi)) if fore else (.426-.180*t+.028*np.sin(t*np.pi))
        w=np.interp(t,[0,.13,.35,.55,.77,.90,1],[.010,.068,.146,.173,.137,.080,.004])
        v=(y-cy)/w/(1 if fore else .83)
        margin=np.clip((abs(v)-.68)*3,0,1)
        dust=.35+.21*np.cos(t*37+v*7)+.14*np.sin(t*69-v*15)
        cols[:,:3]=tint("332d32","776248",dust)
        cols[:,:3]+= (rgb("ad8254")-cols[:,:3])*margin[:,None]*.65
        # A forked, jagged yellow venation with a dark teardrop at its root.
        stem=-.25+.29*np.sin(t*7)+.12*np.sin(t*23)
        mask=np.exp(-((v-stem)/(.10+.03*(1-t)))**2)
        for start in [.23,.52,.71]:
            dt=t-start
            branch=-.25+.29*np.sin(start*7)+.12*np.sin(start*23)+dt*3.3
            mask=np.maximum(mask,np.exp(-((v-branch)/.075)**2)*np.clip(dt*35,0,1)*np.clip((.25-dt)*20,0,1))
        mask*=np.clip((1-t)*8,0,1)
        cols[:,:3]+=(rgb("e2c156")-cols[:,:3])*mask[:,None]
        if fore:
            # Smoky ovals below two hallows read as small skulls from across a room.
            halo=np.exp(-(((t-.53)/.116)**4+((v-.33)/.37)**4))
            holes=np.maximum(np.exp(-(((t-.491)/.025)**2+((v-.39)/.105)**2)),
                             np.exp(-(((t-.571)/.025)**2+((v-.39)/.105)**2)))
            cols[:,:3]+=(rgb("c6a65c")-cols[:,:3])*(halo*(1-holes))[:,None]*.82

moth.sweep([(0,.442,-.115,.057,.065),(0,.454,-.036,.125,.124),(0,.432,.088,.122,.118),
            (0,.391,.216,.101,.095),(0,.357,.308,.062,.055),(0,.337,.387,.006,.007)],
           "544037",sides=28,bands=["695644","524238","685440","43363b","795739"])
for i in range(13):
    a=TAU*i/13
    x,z=np.cos(a),np.sin(a)
    moth.sweep([(.058*x,.547,-.105+.058*z,.050,.052),(.105*x,.498,-.089+.095*z,.063,.051),
                (.120*x,.443,-.066+.093*z,.048,.039),(.139*x,.391,-.055+.11*z,.003,.004)],
               "efd8aa" if i%3 else "cfb98c",sides=13)
for s in [-1,1]:
    moth.joint("WingL" if s<0 else "WingR",(s*.08,.492,-.01))
    membrane(s,False);membrane(s,True)
    for j in range(3):
        x=s*.065;z=-.053+j*.059
        moth.joint("Leg%s%d"%("L" if s<0 else "R",j),(x,.424,z))
        moth.filament([(x,.431,z,.019),(s*(.135+j*.012),.354,z+.024,.016),
                       (s*(.145+j*.018),.280,z-.005,.010),(s*.168,.25,z-.023,.004)],"836c4c")
moth.joint("Head",(0,.524,-.128))
moth.oval((0,.546,-.159),(.130,.115,.107),"554434",sides=32)
for s in [-1,1]:
    p=np.array([s*.067,.557,-.228])
    moth.oval(p,(.054,.050,.036),"30262b")
    moth.oval(p+[s*.007,.002,-.020],(.045,.043,.028),"d8ac37","lens")
    moth.oval(p+[s*.009,.004,-.039],(.023,.031,.016),"33272a","lens")
    moth.oval(p+[s*.001,.015,-.051],(.010,.009,.005),"ffe7a7","signal")
    spine=[]
    for j in range(16):
        t=j/15
        x=s*(.050+.171*np.sin(t*2.7));y=.622+.275*t;z=-.154+.100*t*t
        spine.append((x,y,z,.012*(1-t*.91)))
        if 1<=j<=13:
            for d in [-1,1]:
                length=.060*np.sin(np.pi*t)**.63
                moth.filament([(x,y,z,.006),(x+s*d*length*.55,y+.018,z+.004,.005),
                               (x+s*d*length,y+.041,z+.012,.001)],"bc923b",sides=7)
    moth.filament(spine,"ad8434")
coil=[]
for j in range(27):
    t=j/26; a=t*TAU*1.13;r=.037*(1-.76*t)
    coil.append((.007,.485+r*np.cos(a),-.259+r*np.sin(a),.006-.003*t))
moth.filament(coil,"a27a38")
moth.bake("witherwing")
