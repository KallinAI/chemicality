"""Clipclaw's steep overlapping armor dome, gold face shield and four digging feet."""
import numpy as np
from faceted_scutes import PlateStudio, muzzle_paint

m=PlateStudio()
steel=("292d41","56617a","adbad0","d49a55")
gold=("5a3c35","b78344","efc881","e9a851")
belly=("393448","645b68","a499a1","916b53")
m.form([(-.29,.33,.07,.09),(-.20,.36,.23,.19),(.01,.40,.305,.297),
        (.22,.41,.31,.315),(.40,.35,.24,.23),(.52,.29,.07,.09)],"434453")

# Scutes lie against radial cross sections of the domed mantle. The lowest
# skirt drapes over the haunches while the tallest roof plates overlap forward.
for row,(z,y,rx,ry) in enumerate([(-.17,.37,.241,.228),(-.018,.4,.29,.275),
                                     (.13,.404,.316,.300),(.269,.392,.300,.290),(.386,.348,.238,.232)]):
    for k in range(-3,4):
        a=k*.43
        n=np.array([np.sin(a),np.cos(a),.03])
        root=np.array([rx*np.sin(a),y+ry*np.cos(a),z])
        tip=root+np.array([np.sin(a)*.053,.042*np.cos(a)-.064*abs(np.sin(a)),.194-.031*abs(np.sin(a))])
        m.scute(root,tip,.106 if k else .098,.042,n,steel,sweep=.008*np.sin(k+row))
# The last shell course turns down across the rump rather than ending in a lip.
for k in range(-3,4):
    x=.060*k
    m.scute((x,.521-.027*abs(k),.385),(x*1.14,.270-.014*abs(k),.495-.018*abs(k)),
            .054,.032,(k*.16,.28,1),steel)
for s in [-1,1]:
    for j,z in enumerate([-.13,.235]):
        side="L" if s<0 else "R"
        m.joint("Leg"+side+str(j),(s*.170,.303,z))
        m.stroke([(s*.154,.32,z,.090,.086),(s*.229,.228,z+.028,.097,.085),
                  (s*.25,.140,z-.009,.080,.068),(s*.25,.088,z-.068,.073,.052)],"4c4858",sides=20)
        m.scute((s*.222,.234,z+.051),(s*.27,.129,z+.018),.051,.029,(s,.15,.65),steel)
        for k in range(3):
            m.scute((s*.235,.248-k*.04,z+.027-k*.019),(s*(.303-k*.006),.215-k*.047,z-.045-k*.013),
                    .047,.022,(s,.6,-.15),steel)
        for k in range(3):
            xx=s*(.185+.039*k)
            m.scute((xx,.160+.014*(1-abs(k-1)),z-.018),(xx+s*.011,.090,z-.092),
                    .026,.015,(s*.28,.65,-.72),steel)
        for t in [-1,0,1]:
            x=s*(.249+.047*t)
            m.oval((x,.070,z-.096+.014*abs(t)),(.032,.034,.052),"ba926a",detail=16)
            m.stroke([(x,.070,z-.105+.014*abs(t),.026,.026),(x,.052,z-.150+.015*abs(t),.021,.019),
                      (x+s*.006,.025,z-.170+.018*abs(t),.003,.003)],"bd995d",finish="alloy")
m.joint("Head",(0,.33,-.195))
m.form([(-.485,.271,.031,.034),(-.452,.301,.112,.078),(-.391,.343,.195,.132),
        (-.294,.375,.222,.185),(-.208,.38,.188,.179),(-.156,.38,.113,.100)],"595461",paint=muzzle_paint("5e5362","8e7b87","d5ad7d",-.392,.295))
m.scute((0,.357,-.409),(0,.266,-.478),.094,.024,(0,.6,-.75),gold)
for s in [-1,1]:
    m.iris((s*.139,.338,-.428),(s*.56,.04,-.83),.061,.070,pupil=False)
    for k in range(3):
        m.scute((s*(.063+k*.044),.430-k*.024,-.397+k*.011),
                (s*(.118+k*.052),.500-k*.053,-.263+k*.009),.046,.032,(s*.53,.58,-.64),steel)
    m.scute((s*.091,.375,-.440),(s*.202,.427,-.361),.029,.019,(s*.45,.4,-.79),gold)
    m.oval((s*.039,.287,-.477),(.011,.008,.006),"362e32")
    m.scute((s*.129,.287,-.407),(s*.217,.330,-.307),.034,.021,(s*.74,-.05,-.68),belly)
m.scute((0,.384,-.434),(0,.571,-.265),.076,.029,(0,.58,-.81),steel)
for k in range(-2,3):
    m.scute((k*.032,.434-.011*abs(k),-.345),(k*.048,.532-.015*abs(k),-.200),
            .048,.030,(k*.21,.89,-.43),steel)
for s in [-1,1]:
    m.ink([(s*.032,.286,-.472,.006),(s*.047,.286,-.469,.008),(s*.053,.289,-.464,.004)],
          (s*.27,.28,-1),"3d3030")
    m.ink([(s*.012,.257,-.469,.002),(s*.074,.256,-.450,.005),(s*.134,.264,-.409,.007),
           (s*.159,.276,-.377,.002)],(s*.40,-.15,-1),"52404a")
    m.ink([(s*.067,.338,-.445,.005),(s*.083,.381,-.431,.014),(s*.129,.409,-.404,.018),
           (s*.163,.414,-.377,.011),(s*.182,.410,-.357,.002)],(s*.47,.39,-.8),"d4a362","alloy")
m.write("clipclaw")
