"""Lodestone's hunched iron pangolin; each shingle has an oxidized copper cutting edge."""
import math

import numpy as np

from field_finish import shade_recesses
from sculpt import Model, rgb, unit

m=Model()


def bead(center,radii,color,finish="matte"):
    m.orb(center,radii,color,sides=20,rings=12,finish=finish)


def plate(base,outward,back,width,length,proud,variant):
    n=unit(outward)
    b=unit(back-np.dot(back,n)*n)
    right=unit(np.cross(b,n))
    base=np.array(base)
    # Pointed shingle with a flush root, convex keel and a raised tip. Tint
    # one flank a shade lighter to catch the raking canyon light.
    outline=np.array([[-.54,-.92],[-.99,-.38],[-.88,.31],[-.45,.81],
                      [0,1.25],[.49,.74],[.91,.26],[1,-.43],[.49,-.94]])
    if np.dot(np.cross(right,b),n)<0:
        outline=outline[::-1]
    # The outline is clockwise in the local right/back plane.
    outline=outline[::-1]
    rings=[]
    for scale,height in [(.91,-.015),(1,0),(.96,.009),(.845,.017),(.52,proud*.84),(.045,proud)]:
        u,v=outline.T*scale
        lift=(np.maximum(v,0)**1.5)*proud*.64
        rings.append(base+u[:,None]*width*right+v[:,None]*length*b+(lift+height)[:,None]*n)
    hues=["666775","747582","555d6d","686376"]
    m.loft(rings,hues[variant%4],bands=["353441","754c3c","bf824d",hues[variant%4],hues[(variant+1)%4]])
    # One broken copper inclusion runs diagonally across the exposed surface.
    if variant%3!=1:
        path=[]
        for u,v,h,r in [(-.62,.29,.56,.003),(-.31,.16,.84,.005),(-.06,.29,.96,.004),(.12,.52,.80,.0015)]:
            p=base+right*(u*width)+b*(v*length)+n*(h*proud+.008)
            path.append((*p,r,r))
        m.sweep(path,"b68054",sides=7)


bead((0,.401,.026),(.280,.333,.361),"423f48")
# More rows around the flanks than the narrowed rump; the final row overlaps
# the base of the tail. Front plates slope into the raised brow.
for i,(z,rx,ry) in enumerate([(-.198,.194,.225),(-.115,.250,.299),(-.022,.283,.338),
                               (.070,.279,.333),(.160,.260,.305),(.242,.229,.250),(.304,.172,.192)]):
    count=7 if i in [0,6] else 9
    for j,angle in enumerate(np.linspace(-1.82,1.82,count)):
        a=angle+(.075 if i%2 else -.035)
        x=rx*math.sin(a)
        y=.398+ry*math.cos(a)
        normal=unit([math.sin(a),math.cos(a),(z-.045)*1.85])
        plate((x,y,z),normal,[0,0,1],.072 if count==7 else .078,.092,.048,(i*5+j))

m.joint("Tail",(0,.35,.294))
tail=[(0,.368,.279,.155,.134),(.031,.312,.393,.139,.109),(.096,.245,.462,.123,.083),
      (.171,.175,.458,.099,.071),(.237,.119,.393,.079,.059),(.268,.092,.295,.053,.041),
      (.264,.088,.205,.029,.027),(.247,.102,.151,.003,.004)]
m.sweep(tail,"48414b",sides=22)
for i,(x,y,z,r,d) in enumerate(tail[1:-1],1):
    center=np.array([x,y,z])
    forward=unit(np.array(tail[i+1][:3])-np.array(tail[i-1][:3]))
    sideways=unit(np.cross([0,1,0],forward))
    upwards=unit(np.cross(forward,sideways))
    for j,a in enumerate([-.94,0,.94]):
        n=unit(upwards*math.cos(a)+sideways*math.sin(a))
        plate(center+n*(d*.85),n,forward,r*.67,r*.74,r*.36,i+j)

