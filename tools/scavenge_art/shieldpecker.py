"""Shieldpecker, a rust-crested chick with dark swept pinions edged in nickel-gold."""
import numpy as np
from sculpt import unit, TAU
from field_forms import FieldSculpt, tint
from woodland_shapes import eyes, oval

m=FieldSculpt()


def feather(start,end,face,width,depth,colors,gilt=False):
    a,b=np.array(start),np.array(end); along=unit(b-a)
    n=unit(face-np.dot(face,along)*along); across=unit(np.cross(n,along))
    rows=[]
    for t,w in [(0,.03),(.14,.68),(.35,1),(.58,.89),(.79,.58),(.94,.22),(1,.008)]:
        row=[]
        for theta in np.arange(18)*TAU/18:
            v=np.cos(theta)
            row.append(a+(b-a)*t+across*v*width*w*(1+.14*v)
                       +n*depth*w*(.36+np.sin(theta)*(1-.52*abs(v))))
        rows.append(row)
    first=len(m.parts[m.group]["matte"])
    m.loft(rows,colors[0])
    for verts,_,cols,_,_ in m.parts[m.group]["matte"][first:]:
        rel=verts+m.joints[m.group]-a
        t=np.clip(rel@along/np.linalg.norm(b-a),0,1)
        x=rel@across/width
        rib=np.exp(-abs(x)*24)
        glint=.5+.5*np.cos(t*46-abs(x)*9)
        cols[:,:3]=tint(*colors,.22+.36*glint+.25*rib+.16*t)
    if gilt:
        edge=[rows[j][0]+n*.003 for j in range(1,len(rows))]
        m.filament([(*p,r) for p,r in zip(edge,[.004,.008,.008,.006,.004,.001])],"d9ab6c","alloy",8)


def plumage(local, normal):
    x,y,z=local.T
    bib=np.clip((-z+.24*y-.07)*2.2,0,1)
    return tint("78665e","efdbca",bib)

oval(m,(0,.319,.029),(.211,.246,.222),"bcb0a1",detail=32,paint=plumage)
for row in range(3):
    lat=.44-row*.42
    for j in range(16):
        lon=TAU*(j+.5*(row%2))/16
        def tip(t):
            return np.array([.212*np.cos(t)*np.cos(lon),.319+.246*np.sin(t),.029+.222*np.cos(t)*np.sin(lon)])
        p,q=tip(lat),tip(lat-.48)
        n=unit((p-np.array([0,.319,.029]))/[.212**2,.246**2,.222**2])
        shades=("a38b7d","f3e0ce") if p[2]<.025 else ("574e51","978a87")
        feather(p,q+n*.016,n,.042,.014,shades)

m.joint("Tail",(0,.225,.148))
for j in range(-3,4):
    feather((j*.019,.249,.122),(j*.035,.132+.006*abs(j),.508-.039*abs(j)),(0,1,0),
            .043,.017,("504b51","8d8c98"),True)

for s,side in [(-1,"L"),(1,"R")]:
    m.joint("Wing"+side,(s*.152,.415,.016))
    m.oval((s*.175,.348,.091),(.071,.118,.148),"595865")
    for row,n in [(0,5),(1,5),(2,4)]:
        for j in range(n):
            x=s*(.177+.023*row+.004*j)
            y=.328+.049*row+.020*j
            z=-.034+j*.043
            feather((x,y,z),(x+s*.023,y-.092-.020*(2-row),z+.228+.032*(2-row)-j*.011),
                    (s,.25,.05),.044,.017,("474755","93a3bc"),True)
    m.joint("Leg"+side+"0",(s*.092,.139,.027))
    m.filament([(s*.089,.165,.026,.036),(s*.095,.098,.037,.024),(s*.098,.059,-.009,.024)],"98734f")
    foot=np.array([s*.100,.054,-.003])
    for j in [-1,0,1,2]:
        tip=foot+[s*.048*(.23 if j==2 else j),-.028,.072 if j==2 else -.095+.018*abs(j)]
        mid=(tip+foot)*.5+[0,.008,0]
        m.filament([(*foot,.019),(*mid,.018),(*tip,.012)],"d4a35e","alloy")
        m.filament([(*tip,.012),(*(tip+[0,-.006,.015 if j==2 else -.015]),.008),
                    (*(tip+[0,-.015,.019 if j==2 else -.020]),.001)],"45383d")

m.joint("Head",(0,.452,-.067))
oval(m,(0,.528,-.084),(.186,.163,.177),"e3d0bc",detail=32,
     paint=lambda p,n:tint("756b6b","f5e7d1",.82-.68*p[:,1]+.21*(-p[:,2])))
m.sweep([(0,.483,-.194,.081,.020),(0,.483,-.268,.072,.021),(0,.493,-.344,.025,.010),
         (0,.496,-.373,.002,.002)],"574e52",sides=18)
m.sweep([(0,.531,-.207,.078,.039),(0,.528,-.255,.080,.032),(0,.514,-.318,.049,.015),
         (0,.497,-.377,.002,.002)],"7a747d",sides=18)
for s in [-1,1]:
    m.oval((s*.044,.551,-.264),(.008,.004,.007),"383338")
    p=np.array([s*.125,.549,-.207]); n=unit((s*.59,.09,-.80))
    eyes(m,p,n,.069,.063,"35c7e6",sclera="55474d",slit=.84)
    feather((s*.050,.607,-.231),(s*.183,.583,-.130),(s*.5,.3,-.8),.025,.014,("59484a","aba6aa"))
    for j in range(3):
        feather((s*.10,.556-j*.032,-.208),(s*.192,.512-j*.043,-.071+j*.016),
                (s,.02,-.2),.029,.010,("a18c80","efddc8"))

# The orange crest combs towards the tail in an irregular, three-tiered fan.
for layer in range(2):
    for i in range(-3+layer,4-layer):
        x=i*.042; y=.624+.038*layer-.007*abs(i)
        feather((x,y,-.199+.01*abs(i)),(x*1.35,y+.097+.025*layer,.096+.04*layer-.019*abs(i)),
                (0,.85,-.35),.045,.026,("a95036","f6a363") if layer else ("995137","ed965d"),True)
m.bake("shieldpecker")
