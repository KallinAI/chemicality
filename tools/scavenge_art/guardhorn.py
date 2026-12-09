"""Guardhorn's indigo flint mantle hangs over a dense cream ruff and four heavy padded paws."""
import math
import numpy as np
from faceted_scutes import PlateStudio, muzzle_paint
from opal import mask_plate
from porcelain import MaskSurface
from sculpt import TAU
from veined_scutes import scute

m=PlateStudio()
flint=("363747","605c79","9c97aa","ca9860")
dark=("423d4a","776273","a296a4","bd976a")
ivory=("88705f","c7b29e","ead9c3","d4bba6")
body=[(-.265,.342,.060,.100),(-.202,.354,.153,.145),(-.080,.358,.191,.162),
      (.082,.359,.201,.164),(.219,.344,.187,.148),(.309,.320,.137,.104),(.381,.298,.047,.048)]
m.form(body,"897780",paint=muzzle_paint("675969","9b8683","c5af97",-.132,.265))
shell=MaskSurface(body)
for s in [-1,1]:
    for row,a in enumerate([1.28,.77,.25]):
        for j in reversed(range(4)):
            z=-.186+.119*j+.024*(row%2)
            root=shell.point(s,z,a,.004)
            end=shell.point(s,min(.377,z+.165),a+.20,.015)
            tip=end+np.array([s*.012,.009-.021*(j==3),.020])
            scute(m,root,tip,.082-.006*row,(s*math.sin(a),math.cos(a),.05),
                  flint[0],flint[2],flint[3],depth=.43,arch=.38,seed=j-row)
    # Pendulous throat locks continue around either shoulder.
    for j in range(7):
        a=.09+j*.25
        dx,dz=s*math.sin(a),-math.cos(a)
        root=np.array([dx*.159,.397,-.126+dz*.131])
        m.scute(root,root+[dx*.025,-.132+.015*abs(dx),.027*dz+.025],.054,.030,
                (dx,.14,dz),ivory,finish="matte")
    for j,z in enumerate([-.169,.187]):
        side="L" if s<0 else "R"
        x=s*(.144+.011*j)
        m.joint("Leg"+side+str(j),(x,.314,z))
        knee=np.array([x+s*.027,.211,z-.025*j])
        ankle=np.array([x+s*.050,.093,z+.045*j])
        m.stroke([(x,.343,z,.081,.086),(*knee,.080,.074),(*ankle,.051,.052)],
                 "7c6c74",sides=18,bands=["796972","8d7c80"])
        for k in range(3):
            root=(x+s*.069,.286-.050*k,z+.015-.012*k)
            m.scute(root,(root[0]+s*.022,root[1]-.099,root[2]-.031),.047,.017,(s,.29,-.30),dark)
        m.oval((ankle[0],.063,ankle[2]-.040),(.077,.051,.085),"7b6b70")
        for t in [-1,0,1]:
            xx=ankle[0]+t*.047;zz=ankle[2]-.067
            m.stroke([(xx,.080,zz,.029,.028),(xx,.067,zz-.037,.029,.028),
                      (xx,.042,zz-.053,.020,.021),(xx,.024,zz-.054,.006,.007)],"ccb194",
                     sides=11,bands=["8c7c71","c7ae91","ab927e"])
    m.group="Body"
m.joint("Head",(0,.393,-.163))
sections=[(-.459,.337,.033,.025),(-.431,.346,.086,.045),(-.354,.379,.132,.070),
          (-.284,.403,.159,.102),(-.211,.423,.178,.118),(-.143,.420,.146,.100),(-.096,.415,.085,.064)]
m.form(sections,"857b86",paint=muzzle_paint("675f70","a5979c","cdbbb0",-.340,.337))
face=MaskSurface(sections)
for s in [-1,1]:
    m.iris((s*.119,.402,-.347),(s*.71,.15,-.70),.048,.036)
    # Two interlocking rows over the orbit meet at the pointed split nasal ridge.
    mask_plate(m,face,s,(-.431,-.168),(.30,.54),.35,.031,("655c79","9d93a4","d1a464"))
    mask_plate(m,face,s,(-.382,-.158),(.85,1.06),.19,.024,("51475e","8c8497","cba16a"))
    for j in range(3):
        root=face.point(s,-.242+.036*j,.42+.43*j,.011)
        tip=root+[s*(.024+.014*j),.040-.031*j,.122+.020*j]
        m.scute(root,tip,.061,.028,(s*.55,.59,-.30),flint if j!=2 else dark)
    face.ridge(m,s,[(-.445,.92,.003,.002),(-.437,1.02,.007,.007),(-.425,1.04,.005,.003)],"48414c")
    face.ridge(m,s,[(-.434,1.96,.004,.002),(-.398,1.98,.005,.004),(-.358,1.94,.004,.002)],"594956")
m.write("guardhorn")
