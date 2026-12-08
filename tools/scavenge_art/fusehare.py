"""A crouched ember hare with folded haunches, warm ruff and long, independently pricked ears."""
import numpy as np
from terrestrial_studio import Studio, blend
from woodland_shapes import cat_face, paw, finish
from sculpt import rgb
from veined_scutes import scute

m = Studio()
rust, copper, ivory = "ab593f", "e89158", "ffe3ba"


def coat(p,n):
    x,y,z = p.T
    fur = blend(rgb(rust),rgb(copper),.54+.19*np.sin(z*17+x*25-y*29)+.12*n[:,1])
    return blend(fur,rgb(ivory),np.clip(-n[:,1]-.25,0,1)*.9)


m.form([(-.27,.34,.083,.12),(-.18,.355,.168,.19),(.02,.349,.202,.231),
        (.19,.325,.226,.242),(.30,.30,.197,.202),(.397,.298,.049,.071)],copper,paint=coat)
for s,side in [(-1,"L"),(1,"R")]:
    for rear,z in enumerate([-.136,.174]):
        x=s*(.126 if not rear else .164)
        m.joint("Leg"+side+str(rear),(x,.319,z))
        if rear:
            m.oval((x+s*.020,.237,z+.002),(.135,.196,.164),"d58250")
            for j in range(3):
                m.stroke([(x+s*.124,.269-.024*j,z+.03,.022,.035),
                          (x+s*.142,.247-.021*j,z+.066,.024,.033),
                          (x+s*.132,.221-.021*j,z+.097,.002,.004)],"e39a69")
        m.stroke([(x,.297,z,.080,.081),(x,.168,z+.035,.061,.056),
                  (x,.080,z-.028,.053,.070)],"d99160")
        paw(m,x,.051,z-.071,.069,.123,"c18c75","efd3af")
    m.group="Body"
    for row in range(2):
        for j in range(4):
            z=-.122+j*.091
            x=s*(.091+row*.067)
            y=.53+.026*np.cos((z-.06)*8)-row*.076
            scute(m,(x,y,z),(x+s*(.047+.008*j),y-.035,z+.16),.055,(s*.65,1,.15),
                  "ba483b","ec7758","ffbe54",depth=.20,seed=j,finish="matte")
    # Short cream ventral fur overlaps the foreleg, down to the dewlap.
    for k in range(4):
        z=-.085+k*.083
        m.stroke([(s*.153,.249,z,.034,.038),(s*.141,.218,z+.023,.037,.043),
                  (s*.115,.188,z+.043,.004,.006)],"e9b986")
    for k in range(4):
        x=s*(.018+k*.041)
        m.stroke([(x,.428,-.182,.057,.062),(x*1.08,.344,-.211,.059,.050),
                  (x*1.13,.246+.021*k,-.213+.011*k,.006,.006)],ivory)
m.group="Body"
m.joint("Tail",(0,.334,.344))
m.oval((0,.357,.391),(.082,.083,.078),"f4c899")
m.joint("Head",(0,.442,-.176))
def facial_fur(p, n):
    x,y,z=p.T
    color=coat(p,n)
    # A cream lower face rising over the nose and an ochre swept eyebrow.
    waterline=.465+.014*np.cos((z+.38)*17)+.020*np.clip((-z-.31)*8,0,1)
    color=blend(color,rgb("f4d2a3"),np.clip((waterline-y)*49,0,1))
    brow=np.exp(-((y-.572-.17*(z+.34))/.017)**2)*np.clip((-z-.23)*12,0,1)
    return blend(color,rgb("803e34"),brow*.72)

m.form([(-.449,.438,.038,.030),(-.417,.449,.092,.063),(-.356,.489,.143,.110),
        (-.286,.516,.175,.139),(-.204,.526,.158,.131),(-.139,.526,.058,.071)],copper,paint=facial_fur)
for s,side in [(-1,"L"),(1,"R")]:
    m.eye((s*.123,.524,-.365),(s*.67,.20,-.73),.055,.042,"e96621","74372a")
    m.stroke([(s*.058,.551,-.389,.009,.011),(s*.092,.567,-.374,.021,.018),
              (s*.134,.571,-.348,.022,.019),(s*.159,.559,-.315,.009,.014)],
             "ac623f",sides=14)
    for j in range(3):
        m.stroke([(s*.129,.464+.025*j,-.263,.034,.047),(s*.161,.450+.029*j,-.215,.049,.042),
                  (s*(.175+.010*j),.441+.032*j,-.159,.004,.005)],"eab586")
    m.oval((s*.052,.439,-.411),(.063,.040,.038),ivory)
cat_face(m,.076,.440,-.418,"8d4b42",ivory)
for s,side in [(-1,"L"),(1,"R")]:
    base=(s*.080,.596,-.203)
    m.joint("Ear"+side,base)
    m.ear(base,(s*.204,.887+.027*s,-.100+.034*s),.073,"b65d43","efa994",outward=(s*.16,.12,-1))
    for j in range(3):
        x=s*(.080+j*.012)
        m.stroke([(x,.605,-.239,.009,.008),(x+s*.013,.645,-.215,.013,.011),
                  (x+s*.025,.681+.012*j,-.203,.002,.002)],ivory)
finish(m,"fusehare",{"EarL":"Head","EarR":"Head"})