for s in [-1,1]:
    for rear in [0,1]:
        x=s*(.166 if rear else .153)
        z=.217 if rear else -.173
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.292,z))
        m.sweep([(x,.326,z,.076,.082),(x+s*.024,.252,z+.005,.083,.081),
                 (x+s*.041,.178,z-.012,.062,.064),(x+s*.033,.112,z-.050,.050,.062),
                 (x+s*.034,.071,z-.077,.049,.056)],"594a46",sides=18)
        bead((x+s*.034,.058,z-.092),(.070,.048,.084),"53413e")
        for j in [-1,0,1]:
            xx=x+s*.034+.035*j
            m.sweep([(xx,.071,z-.137,.024,.023),(xx,.071,z-.168,.022,.021),
                     (xx,.054,z-.199+.011*abs(j),.014,.016),
                     (xx,.026,z-.209+.012*abs(j),.002,.002)],"cbb69e",sides=12)

m.joint("Head",(0,.424,-.193))
# Smooth, long triangular rostrum recedes between two armored brows.
m.sweep([(0,.460,-.126,.129,.128),(0,.462,-.218,.181,.169),
         (0,.437,-.300,.167,.144),(0,.392,-.365,.133,.109),
         (0,.356,-.419,.089,.073),(0,.338,-.475,.043,.037)],
        "a47d61",sides=30)
bead((0,.345,-.464),(.047,.029,.025),"836450")
for s in [-1,1]:
    bead((s*.021,.348,-.486),(.009,.007,.004),"453333")
    bead((s*.108,.421,-.348),(.058,.062,.049),"493c3b")
    bead((s*.114,.422,-.369),(.046,.051,.033),"212937","lens")
    bead((s*.118,.424,-.385),(.032,.039,.022),"1dabcb","signal")
    bead((s*.120-.004,.427,-.398),(.018,.026,.014),"7debf3","signal")
    # Folded leaf ears peek out immediately behind the brow scales.
    ear=[(-.029,-.028),(-.031,.029),(-.012,.070),(.031,.111),
         (.053,.099),(.055,.049),(.043,.012),(.020,-.020)]
    rings=[]
    for size,depth in [(.15,.021),(.82,.020),(1,0),(.79,-.011),(.39,.001),(.04,.010)]:
        loop=[(s*(.142+.012+(x-.012)*size),.465+.04+(y-.04)*size,
               -.235+depth+y*.22) for x,y in ear]
        rings.append(loop if s==1 else loop[::-1])
    m.loft(rings,"8f684e",bands=["675148","a47755","d29660","875b44","66504a"])
    brow=[]
    for i in range(13):
        a=.08+math.pi*.90*i/12
        r=.003+.008*math.sin(a)
        brow.append((s*(.111+.044*math.cos(a)),.426+.045*math.sin(a),
                     -.393+.016*math.cos(a),r,r))
    m.sweep(brow,"795344",sides=10)
    for j in range(3):
        plate((s*(.115+.010*j),.475+j*.018,-.330+j*.042),
              [s*.75,.61,-.38],[0,.2,1],.061,.088,.035,j)
    m.sweep([(s*.020,.324,-.481,.002,.002),(s*.053,.326,-.457,.003,.003),
             (s*.078,.340,-.432,.002,.002)],"675146",sides=7)
for j in range(3):
    plate((0,.472+.057*j,-.362+.066*j),[0,.82,-.57],[0,.35,1],
          .056+.017*j,.063+.016*j,.025+.008*j,2+j)

# A final shield sits on the forward slope, clear of the rostrum.
plate((0,.421,-.405),[0,.61,-.79],[0,.83,.55],.045,.062,.015,1)
for finishes in m.parts.values():
    for finish,pieces in finishes.items():
        for points,_,colors,uv,_ in pieces:
            uv[:,0]={"matte":.125,"lens":.5,"signal":.875}[finish]
            if finish=="signal":
                uv[:,1]=.88
            elif finish=="matte":
                x,y,z=points.T
                grain=.97+.03*np.sin(56*x+32*z+7*np.sin(y*18))
                colors[:,:3]*=grain[:,None]
shade_recesses(m)
m.save("wild-lodestone")
