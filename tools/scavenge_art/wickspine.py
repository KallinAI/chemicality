"""Wickspine, a soot-colored kiln kitten wearing a cracked wax mask and living candle wicks."""
import numpy as np
from terrestrial_studio import Studio
from porcelain import MaskSurface, fired_clay
from field_finish import save_field_sculpt
from sculpt import TAU, rgb

m=Studio()


def candle(x,y,z,r,height,lean):
    angles=np.arange(30)*TAU/30
    # Softened wax rim bunches unevenly around a recessed charred wick.
    rings=[]
    for t,scale in [(0,1.20),(.18,1.03),(.76,.95),(.98,1),(1,.86),(.92,.55),(.91,.08)]:
        rings.append([(x+r*scale*np.cos(a),y+t*height+.009*t*np.sin(3*a+.3),
                       z-r*scale*np.sin(a)) for a in angles])
    m.loft(rings,"f2d3af",bands=["cbab95","e4c2a2","f4d8bb","ffe6c4","eaba85","946548"])
    for j in range(5):
        a=j*TAU/5+.26
        px,pz=x+.93*r*np.cos(a),z-.93*r*np.sin(a)
        end=y+height*(.12+.38*(.5+.5*np.sin(4*a)))
        m.stroke([(px,y+height*.92,pz,r*.18,r*.18),(px,end+.012,pz,r*.15,r*.16),
                  (px,end,pz,r*.18,r*.18),(px,end-.011,pz,.003,.003)],"f5dbbf",sides=11)
    h=y+height
    m.bar((x,h-.008,z),(x+lean*.1,h+.031,z),.005,"5d3b38",sides=9)
    m.stroke([(x,h+.017,z,.008,.010),(x-.007,h+.035,z,.027,.022),
              (x-.004,h+.064,z,.034,.025),(x+.007,h+.094,z,.024,.019),
              (x+lean*.75,h+.120,z,.011,.008),(x+lean,h+.146,z+.008,.001,.001)],
             "f58a26",bands=["ffae2d","ff9b26","ff9021","f87922","e76b27"],finish="signal",sides=14)
    m.stroke([(x,h+.019,z-.016,.007,.006),(x,h+.040,z-.018,.018,.012),
              (x+.006,h+.065,z-.015,.012,.011),(x+.012,h+.087,z-.011,.001,.001)],
             "ffd55a",finish="signal",sides=12)

m.form([(-.216,.291,.091,.134),(-.160,.310,.143,.163),(-.012,.298,.174,.170),
        (.139,.258,.196,.184),(.243,.215,.162,.155),(.298,.215,.059,.086)],"645b61")
for s in [-1,1]:
    # The fault that glows across each flank curves up over the heavy rump.
    for radius,col,finish in [(.021,"ac683c","matte"),(.010,"ffb64a","signal")]:
        m.stroke([(s*.162,.324,-.040,radius*.4,radius*.5),(s*.183,.301,.025,radius,radius),
                  (s*.173,.343,.101,radius,radius),(s*.163,.359,.170,radius,radius),
                  (s*.158,.316,.222,radius*.4,radius*.5)],col,sides=10,finish=finish)
    for j in range(3):
        p=(s*(.087+.026*j),.426-.038*j,.045+.017*j)
        m.stroke([(*p,.032,.019),(s*(.118+.024*j),p[1]-.015,p[2]+.067,.047,.020),
                  (s*(.143+.016*j),p[1]-.033,p[2]+.123,.006,.008)],"8d8386",sides=7,flat=True)
for s,hand in [(-1,"L"),(1,"R")]:
    for j,(z,hip,width) in enumerate([(-.130,.112,.054),(.172,.148,.087)]):
        m.joint("Leg%s%d"%(hand,j),(s*hip,.235,z))
        m.stroke([(s*hip,.241,z,width,width*.91),(s*(hip+.012),.176,z+.020,width*1.10,width),
                  (s*(hip+.023),.104,z-.007,width*.81,width*.76),
                  (s*(hip+.019),.065,z-.036,width*.71,width*.69)],"746970",sides=17)
        m.oval((s*(hip+.023),.049,z-.047),(width,.044,width*1.24),"7b6d70",detail=18)
        for k in [-1,0,1]:
            m.oval((s*(hip+.023)+k*width*.51,.034,z-.047-width*(.75-.11*abs(k))),
                   (width*.28,.020,.024),"cdb59a",detail=12)
