"""Echohare's pale winter coat, crystal pinnae, rose haunch seals and curled tail."""
import math
import numpy as np
from sculpt import Model, TAU, rgb
from field_finish import shade_recesses

hare=Model()
CREAM, PEARL, SHADE, PINK = "eee2df","d7bfd5","aa87ae","dda0d6"


def oval(p,r,color,finish="matte"):
    hare.orb(p,r,color,finish=finish,sides=32,rings=20)


def tuft(path,color):
    hare.sweep(path,color,sides=15)


# A seated hare has a high rump and narrow waist above powerful folded heels.
hare.sweep([(0,.374,-.195,.122,.159),(0,.379,-.098,.170,.221),
            (0,.366,.042,.190,.211),(0,.310,.217,.212,.199),
            (0,.280,.303,.142,.149),(0,.306,.347,.063,.083)],PEARL,sides=32)
oval((0,.405,-.146),(.168,.173,.166),CREAM)
for s in [-1,1]:
    hare.joint("Leg%s1"%("L" if s<0 else "R"),(s*.131,.283,.17))
    oval((s*.161,.237,.175),(.133,.192,.161),"ccb4cd")
    oval((s*.175,.080,.139),(.111,.070,.168),PEARL)
    oval((s*.174,.041,.034),(.095,.037,.113),CREAM)
    for toe in [-1,0,1]:
        oval((s*.175+toe*.041,.036,-.040+abs(toe)*.013),(.028,.027,.046),CREAM)
    # Soft-edged mineral seals follow the haunch instead of flat medallions.
    for points,_,colors,_,_ in hare.parts[hare.group]["matte"]:
        x,y,z=(points+hare.joints[hare.group]).T
        dist=np.hypot((y-.242)/.070,(z-.180)/.068)
        ring=np.exp(-((dist-1)/.18)**2)*np.clip((s*x-.232)*38,0,1)
        colors[:,:3]+=(rgb("a16ba9")-colors[:,:3])*ring[:,None]
    hare.joint("Leg%s0"%("L" if s<0 else "R"),(s*.092,.380,-.159))
    tuft([(s*.108,.391,-.144,.068,.065),(s*.112,.282,-.154,.063,.061),
          (s*.101,.166,-.154,.048,.044),(s*.098,.077,-.181,.047,.044)],CREAM)
    oval((s*.101,.052,-.212),(.060,.042,.076),CREAM)
    for toe in [-1,0,1]:
        oval((s*.10+toe*.024,.032,-.265+.007*abs(toe)),(.019,.023,.032),"e5d1d8")

hare.group="Body"
# Pointed overlapping down forms the scalloped chest bib around the neck.
for j in range(13):
    a=j*TAU/13
    dx,dz=math.cos(a),math.sin(a)
    tuft([(.111*dx,.490,-.143+.099*dz,.051,.049),
          (.146*dx,.451,-.143+.124*dz,.067,.059),
          (.154*dx,.410,-.143+.142*dz,.044,.042),
          (.173*dx,.364+.018*math.cos(a*3),-.143+.141*dz,.003,.004)],
         "eedde0" if j%3 else "dbc7d6")
hare.joint("Tail",(0,.291,.295))
tuft([(0,.296,.276,.061,.060),(.019,.287,.341,.087,.082),(.061,.306,.392,.078,.077),
      (.084,.362,.395,.068,.069),(.075,.396,.365,.042,.044),(.040,.389,.340,.008,.009)],"e1c8df")

