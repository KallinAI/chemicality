"""Anvilwing, a stocky slate owl with overlapping forged pinions. Front is -Z."""
import math
import numpy as np

from field_finish import shade_recesses
from sculpt import Model, TAU, rgb, unit

owl = Model()
slate = ["596579", "697285", "7a8290", "667388", "505e72"]


def plate(start, end, normal, width, color, arch=.022, gold=False):
    """Closed lanceolate plate, folded around a raised quill with worn edges."""
    start, end = np.array(start), np.array(end)
    tangent = unit(end-start)
    across = unit(np.cross(normal, tangent))
    out = unit(np.cross(tangent, across))
    rings = []
    for t, spread in [(0,.20),(.18,.77),(.40,1),(.65,.88),(.85,.49),(1,.025)]:
        center = start + (end-start)*t + out*arch*math.sin(math.pi*t)
        ring = []
        for u, v in [(1,0),(.83,.36),(.12,.78),(0,1.0),(-.12,.78),(-.83,.36),
                     (-1,0),(-.78,-.26),(0,-.36),(.78,-.26)]:
            ring.append(center+across*u*width*spread+out*v*.48*width*spread)
        rings.append(ring)
    first = len(owl.parts[owl.group]["alloy"])
    owl.loft(rings, color, finish="alloy")
    for pos, _, colors, _, _ in owl.parts[owl.group]["alloy"][first:]:
        local = pos + owl.joints[owl.group] - start
        t = (local @ tangent) / np.linalg.norm(end-start)
        cross = np.abs(local @ across) / width
        edge = np.exp(-((cross-.80)/.15)**2) * np.clip((t-.27)*2,0,1)
        spine = np.exp(-(cross/.072)**2) * np.clip((t-.10)*1.5,0,.65)
        colors[:,:3] *= (.74 + .33*np.clip(t,0,1) + .30*spine)[:,None]
        wear = edge*.68 if gold else edge*.32
        colors[:,:3] = colors[:,:3]*(1-wear[:,None])+rgb("c4ae86" if gold else "abb7c3")*wear[:,None]


owl.orb((0,.36,.045),(.247,.278,.241),"3c4659",sides=32,rings=19)
# The breast gorget overlaps down the centreline; a separate mantle covers the back.
for row, (y,radius) in enumerate([(.287,.205),(.375,.234),(.46,.224),(.54,.203)]):
    for j in range(12):
        a = TAU*(j+.5*(row%2))/12
        x,z = math.sin(a),math.cos(a)
        plate((radius*x,y,.04+radius*z),((radius+.014)*x,y-.144,.04+(radius+.014)*z),
              (x,0,z),.069,slate[(row+j)%5], .020, (row+j)%4==0)

for s in [-1,1]:
    x = s*.128
    owl.joint("Leg%s0"%("L" if s<0 else "R"),(x,.24,-.012))
    owl.sweep([(x,.25,-.012,.059,.068),(x,.17,-.003,.051,.05),
               (x,.095,-.04,.032,.032),(x,.053,-.055,.041,.05)],"816543",sides=14)
    for toe in [-1,0,1,2]:
        rear = toe == 2
        endx = x if rear else x + toe*.061
        endz = .046 if rear else -.174 + abs(toe)*.019
        owl.sweep([(x,.058,-.042,.027,.025),
                   ((x+endx)*.5,.052,(endz-.042)/2,.026,.025),
                   (endx,.05,endz,.023,.020),
                   (endx+.007*s,.029,endz+(.020 if rear else -.023),.011,.012),
                   (endx+.010*s,.009,endz+(.022 if rear else -.029),.002,.002)],
                  "bd8744", bands=["a47640","c89a55","dcc299","726049"],sides=12)

    # The overlapping flight feathers wrap down and back from the raised shoulder.
    owl.joint("Wing%s"%("L" if s<0 else "R"),(s*.198,.51,.013))
    owl.orb((s*.21,.44,.059),(.084,.133,.170),"3b465a",sides=24,rings=14)
    for j in range(5):
        z = -.067+j*.052
        plate((s*.220,.478,z),(s*(.355-.012*j),.159+.008*j,z+.151+.018*j),
              (s,.22,-.12),.050,slate[(j+2)%5],.025, j in [1,4])
    for row in range(2):
        for j in range(4-row):
            z = -.103+j*.059+row*.014
            plate((s*(.213-row*.011),.534+row*.058,z),
                  (s*(.315-row*.026),.305+row*.08,z+.115), (s,.36,-.12),
                  .054+row*.005,slate[(row+j+1)%5], .029, (j+row)%3==0)

owl.joint("Tail",(0,.32,.215))
for j in range(-2,3):
    plate((j*.043,.35,.18),(j*.066,.216-.014*abs(j),.498-.036*abs(j)),(0,1,.20),
          .055,slate[(j+4)%5],.009, j==0)

