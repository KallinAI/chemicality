"""Tracewing's raised raven wings, forked acid-yellow remiges and trailing pennants."""
import math
import numpy as np
from faceted_scutes import PlateStudio
from sculpt import rgb, unit

m=PlateStudio()
umber=("272332","514457","978194","625166")
silver=("493b48","91747e","f0d7bd","baa39a")


def quill(start, end, span, normal, flash, twist=0):
    """An asymmetric feather with a cambered shaft and a jagged signal flash."""
    start,end=np.array(start),np.array(end)
    axis=unit(end-start)
    side=unit(np.cross(normal,axis))
    up=unit(np.cross(axis,side))
    rings=[]
    for t in np.linspace(.004,.999,24):
        swell=math.sin(math.pi*t)**.82
        root=start+(end-start)*t+up*span*.36*swell+side*twist*swell
        coords=[]
        for a in np.arange(18)*math.tau/18:
            v=math.cos(a)
            w=span*(1.15-.32*t)*swell
            edge=(1-.14*max(0,t-.38)*(.5+.5*math.cos(t*62+3*np.sign(v))))
            coords.append(root+side*v*w*edge*(1+.16*v)+up*math.sin(a)*w*.24)
        rings.append(coords)
    first=len(m.parts[m.group]["matte"])
    m.loft(rings,"5b4664")
    for p,_,color,_,_ in m.parts[m.group]["matte"][first:]:
        q=p+m.joints[m.group]-start
        t=np.clip(q@axis/np.linalg.norm(end-start),0,1)
        v=(q@side-twist*np.sin(np.pi*t))/span
        barb=(.5+.5*np.cos(t*80-abs(v)*9))
        above=np.clip(.36+.22*v+.23*barb+.20*(1-t),0,1)
        plum=rgb("32293c")+(rgb("8e788e")-rgb("32293c"))*above[:,None]
        # A fork runs diagonally across the vane instead of a flat yellow tip.
        tr=.70-.28*v-.11*np.cos(t*16)
        patch=np.clip((t-tr)*10,0,1)*flash
        streak=np.clip(1-abs(v-(.66-.59*t))*4.3,0,1)*np.clip((t-.12)*4,0,1)*flash
        glow=np.maximum(patch,streak)
        color[:,:3]=plum+(rgb("e4ed36")-plum)*glow[:,None]*(.8+.20*barb[:,None])
    path=[]
    for t in [.05,.24,.46,.66,.85,.96]:
        swell=math.sin(math.pi*t)
        root=start+(end-start)*t+up*span*.59*swell+side*twist*swell
        r=.004*(1-t)+.0006
        path.append((*root,r,r))
    m.stroke(path,"c4af93" if flash<.5 else "c4cb4e",sides=7)


m.form([(-.175,.526,.044,.079),(-.116,.510,.130,.167),(.013,.477,.152,.191),
        (.149,.432,.136,.154),(.245,.389,.086,.098),(.303,.372,.033,.034)],"58495a")
for q in range(12):
    a=q*math.tau/12
    n=(math.sin(a),.12,math.cos(a))
    for j in range(2):
        y=.559-.082*j
        root=(n[0]*.123,y,.025+n[2]*.12+j*.034)
        tip=(n[0]*.167,y-.175,.076+n[2]*.16+j*.025)
        m.scute(root,tip,.046,.026,n,silver if n[2]<-.4 else umber,finish="matte")
# A pale, pointed throat ruff begins under the jaw and fans over the upper chest.
for row in range(3):
    for k in range(-3,4):
        a=k*.30 + .12*(row%2)
        n=(math.sin(a),.13,-math.cos(a))
        base=np.array([.107*n[0],.647-.061*row,-.087-.068*math.cos(a)+.008*row])
        tip=base+np.array([.047*n[0],-.115,-.017*math.cos(a)+.013*row])
        m.scute(base,tip,.030,.021,n,silver,finish="matte")
for j in range(8):
    a=(j+.5)*math.pi/8 - math.pi/2
    base=(.13*math.sin(a),.574,.005+.124*math.cos(a))
    m.scute(base,(base[0]*1.18,.421,base[2]+.111),.052,.023,
            (math.sin(a),.49,math.cos(a)),umber,finish="matte")