hare.joint("Head",(0,.469,-.152))
oval((0,.567,-.175),(.179,.158,.152),CREAM)
for s in [-1,1]:
    for j in range(2):
        tuft([(s*.107,.533+j*.044,-.193,.045,.053),(s*.161,.529+j*.042,-.164,.052,.046),
              (s*.201,.527+j*.054,-.145,.024,.027),(s*.223,.516+j*.065,-.132,.003,.004)],CREAM)
    # An almond rim, smoked violet iris, black pupil and two glints.
    oval((s*.095,.598,-.284),(.057,.068,.043),"765977")
    oval((s*.095,.600,-.300),(.049,.061,.037),"3e2840","lens")
    oval((s*.098,.596,-.323),(.036,.045,.021),"98659d","lens")
    oval((s*.100,.606,-.335),(.028,.035,.014),"302336","lens")
    oval((s*.091,.622,-.346),(.011,.012,.005),"fff5ea","signal")
    oval((s*.112,.586,-.339),(.005,.004,.002),"d4a6d1","lens")
    oval((s*.030,.527,-.303),(.046,.041,.038),CREAM)
    hare.sweep([(0,.526,-.335,.003,.003),(s*.018,.509,-.336,.004,.003),
                (s*.038,.513,-.333,.003,.002)],"805b70",sides=10)
    for j in range(2):
        hare.sweep([(s*.049,.528-j*.008,-.334,.0016,.0016),(s*.107,.535-j*.013,-.337,.0015,.0015),
                    (s*.177,.542-j*.022,-.325,.0005,.0005)],"b898b0",sides=7)
hare.sweep([(0,.525,-.333,.003,.004),(0,.538,-.333,.017,.011),
            (0,.543,-.330,.018,.010),(0,.547,-.327,.009,.006)],"856278",finish="lens",sides=16)

for s in [-1,1]:
    # Cupped ear rising to a sharp mineral tip, with pale guard fur on its back.
    hare.joint("Ear%s"%("L" if s<0 else "R"),(s*.088,.67,-.145))
    heights=[0,.095,.199,.316,.419,.489,.527]
    widths=[.036,.082,.100,.091,.063,.030,.0015]
    depths=[.037,.048,.047,.035,.025,.013,.0015]
    def center(y):
        return (s*(.087+.30*y),.664+y,-.151+.090*y+.19*y*y)
    rings=[]
    for y,w,d in zip(heights,widths,depths):
        cx,cy,cz=center(y)
        rings.append([(cx+w*math.cos(a),cy,cz-d*math.sin(a)) for a in np.arange(32)*TAU/32])
    hare.loft(rings,"cfb4d2")
    # Each wall of the crystal well has a narrow dark bezel and a bright
    # highlight along the edge. Alternating facets meet on the central ridge.
    crystal_rows=[(.046,.005),(.123,.048),(.217,.067),(.299,.064),(.398,.042),(.479,.007)]
    gem=[]
    for y,w in crystal_rows:
        cx,cy,cz=center(y)
        d=np.interp(y,heights,depths)
        for u in [-1,-.76,0,.76,1]:
            offset=-d*math.sqrt(max(.15,1-(u*w/np.interp(y,heights,widths))**2))
            gem.append((cx+u*w,cy,cz+offset-.003-(1-abs(u))*.015))
    facets=[]
    for row in range(len(crystal_rows)-1):
        for col in range(4):
            a=row*5+col;b=a+1;c=a+5
            facets.extend([(a,c,b),(c,c+1,b)])
    hare.surface(gem,facets,"d394d0",finish="lens",flat=True)
    _,_,colors,_,_=hare.parts[hare.group]["lens"][-1]
    palette=["8b679e","c486be","e7aadd","e2c2ef","edafdc","dab3e9","b983bd","825d95"]
    for i in range(len(facets)):
        colors[i*3:i*3+3,:3]=rgb(palette[(i+(i//8)%2)%8])
    for u in [-1,1]:
        path=[]
        for y,w in crystal_rows:
            cx,cy,cz=center(y)
            d=np.interp(y,heights,depths)
            rim=cz-d*math.sqrt(max(.15,1-(w/np.interp(y,heights,widths))**2))-.002
            path.append((cx+u*w,cy,rim,.003,.003))
        hare.sweep(path,"ead4eb",sides=9)
for finishes in hare.parts.values():
    for finish,pieces in finishes.items():
        for _,_,_,uv,_ in pieces:
            uv[:,0]={"matte":.125,"lens":.5,"signal":.875}[finish]
            if finish=="signal":
                uv[:,1]=.48
shade_recesses(hare)
hare.save("wild-echohare", joint_parents={"EarL": "Head", "EarR": "Head"})
