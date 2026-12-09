"""A volcanic crab wearing a broad anvil-shaped crown of cracked basalt."""
import math
import numpy as np
from sculpt import TAU, rgb
from faceted_scutes import PlateStudio

m=PlateStudio()
armor=("261f32","47344b","79647b","b57d69")
claw=("302434","573d50","917283","c98251")

def magma(p,n):
    x,y,z=p.T
    variation=np.clip(.43+.22*np.sin(52*x+11*y)*np.cos(39*z-22*y)+.25*n[:,1],0,1)
    col=rgb("302532")+(rgb("614d61")-rgb("302532"))*variation[:,None]
    f=np.minimum(abs(np.sin(22*x+13*y-10*z+1.1*np.sin(17*z+21*y))),
                 abs(np.sin(24*z+15*x-14*y+.55*np.cos(23*x))))
    # Red-brown shoulders, a narrower orange interior and flecks of gold.
    for width,amount,tone in [(.24,.67,"9c583d"),(.115,.90,"d37a3c"),(.047,.94,"ffac56")]:
        col+=(rgb(tone)-col)*(amount*np.exp(-(f/width)**2))[:,None]
    return col

m.form([(-.215,.222,.041,.050),(-.148,.240,.136,.078),(-.034,.248,.196,.113),
        (.096,.244,.202,.116),(.194,.235,.152,.076),(.256,.207,.044,.036)],"4d374a",paint=magma)
for s,side in [(-1,"L"),(1,"R")]:
    for k,z in enumerate([-.013,.091,.179]):
        x=s*.139
        m.joint("Leg"+side+str(k),(x,.224,z))
        m.stroke([(x,.225,z,.053,.044),(s*.211,.232,z+.012,.052,.046),
                  (s*.286,.156,z+.047,.044,.039),(s*.325,.090,z+.022,.033,.028),
                  (s*(.337+.018*k),.020,z-.014,.002,.003)],"564052",sides=9,flat=True)
        m.scute((s*.156,.236,z),(s*.279,.176,z+.050),.055,.031,(s*.25,.95,0),armor)
        m.stroke([(s*.288,.165,z+.052,.004,.005),(s*.319,.112,z+.036,.004,.004),
                  (s*.337,.061,z+.020,.002,.002)],"c28152",finish="alloy",sides=6)
    m.joint("Claw"+side,(s*.123,.224,-.095))
    m.stroke([(s*.120,.226,-.093,.055,.046),(s*.199,.212,-.147,.057,.052),
              (s*.249,.178,-.213,.065,.063),(s*.268,.158,-.278,.073,.078),
              (s*.269,.167,-.302,.064,.063)],"503c4d",sides=12)
    for k,(x,y,z,tx,ty,tz) in enumerate([
            (.269,.165,-.257,.342,.042,-.431),(.251,.173,-.271,.205,.047,-.394)]):
        m.stroke([(s*x,y,z,.064,.050),(s*(x*.6+tx*.4),y+.001,z*.6+tz*.4,.065,.043),
                  (s*(x*.20+tx*.80),y*.53+ty*.47,z*.20+tz*.8,.035,.030),
                  (s*tx,ty,tz,.003,.003)],"614453",finish="alloy",sides=9,flat=True)
        m.scute((s*x,y+.036,z),(s*tx,ty+.007,tz),.043,.024,(s*.25,.94,-.17),claw)
    m.stroke([(s*.195,.241,-.145,.004,.004),(s*.207,.220,-.188,.006,.005),
              (s*.253,.230,-.231,.007,.006),(s*.279,.207,-.264,.003,.003)],
             "ec9d54",finish="signal",sides=7)
    m.group="Body"
    for k,z in enumerate([-.102,-.005,.098]):
        m.scute((s*.093,.314,z),(s*.192,.254,z+.094),.064,.034,(s*.60,.79,0),armor)

# A short, fluted neck seats the overhanging crown above the shoulder plates.
for s in [-1,1]:
    m.stroke([(s*.095,.260,.039,.087,.061),(s*.052,.364,.055,.070,.079),
              (s*.080,.445,.077,.072,.078),(s*.136,.519,.075,.097,.101)],
             "463448",sides=10,flat=True)
    m.stroke([(s*.118,.322,.031,.005,.005),(s*.096,.420,.034,.006,.006),
              (s*.146,.495,.018,.006,.006)],"b8754b",finish="alloy",sides=7)
# Horizontal cross-sections of the domed hammer. The two ends hook down at each
# side while a broad central bevel rises above the narrower underside.
rings=[]
for t in np.linspace(0,1,26):
    w=np.interp(t,[0,.18,.45,.70,.9,1],[.76,.93,1,.98,.82,.02])
    d=np.interp(t,[0,.19,.46,.79,1],[.76,.96,1,.89,.04])
    ring=[]
    for a in np.linspace(0,TAU,72,endpoint=False):
        cs,sn=math.cos(a),math.sin(a)
        xx=math.copysign(abs(cs)**.57,cs); zz=math.copysign(abs(sn)**.76,sn)
        x=.273*w*xx;z=.062+.176*d*zz
        y=.518+.130*t-.093*abs(xx)**3*(1-t)**2+.032*(1-zz**2)*(1-abs(xx))**2
        ring.append((x,y,z))
    rings.append(ring)
prior=len(m.parts["Body"]["alloy"])
m.loft(rings,"5d495c",finish="alloy")
for p,n,c,_,_ in m.parts["Body"]["alloy"][prior:]:
    c[:,:3]=magma(p,n)
m.joint("Head",(0,.246,-.122))
m.form([(-.241,.221,.055,.029),(-.207,.245,.095,.062),(-.164,.248,.118,.075),
        (-.109,.236,.089,.059)],"4b384b",paint=magma)
for s in [-1,1]:
    m.eye((s*.061,.251,-.221),(s*.42,.23,-.88),.028,.018,"ffa13d","6e4a44")
    m.scute((s*.009,.281,-.227),(s*.117,.279,-.156),.030,.017,(s*.22,.94,-.19),armor)
m.write("crushshell")