# Fine long-legged raptor, with black hooked tips on bronze talons.
for s,side in [(-1,"L"),(1,"R")]:
    x=s*.075
    m.joint("Leg"+side+"0",(x,.368,.120))
    m.stroke([(x,.383,.105,.051,.058),(s*.096,.266,.132,.041,.051),
              (s*.096,.207,.151,.022,.025),(s*.108,.082,.106,.015,.017),
              (s*.114,.061,.092,.022,.024)],"795e60",sides=14,
             bands=["4f4052","5b4756","b58b56","8c6746"])
    for k in [-1,0,1,2]:
        dx=.045*k if k!=2 else 0; dz=-.102 if k!=2 else .065
        x=s*.114
        m.stroke([(x,.066,.092,.018,.021),(x+dx*.55,.052,.092+dz*.49,.016,.017),
                  (x+dx,.036,.092+dz*.92,.012,.015),(x+dx*1.1,.024,.092+dz*1.07,.009,.012),
                  (x+dx*1.12,.006,.092+dz*1.09,.002,.002)],"b48a54",bands=["ac8859","c4a36c","795e4a","483d47"])
    m.joint("Wing"+side,(s*.123,.553,.043))
    m.stroke([(s*.086,.524,.028,.080,.096),(s*.204,.567,.024,.089,.089),
              (s*.302,.673,.069,.066,.067),(s*.383,.730,.142,.042,.045)],"514457",sides=18)
    for row,(count,length,w,flash) in enumerate([(7,.48,.056,1.0),(7,.32,.061,.82),(6,.18,.054,.47)]):
        for j in range(count):
            u=j/(count-1)
            root=(s*(.110+.25*u),.532+.178*u+.020*row,.024+.106*u-.010*row)
            tip=(s*(abs(root[0])+length*(.22+.46*u)),root[1]-length*(.51+.37*u),
                 root[2]+length*(.75-.32*u))
            quill(root,tip,w,(s*.65,.28,-.67),flash,twist=s*.023)
    # Cover the shoulder spar with short, graduated scapulars.
    for j in range(8):
        f=j/7
        y=.564+.167*f
        x=s*(.112+.258*f)
        z=.028+.111*f
        m.scute((x,y+.017,z-.034),(x+s*(.081+.012*f),y-.073,z+.092),
                .044,.029,(s*.57,.64,-.42),umber,finish="matte")
m.joint("Tail",(0,.402,.217))
for j in [-2,-1,0,1,2]:
    quill((.024*j,.403,.203),(.068*j,.139+.020*abs(j),.695-.045*abs(j)),.055,(0,.9,.24),.94)
m.joint("Head",(0,.588,-.091))
m.form([(-.304,.677,.022,.027),(-.260,.692,.086,.057),(-.180,.710,.113,.086),
        (-.071,.707,.125,.097),(.035,.686,.089,.075),(.078,.652,.043,.041)],"4c4051")
m.stroke([(0,.680,-.266,.053,.038),(0,.682,-.306,.046,.032),
          (0,.664,-.344,.027,.027),(0,.641,-.359,.004,.005)],"443541",sides=18)
for s in [-1,1]:
    m.eye((s*.085,.715,-.212),(s*.63,.10,-.77),.038,.029,"d4e22f","98854f")
    for j in range(4):
        m.scute((s*.060,.731-.019*j,-.170),(s*(.132-.006*j),.750-.043*j,.087+.016*j),
                .032,.014,(s,.3,-.32),umber if j<2 else silver,finish="matte")
    quill((s*.070,.769,-.125),(s*.227,.786,.296),.029,(s*.38,.87,-.24),.9,s*.032)
    quill((s*.047,.771,-.124),(s*.127,.836,.278),.021,(s*.28,.96,-.23),1.0,s*.025)
    for j in range(3):
        m.scute((s*(.018+.026*j),.778-.015*j,-.201+.016*j),
                (s*(.040+.036*j),.810-.012*j,.110+.036*j),.028,.018,
                (s*.45,.84,-.31),umber)
    m.ink([(s*.040,.739,-.246,.002),(s*.069,.754,-.219,.009),(s*.095,.757,-.182,.007),
           (s*.111,.751,-.148,.002)],(s*.48,.58,-.64),"958678")
for j in range(-2,3):
    m.scute((j*.035,.769-.007*abs(j),-.005),(j*.043,.646-.015*abs(j),.083),
            .034,.020,(j*.27,.36,1),umber,finish="matte")
m.write("tracewing-tc")