m.joint("Tail",(.028,.190,.233))
m.stroke([(.019,.169,.234,.075,.074),(.063,.179,.320,.089,.076),
          (.098,.237,.388,.081,.084),(.108,.326,.390,.073,.082),
          (.098,.392,.369,.059,.063)],"837678",bands=["82767c","8d8283","b8a79e","cab6a6"],sides=21)
candle(.097,.372,.367,.048,.057,.027)
m.joint("Head",(0,.343,-.154))
skull=[(-.422,.421,.042,.026),(-.393,.431,.086,.050),(-.355,.442,.127,.080),
       (-.307,.454,.163,.121),(-.235,.470,.181,.141),(-.178,.473,.178,.139),
       (-.105,.463,.143,.117),(-.067,.457,.065,.077)]
m.form(skull,"d6c2af",paint=fired_clay)
mask=MaskSurface(skull)
m.oval((0,.391,-.376),(.086,.032,.059),"8c7571")
for s in [-1,1]:
    mask.eye(m,s,-.335,1.17,.051,.51)
    # Sweeping, split forehead plates terminate at the inner corners of the eyes.
    mask.ridge(m,s,[(-.403,.32,.006,.005),(-.374,.38,.013,.014),(-.342,.41,.017,.020),
                    (-.300,.34,.017,.024),(-.257,.28,.013,.024),(-.224,.42,.001,.009)],"e5cfb5")
    mask.ridge(m,s,[(-.389,.57,.004,.003),(-.361,.60,.005,.006),(-.334,.56,.006,.006),
                    (-.306,.55,.004,.004),(-.286,.57,.003,.002)],"997d73")
    # Plump muzzle pads and a central triangular nose stand off the lower jaw.
    m.oval((s*.038,.413,-.401),(.055,.035,.049),"d1b9a4",detail=22)
    for k in range(3):
        m.oval((s*(.046+.011*k),.419+.006*(k%2),-.444+.004*k),(.0035,.003,.003),"9b8175",detail=9)
    for j in range(2):
        p=np.array([s*(.117+.019*j),.445-.034*j,-.306+.025*j])
        m.stroke([(*p,.029,.019),(*(p+[s*.042,.003,.061]),.043,.019),
                  (*(p+[s*.085,.032,.135]),.003,.002)],"e6d7ca",sides=10)
    m.stroke([(s*.036,.517,-.363,.015,.012),(s*.085,.536,-.331,.026,.017),
              (s*.133,.530,-.285,.024,.018),(s*.158,.539,-.223,.004,.004)],"f0dfca",sides=13)
    m.stroke([(0,.415,-.449,.005,.005),(s*.013,.400,-.447,.004,.005),
              (s*.035,.395,-.441,.004,.004),(s*.052,.399,-.437,.002,.002)],"705751",sides=10)
m.stroke([(0,.438,-.433,.028,.012),(0,.434,-.445,.030,.015),(0,.424,-.452,.017,.011),
          (0,.417,-.449,.006,.006)],"6e5551",sides=15)
for s in [-1,1]:
    m.oval((s*.016,.435,-.454),(.006,.004,.003),"432e34",detail=11)
candle(0,.596,-.173,.061,.118,.047)
for s,hand in [(-1,"L"),(1,"R")]:
    p=np.array([s*.132,.534,-.148])
    m.joint("Ear"+hand,p)
    q=p+[s*.115,.246,.049]
    m.ear(p,q,.063,"60555a","ce8551",outward=(s*.3,.16,-1),roundness=.68)
    m.stroke([(*(p+[0,.023,-.003]),.021,.010),(*(p+[s*.049,.083,.001]),.023,.012),
              (*(p+[s*.084,.157,.018]),.010,.007),(*(q-[s*.011,.036,.010]),.001,.001)],
             "efaa57",sides=10)
save_field_sculpt(m,"wickspine",joint_parents={"EarL":"Head","EarR":"Head"},signal=.70)
