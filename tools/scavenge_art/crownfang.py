"""First-form snow leopard cub: plush spotted haunches, round ears and a ringed plume."""
import math
import numpy as np
from scipy.spatial import cKDTree
from sculpt import Model, TAU, rgb
from woodland_shapes import oval,lock,blend,eyes,ears,paw,cat_face,finish

m=Model()
def rosettes(n,seed):
    rng=np.random.default_rng(seed)
    sites=[]
    while len(sites)<n:
        q=rng.normal(size=3);q/=np.linalg.norm(q)
        if not sites or np.linalg.norm(sites-q,axis=1).min()>.20:
            sites.append(q)
    tree=cKDTree(sites)
    def paint(p,norm):
        x,y,z=p.T
        distance,index=tree.query(p)
        size=.104+.012*np.cos(index*3)
        ring=np.exp(-((distance-size)/.065)**2)
        solid=np.exp(-(distance/.11)**3)
        value=np.where(index%3==1,solid,ring) * np.clip((y+.60)*2.7,0,1)
        # Clear mouth and face mask leave the eyes legible.
        if seed==4:value*=np.clip((z+.79)*5,0,1)
        base=blend(rgb("bbb5c2"),rgb("f2eaea"),np.clip(.6-.25*y-.22*z,0,1))
        return blend(base,rgb("63566d"),value)
    return paint
coat=rosettes(46,8)
oval(m,(0,.404,.088),(.211,.251,.337),"d7d3de",detail=64,paint=coat)
oval(m,(0,.462,-.117),(.183,.193,.173),"e6e0e3",detail=36)
for s in [-1,1]:
    for rear in [0,1]:
        x=s*(.151 if rear else .120); z=.214 if rear else -.164
        m.joint("Leg%s%d"%("L" if s<0 else "R",rear),(x,.352,z))
        oval(m,(x,.244 if rear else .207,z),(.115 if rear else .072,.159,.136 if rear else .084),
             "d6cedb",detail=42,paint=coat)
        paw(m,x,.069,z-.060,.088,.109,"eee4e7","f6e9ea")
m.joint("Head",(0,.484,-.136))
oval(m,(0,.607,-.206),(.241,.207,.196),"e1dce6",detail=64,paint=rosettes(48,4))
for s in [-1,1]:
    ears(m,s,(.153,.705,-.175),.128,.075,"857b90","d0a9bc","5f5361",False)
    eyes(m,(s*.111,.621,-.363),(s*.43,.05,-.90),.064,.058,"91c9d2",slit=.76)
    for j in range(3):
        lock(m,[(s*.159,.57+j*.030,-.276,.042,.043),(s*.204,.559+j*.032,-.258,.046,.037),
                (s*(.262-j*.009),.533+j*.047,-.222,.001,.002)],"ebdfe4" if j<2 else "bbb3c2")
    # Milk canines barely show in the cub's relaxed muzzle.
    lock(m,[(s*.048,.550,-.395,.012,.010),(s*.049,.530,-.396,.009,.007),
            (s*.046,.514,-.392,.001,.002)],"fff2d9")
cat_face(m,.082,.560,-.360,"8a6676","f7eced")
m.joint("Tail",(0,.356,.327))
path=[(0,.337,.300,.079,.076),(.056,.333,.450,.106,.107),(.131,.401,.535,.119,.117),
      (.178,.512,.555,.128,.119),(.175,.630,.543,.123,.110),(.119,.706,.495,.096,.090),
      (.049,.743,.452,.076,.071),(-.021,.730,.444,.040,.043),(-.051,.696,.447,.011,.013)]
# Interpolated axial rings keep dark banding rounded right across the brush.
from scipy.interpolate import PchipInterpolator
curve=PchipInterpolator(np.arange(len(path)),np.array(path),axis=0)
lock(m,curve(np.linspace(0,len(path)-1,66)),"d9d1de",sides=32)
for pts,normals,colors,_,_ in m.parts['Tail']['matte']:
    x,y,z=(pts+m.joints['Tail']).T
    band=.5+.5*np.cos(y*48+z*16+.65*np.sin(x*27))
    colors[:,:3]=blend(rgb("eee4e8"),rgb("6d6076"),np.clip((band-.25)*1.5,0,.92))
# The tail's guard hairs curve over successive bands in the snow-leopard plume.
for j in range(15):
    t=2.0+(j%5)*.68
    x,y,z,w,h=curve(t); angle=j*2.39996
    u=np.array([math.cos(angle),0,math.sin(angle)])
    base=np.array([x,y,z])+u*np.array([w*.84,0,h*.84])
    end=base+np.array([-.021,.085,-.006])+u*.028
    tone="c8bfca" if math.cos(y*48+z*16)<.35 else "827789"
    lock(m,[(*base,.024,.021),(*(base+(end-base)*.48),.021,.016),
            (*end,.001,.002)],tone,sides=13)
finish(m,"crownfang")