owl.joint("Head",(0,.55,-.043))
owl.orb((0,.627,-.047),(.248,.197,.226),"414858",sides=36,rings=24)
# Cheek armour sweeps away from the beak and cups the orbital opening.
for s in [-1,1]:
    for i in range(4):
        plate((s*(.049+.022*i),.576+.011*i,-.242+.010*i),
              (s*(.187+.017*i),.495+.022*i,-.117+.027*i),(s*.62,.05,-.83),
              .040,slate[(i+1)%5],.010,i==2)
    # Lens stacks are set into a slanted socket. Both eyes look slightly forward.
    center = np.array([s*.120,.636,-.233])
    n = unit((s*.41,.04,-.91))
    h = unit((s*-.91,0,-.41))
    up = unit(np.cross(n,h))
    if up[1] < 0:
        h = -h
        up = -up
    rings = []
    for rad,depth in [(1,0),(.91,.008),(.78,.015),(.67,.023),(.37,.031),(.09,.035)]:
        ring = []
        for a in np.linspace(0,TAU,48,endpoint=False):
            u,v = math.cos(a),math.sin(a)
            ring.append(center+n*depth + h*(.089*u*rad) +
                        up*((.065*v*(1-.23*abs(u)) + .018*u*h[0]*s)*rad))
        rings.append(ring)
    owl.loft(rings,"152b38",finish="lens",bands=["41434a","172c39","1593b4","60def1","112735"])
    dot = center+n*.036+up*.018-h*.012
    owl.orb(dot,(.012,.014,.011),"e2f9ec",finish="signal",sides=14,rings=8)

    # Metallic eyelids turn the round lens into the sharply overhung eye
    # of the field-guide portrait. Fine amber inlay follows the brow's bevel.
    for k, shade in [(1,"293b4b"),(-1,"626e7c")]:
        path = []
        for a in np.linspace(.03,math.pi-.03,13):
            u,v = math.cos(a),math.sin(a)
            p = center+n*(.009+.005*v) + h*(.090*u) + up*(k*.061*v*(1-.23*abs(u))+.018*u*h[0]*s)
            w = .003 + (.012 if k==1 else .005)*v
            path.append((*p,w,w*.82))
        owl.sweep(path,shade,sides=12)
    plate((s*.014,.652,-.281),(s*.215,.737,-.144),
          (s*.32,.52,-.81),.041,"707b8c",.022,True)
    # The armour wraps around the sides of the skull onto the nape.
    for j in range(3):
        a = .20+j*.61
        xa,za = math.cos(a),math.sin(a)
        plate((s*.222*xa,.704,-.043+.190*za),
              (s*.247*math.cos(a+.27),.590,-.043+.217*math.sin(a+.27)),
              (s*xa,.16,za),.061,slate[(3+j)%5],.025,j==1)

    # Three bevelled temple feathers form each swept brow and its rear crest.
    for j in range(3):
        plate((s*(.006+j*.049),.673+j*.017,-.265+j*.019),
              (s*(.180+j*.038),.787-j*.002,-.058+j*.104),
              (s*.19,.80,-.47),.064-j*.005,slate[(j+1)%5],.020,True)

# Crown scales extend over the nape, where the player sees them while following.
for row in range(3):
    for j in [-1,0,1]:
        z = -.162+row*.112
        arch = math.sqrt(max(.04,1-(j*.096/.25)**2-((z+.047)/.23)**2))
        y = .627+.196*arch
        plate((j*.094,y,z),(j*.122, y+.024-row*.025,z+.168),
              (j*.23,.95,.11),.059,slate[(j+row+3)%5],.015, j==0)
# Hooked upper mandible, separate lower edge and nostrils.
owl.sweep([(0,.625,-.234,.048,.035),(0,.615,-.273,.059,.036),
           (0,.593,-.310,.042,.032),(0,.563,-.326,.024,.018),
           (0,.543,-.326,.003,.003)],"d4a054",bands=["a3753e","e5b76a","d49b4b","88643b"],sides=18)
owl.sweep([(0,.572,-.241,.043,.022),(0,.563,-.270,.041,.018),
           (0,.559,-.303,.011,.008)],"976e3c",sides=18)
for s in [-1,1]:
    owl.orb((s*.034,.629,-.277),(.007,.005,.009),"5b4633",sides=12,rings=6)

for surfaces in owl.parts.values():
    for finish,pieces in surfaces.items():
        for _,_,_,uv,_ in pieces:
            uv[:,0] = {"matte":.125,"alloy":.5,"lens":.5,"signal":.875}[finish]
            uv[:,1] = .42 if finish=="signal" else 0
shade_recesses(owl)
owl.save("wild-anvilwing")
