"""Hexcap: a violet runed pileus and gilled veil over the face of a curled octopus."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from sculpt import TAU, rgb
from field_forms import FieldSculpt, tint

cap=FieldSculpt()
cx=.437;cz=.390
angles=np.arange(96)*TAU/96

def crown(t,a):
    # Latitude from the rolled lip to the apex.
    r=np.cos(t)
    wobble=1+.018*np.cos(7*a+.3)*r*r
    return np.stack([cx*r*wobble*np.cos(a), .589+.273*np.sin(t)+.009*r**4*np.sin(7*a),
                     -cz*r*wobble*np.sin(a)],axis=-1)

rings=[]
for r,y in [(.035,.543),(.37,.539),(.68,.531),(.89,.528),(.976,.546),(1,.572)]:
    rings.append([(cx*r*np.cos(a),y+.008*r*np.sin(7*a),-cz*r*np.sin(a)) for a in angles])
for t in np.linspace(0,1.565,43):
    rings.append(crown(t,angles))
cap.loft(rings,"86529c")
for p,_,color,_,_ in cap.parts["Body"]["matte"]:
    x,y,z=p.T
    a=np.arctan2(-z/cz,x/cx)
    underside=np.clip((.582-y)*26,0,1)
    capcolor=tint("673d84","a66bc1",.38+.24*np.sin(a*4+y*27)+.12*np.cos(a*9-y*64))
    capcolor+=(rgb("492b65")-capcolor)*np.clip((.621-y)*16,0,1)[:,None]
    capcolor+=(rgb("e4a8e5")-capcolor)*underside[:,None]
    color[:,:3]=capcolor

# Geometric, broken honeycomb inscriptions wrap the actual crown. Rings nearer
# the summit are smaller and offset, like the rows in the field-guide portrait.
for row,(latitude,da,dt,number) in enumerate([(.27,.255,.181,10),(.66,.280,.174,9),(1.03,.36,.142,7)]):
    for j in range(number):
        a=TAU*(j+.5*row)/number
        path=[]
        for k in range(6):
            for u in np.linspace(0,1,5,endpoint=k==5):
                angle=k*TAU/6
                v=(1-u)*np.array([np.cos(angle),np.sin(angle)])+u*np.array([np.cos(angle+TAU/6),np.sin(angle+TAU/6)])
                t=latitude+dt*v[1]
                az=a+da*v[0]
                p=crown(t,np.array(az))
                n=np.array([np.cos(t)*np.cos(az),np.sin(t),-np.cos(t)*np.sin(az)])
                path.append((*(p+.003*n),.0058 if row==0 else .0044))
        cap.filament(path,"fac3f9","signal",8)
# Gill plates stand proud under the lip, pinching together near the stipe.
for i in range(34):
    a=TAU*i/34
    d=np.array([np.cos(a),0,-np.sin(a)])
    q=[]
    for r,y,w,h in [(.35,.547,.010,.013),(.53,.534,.012,.021),(.75,.520,.014,.021),
                     (.89,.518,.010,.012),(.965,.542,.003,.007)]:
        q.append((cx*r*d[0],y,cz*r*d[2],w,h))
    cap.sweep(q,"b76dc7" if i%2 else "d38edb",guide=(-d[2],0,d[0]),sides=9)

cap.oval((0,.421,0),(.213,.177,.186),"935aad",sides=36)
for side in [-1,1]:
    p=np.array([side*.072,.452,-.159])
    cap.oval(p,(.044,.063,.028),"4c2b65")
    cap.oval(p+[0,0,-.019],(.031,.051,.016),"dfa2ed","signal")
    cap.oval(p+[0,.005,-.028],(.016,.030,.010),"fce4f8","signal")
for i in range(8):
    a=TAU*(i+.5)/8
    d=np.array([np.cos(a),0,np.sin(a)]); across=np.array([-d[2],0,d[0]])
    pivot=d*.115+[0,.36,0]
    cap.joint("Tendril%d"%i,pivot)
    # A curl with a thick elbow, a light ventral surface and a fine returning tip.
    ctl=[(.11,.36,0,.067),(.158,.304,-.010,.075),(.191,.233,-.020,.073),
         (.246,.171,-.010,.063),(.309,.177,.018,.051),(.353,.218,.042,.043),
         (.355,.265,.063,.034),(.327,.289,.071,.025),(.304,.279,.067,.016),
         (.301,.254,.058,.004)]
    length=.90+.13*np.sin(i*2)
    tilt=.041*np.sin(i*2.3)
    path=[]
    for r,y,l,w in ctl:
        p=d*r*length+across*l+[0,y+tilt*(r-.105)*3,0]
        path.append((*p,w,w*.92))
    smooth=PchipInterpolator(np.arange(len(path)),path,axis=0)(np.linspace(0,len(path)-1,32))
    cap.sweep(smooth,"aa74bb",sides=20)
    for p,n,col,_,_ in cap.parts[cap.group]["matte"]:
        brightness=np.clip(.39-.55*n[:,1]+.18*(n@d),0,1)
        col[:,:3]=tint("8950a4","e9b4dc",brightness)
    for j in [3,4,5,6]:
        r,y,l,w=ctl[j]
        p=d*(r*length+w*.42)+across*l+[0,y+tilt*(r-.105)*3-w*.68,0]
        cap.oval(p,(w*.39,.008,w*.39),"d6a0d2",sides=12)
cap.bake("hexcap")
