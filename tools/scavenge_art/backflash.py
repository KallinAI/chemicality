"""Nihonium's albino cobra coils a ribbon of garnet scales around its pearl hood."""
import math
import numpy as np
from field_forms import FieldSculpt
from sculpt import TAU,rgb,unit
from woodland_shapes import finish

m=FieldSculpt()
def curve(points, t):
    points=np.asarray(points);i=min(int(t*(len(points)-1)),len(points)-2)
    f=t*(len(points)-1)-i
    a,b,c,d=points[max(0,i-1)],points[i],points[i+1],points[min(i+2,len(points)-1)]
    return .5*((2*b)+(c-a)*f+(2*a-5*b+4*c-d)*f*f+(3*b-a-3*c+d)*f**3)

def coil(t):
    a=-1.9+TAU*1.54*t
    r=.9+.12*math.sin(t*math.pi)-.33*t
    return np.array([.425*r*math.cos(a),.071+.102*t,.294*r*math.sin(a)])

neck_start=coil(1)
neck_path=[neck_start,neck_start+[-.020,.049,-.055],[-.024,.285,-.085],
           [-.055,.416,.013],[-.093,.553,.089],[-.087,.664,.062],[-.056,.717,-.034]]
def neck(t):return curve(neck_path,t)

def scales(spine,t,neck_skin):
    p=spine(t);d=unit(spine(min(1,t+.0001))-spine(max(0,t-.0001)))
    guide=np.array([0,1,0]) if not neck_skin else np.array([0.,.17,1.])
    dorsal=unit(guide-d*np.dot(d,guide));transverse=unit(np.cross(d,dorsal))
    if neck_skin:
        width=np.interp(t,[0,.15,.42,.67,.8,1],[.056,.061,.086,.128,.114,.068])
        depth=np.interp(t,[0,.15,.42,.67,.8,1],[.055,.055,.061,.071,.074,.058])
    else:
        width=.006+.07*(1-math.exp(-t*14))-.013*t
        depth=width*.92
    ring=[];palette=[]
    for j in range(72):
        angle=j*TAU/72;stride=t*(23 if neck_skin else 45)
        # The scale ridges run in offset rows and stop at the broad ventral scutes.
        row=math.floor(stride);scale_phase=angle/TAU*18+.5*(row%2)
        edge=abs((stride%1)-.27*(1+math.cos(TAU*scale_phase)))
        scale=math.exp(-(edge/.20)**2)
        belt=max(0,min(1,(-math.cos(angle)-.57)*5))
        relief=1+.022*scale*(1-belt)+.012*belt*math.cos(stride*TAU)
        rr=math.cos(angle)*dorsal*depth+math.sin(angle)*transverse*width
        ring.append(p+rr*relief)
        pearl=.50+.14*math.cos(angle*3+stride)+.19*math.cos(scale_phase*TAU)*math.sin(stride*math.pi)
        color=rgb("b2a0c3")+(rgb("f7e9e0")-rgb("b2a0c3"))*pearl
        red=max(0,min(1,(math.cos(angle+.13*math.sin(stride*.65))-.82)*18))
        garnet=rgb("872b39")+(rgb("d45d61")-rgb("872b39"))*(.38+.24*math.cos(stride*1.45))
        color=color*(1-red)+garnet*red
        belly=rgb("f0dfd7")*(.9+.07*math.cos(stride*TAU))
        palette.append((color*(1-belt)+belly*belt)*(1-.14*scale*(1-belt)))
    return ring,palette

def skin(spine,neck_skin,count):
    frames=[scales(spine,t,neck_skin) for t in np.linspace(0,1,count)]
    store=m.parts[m.group]["lens"];first=len(store)
    m.loft([f[0] for f in frames],"dbcbd6",finish="lens")
    pigments=np.array([f[1] for f in frames])
    for piece,cols in zip(store[first:],[pigments.reshape(-1,3),pigments[0],pigments[-1]]):
        piece[2][:,:3]=cols
skin(coil,False,174)
m.joint("Neck",neck_start);skin(neck,True,100)
m.joint("Head",neck(1))
sections=[(-.083,.700,.054,.021,.040),(-.077,.723,.010,.073,.055),
          (-.060,.729,-.050,.103,.064),(-.046,.723,-.106,.093,.052),
          (-.031,.711,-.166,.067,.036),(-.024,.702,-.202,.024,.012)]
part=m.parts["Head"]["lens"];first=len(part)
m.sweep([curve(sections,t) for t in np.linspace(0,1,27)],"e7d8d5",finish="lens",sides=40)
for v,n,c,_,_ in part[first:]:
    x,y,z=(v+m.joints["Head"]).T
    sagittal=x-(-.078-(z-.013)*.28)
    red=np.clip((.039+.017*np.sin(z*24)-np.abs(sagittal))*78,0,1)*np.clip((n[:,1]-.29)*3,0,1)
    freckle=.44+.20*np.sin(98*x+56*z)+.13*np.sin(79*z-99*x)
    pearl=rgb("b5a4b9")+(rgb("f7e8d8")-rgb("b5a4b9"))*freckle[:,None]
    c[:,:3]=pearl+(rgb("a73543")-pearl)*red[:,None]
for s in [-1,1]:
    center=np.array([-.052+s*.085,.738,-.104])
    n=unit((s*.89,.24,-.38));u=unit(np.cross((0,1,0),n));v=np.cross(n,u)
    rings=[]
    for w,h,d in [(1,1,-.002),(.94,.90,.002),(.82,.76,.004),(.44,.65,.005),(.06,.49,.006)]:
        rings.append([center+u*(.031*w*math.cos(a))+v*(.014*h*math.sin(a))+n*d
                      for a in np.arange(24)*TAU/24])
    m.loft(rings,"401e30",finish="lens",bands=["ad8790","65394a","bf424b","4c2031"])
    m.oval(center+n*.007+v*.003-u*.007,(.0027,)*3,"e9c9bc","lens",12)
    m.filament([(-.024+s*.022,.698,-.199,.0012),(-.031+s*.060,.697,-.159,.0024),
                (-.046+s*.086,.697,-.103,.0025),(-.055+s*.090,.701,-.078,.0009)],"906e81",sides=8)
    m.oval((-.035+s*.039,.728,-.166),(.005,.0022,.006),"754b56","matte",10)
finish(m,"backflash",{"Head":"Neck"})
