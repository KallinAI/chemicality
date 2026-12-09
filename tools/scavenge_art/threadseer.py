"""Threadseer, a rose-crystal mantis with folded leaf wings and serrated sickle forelegs."""
import math
import numpy as np
from sculpt import TAU, rgb, unit
from terrestrial_studio import Studio
from opal import play_of_color
from woodland_shapes import eyes

m=Studio()
dark,plum,light="65516f","a282bb","e3b9db"


def limb(path, color=plum):
    m.stroke(path,color,sides=10,finish="lens")


def wing_point(s,t,f):
    width=.092*math.sin(t*math.pi)**.78
    return np.array([s*(.084+.025*t+f*width),.411-.119*t+.037*math.sin(math.pi*t)-.033*f,
                     -.006+.428*t])


# Four narrow abdominal plates taper into the pointed rear segment.
m.stroke([(0,.356,-.044,.047,.051),(0,.348,.025,.073,.073),(0,.332,.116,.084,.071),
          (0,.306,.216,.074,.057),(0,.280,.299,.053,.043),(0,.264,.365,.014,.019)],plum,
         sides=18,bands=["ac8db6","ae92bb","a084ad","b79dbf","967aa5"])
m.stroke([(0,.355,.013,.053,.053),(0,.403,-.041,.046,.042),
          (0,.463,-.083,.038,.038),(0,.520,-.110,.047,.040)],"c79cc8",sides=16)
# The ridges on the pronotum and the overlapping abdominal terga remain visible
# through the open space between its wing covers.
for j in range(5):
    z=.044+j*.055;y=.372-j*.016
    m.oval((0,y,z),(.068-j*.006,.027,.047),"b099bb","lens",14)
for s,side in [(-1,"L"),(1,"R")]:
    m.group="Body"
    limb([(s*.037,.352,.021,.006,.006),(s*.036,.412,-.033,.007,.007),
          (s*.025,.500,-.095,.003,.004)],"dfc2d4")
    for j,z in enumerate([.015,.164]):
        x=s*.054
        m.joint("Leg"+side+str(j),(x,.349,z))
        knee=(s*(.173+.028*j),.292+.015*j,z+.079)
        ankle=(s*(.208+.088*j),.037,z+.176*j-.068)
        limb([(x,.354,z,.030,.025),(*knee,.031,.026),(*ankle,.010,.009),
              (ankle[0]+s*.039,.012,ankle[2]-.042,.007,.005),
              (ankle[0]+s*.060,.010,ankle[2]-.076,.001,.002)],"ad8fb7")
        m.oval(knee,(.029,.029,.027),"c99fc7","lens",15)
    m.joint("Wing"+side,(s*.068,.408,.004))
    rings=[]
    for t in np.linspace(.006,.996,25):
        ring=[]
        for a in np.arange(16)*TAU/16:
            f=math.cos(a);thickness=.008*math.sin(a)*math.sin(t*math.pi)
            ring.append(wing_point(s,t,f)+[0,thickness,0])
        rings.append(ring if s>0 else ring[::-1])
    m.loft(rings,"baa4c6",finish="lens")
    for pts,n,c,_,_ in m.parts[m.group]["lens"]:
        p=pts+m.joints[m.group]
        c[:,:3]=play_of_color(p[:,2]*3,p[:,0]*5,5)*.88
    for j in [-1,0,1]:
        limb([(*(wing_point(s,t,j*.86)+[0,.006,0]),.0024,.0024) for t in np.linspace(.04,.96,17)],"eed8d8")
    for t in [.27,.45,.63,.77]:
        for k in [-1,1]:
            limb([(*(wing_point(s,t+f*.12,k*f*.87)+[0,.007,0]),.0016,.0016)
                  for f in np.linspace(0,1,8)],"e6c9d5")
    m.joint("Claw"+side,(s*.043,.464,-.098))
    # Upper arm bends forwards, the swollen femur folds up, and the tibial
    # blade points down. Each tooth is visible along its inner cutting edge.
    limb([(s*.040,.459,-.096,.021,.024),(s*.094,.361,-.159,.025,.034),
          (s*.130,.331,-.180,.021,.027),(s*.163,.387,-.231,.042,.031),
          (s*.201,.444,-.277,.035,.026),(s*.214,.472,-.302,.018,.018)],"b699c5")
    limb([(s*.208,.460,-.293,.022,.023),(s*.222,.438,-.319,.029,.026),
          (s*.228,.365,-.354,.020,.018),(s*.218,.294,-.364,.011,.012),
          (s*.197,.251,-.349,.002,.003)],"d1afd5")
    for k in range(5):
        t=k/5;x=s*(.217+.010*math.sin(t*math.pi))
        limb([(x,.439-.145*t,-.313-.044*t,.007,.005),
              (x-s*.008,.420-.13*t,-.288-.041*t,.001,.002)],"edd0e1")

m.joint("Head",(0,.509,-.109))
m.form([(-.220,.535,.022,.031),(-.199,.552,.071,.060),(-.163,.558,.111,.071),
        (-.116,.556,.100,.061),(-.082,.535,.047,.040)],"c7a2c5")
for s in [-1,1]:
    m.eye((s*.086,.566,-.175),(s*.81,.08,-.58),.041,.044,"cdaacb","8f739f","785985")
    for j in range(3):
        xx=s*(.013+j*.025)
        limb([(xx,.610-j*.010,-.185,.012,.013),(xx+s*.011,.626-j*.007,-.163,.016,.012),
              (xx+s*.024,.614-j*.010,-.115,.011,.010),(xx+s*.020,.599,-.092,.002,.002)],"d9b8d5")
    limb([(s*.053,.607,-.120,.008,.008),(s*.075,.637,-.146,.006,.006),
          (s*.130,.672,-.196,.004,.004),(s*.202,.701,-.280,.002,.002),
          (s*.256,.715,-.369,.0008,.0008)],"dbc0d6")
    limb([(s*.020,.528,-.204,.011,.008),(s*.030,.499,-.214,.009,.007),
          (s*.016,.490,-.221,.002,.002)],"987c9b")
m.write("threadseer")
