"""Needletail's slate pelt, hooked awns and swept silver porcupine mantle."""
import math
import numpy as np
from sculpt import TAU,rgb
from terrestrial_studio import Studio,blend

m=Studio(); coat="53536f"; dark="343343"
m.form([(-.339,.380,.081,.114),(-.263,.409,.171,.184),(-.088,.407,.225,.214),
        (.108,.402,.234,.202),(.257,.365,.193,.168),(.346,.350,.101,.108),(.380,.354,.033,.049)],coat)
for s in [-1,1]:
    for rear in [0,1]:
        x=s*.141;z=.189 if rear else -.185
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.305,z))
        m.stroke([(x,.353,z,.088,.097),(x,.252,z+.012,.094,.089),(x,.171,z+.026*rear,.063,.070),
                  (x,.087,z-.01,.052,.055),(x,.054,z-.052,.057,.070)],coat,bands=[coat,"5c5a74","484658",dark])
        for j in [-1,0,1]:
            m.oval((x+j*.038,.045,z-.096+.014*abs(j)),(.028,.031,.046),"8d899d",detail=16)
m.group="Body"
# Quills form nested roofs over the flanks. Each blade curves back with two
# dark root bands, a bright facet along its spine and a silver point.
rng=np.random.default_rng(92)
for row,(z,ry,rx) in enumerate([(-.251,.190,.170),(-.135,.238,.225),(.00,.254,.247),
                                (.120,.242,.237),(.232,.208,.205),(.309,.161,.153)]):
    count=[7,9,11,11,9,7][row]
    for t in np.linspace(-1.28,1.28,count)+(.042 if row%2 else -.024):
        x=rx*math.sin(t);y=.398+ry*math.cos(t)
        length=.220+.069*math.cos(t)+.045*rng.random()
        outward=math.sin(t)*(.109+.031*rng.random());lift=.143*math.cos(t)+.04
        width=.037+.008*rng.random()
        path=[(x*.88,y-.033,z,width*.55,.026),
              (x,y,z+.011,width,.039),
              (x+outward*.33,y+lift*.37,z+length*.30,width*.88,.029),
              (x+outward*.68,y+lift*.77,z+length*.65,width*.43,.016),
              (x+outward,y+lift,z+length,.002,.002)]
        m.stroke(path,coat,sides=9,bands=[dark,"736c86","b6b0c9","e2deed"],finish="lens")
m.joint("Tail",(0,.305,.291))
m.stroke([(0,.318,.25,.093,.089),(.021,.292,.381,.073,.081),(.056,.287,.486,.051,.054),
          (.096,.318,.586,.037,.038),(.123,.353,.66,.012,.010)],coat)
for s in [-1,1]:
    for k in range(3):
        x=.025+k*.032;z=.399+k*.058
        m.stroke([(x,.303,z,.031,.034),(x+s*.021,.343,z+.06,.038,.028),
                  (x+s*.073,.387+k*.019,z+.161,.003,.003)],"bcbace",sides=8,bands=[coat,"d5d1e3"])
m.joint("Head",(0,.419,-.224))
m.form([(-.530,.381,.022,.022),(-.492,.389,.073,.054),(-.425,.435,.148,.115),
        (-.337,.474,.183,.165),(-.250,.470,.161,.144),(-.186,.433,.085,.084)],coat,
       paint=lambda p,n:blend(rgb("4c4a63"),rgb("928caa"),.19+.5*np.clip(-n[:,1],0,1)))
m.oval((0,.390,-.522),(.028,.022,.018),"322c3a","lens",18)
for s in [-1,1]:
    m.eye((s*.108,.461,-.434),(s*.62,.11,-.78),.053,.062,"c3bfdd","474456")
    m.ear((s*.103,.563,-.304),(s*.195,.728,-.257),.058,"716c83","b5a4b4",outward=(s*.30,.13,-1))
    for j in range(3):
        m.stroke([(s*(.017+j*.037),.591-j*.011,-.330,.032,.029),
                  (s*(.032+j*.040),.643-j*.015,-.298,.040,.035),
                  (s*(.041+j*.046),.700-j*.020,-.217,.022,.024),
                  (s*(.05+j*.055),.729-j*.019,-.178,.003,.003)],"a9a8c0",sides=9,bands=[coat,"878499","d3d0e1"])
m.write("needletail")
