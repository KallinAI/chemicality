"""Arcantler's compact foxlike stance, paired crescent antlers and ivory throat mane."""
import math
from terrestrial_studio import Studio
from woodland_shapes import cat_face, paw, finish
from veined_scutes import scute

m=Studio()
fur,cream,slate,pale,gold="776469","f3d8ae","47465f","a39aaf","d8a666"
m.form([(-.245,.375,.105,.118),(-.164,.377,.149,.146),(.050,.337,.134,.109),
        (.204,.348,.160,.157),(.295,.340,.139,.122),(.354,.351,.055,.069)],fur)
for s,side in [(-1,"L"),(1,"R")]:
    for rear,z in enumerate([-.147,.207]):
        x=s*.108
        m.joint("Leg"+side+str(rear),(x,.334,z))
        m.stroke([(x,.366,z,.073,.089),(x+s*.021,.267,z-.031*rear,.078,.085),
                  (x+s*.023,.197,z-.052*rear,.05,.057),
                  (x+s*.034,.122,z+.045*rear,.035,.046),(x+s*.034,.062,z-.005,.043,.047)],fur)
        for j in range(2):
            scute(m,(x+s*.038,.317-.081*j,z+.019),
                  (x+s*.066,.207-.068*j,z-.035),.052-.009*j,(s*.81,.20,-.44),
                  slate,pale,gold,seed=j+rear,depth=.25)
        paw(m,x+s*.034,.052,z-.039,.059,.076,"a89a8e","e4c9a6")
    m.group="Body"
    for j in range(5):
        z=-.183+j*.094
        for row in range(2):
            x=s*(.046+row*.066)
            y=.463+.014*math.cos(z*22)-.035*row
            scute(m,(x,y,z),(x+s*.028,y-.037-.023*row,z+.132),
                  .057,(s*(.38+.38*row),.82,.19),slate,pale,gold,seed=j+row)
m.joint("Tail",(0,.359,.290))
m.stroke([(0,.362,.269,.074,.068),(.016,.360,.354,.088,.076),(.037,.327,.425,.089,.072),
          (.061,.318,.494,.064,.059),(.081,.339,.547,.047,.042),(.098,.381,.593,.005,.005)],
         "ae9583",bands=["8d7778","b09b8c","c8b099","dfc9ae",cream])
for j in range(9):
    a=j*math.tau/9
    x=.117*math.sin(a);z=.102*math.cos(a)
    m.group="Body"
    m.stroke([(x*.81,.496,-.207+z,.052,.048),(x,.439,-.208+z,.057,.051),
              (x*1.10,.351-.043*max(0,-math.cos(a)),-.197+z,.005,.005)],cream)
m.joint("Head",(0,.460,-.196))
m.form([(-.452,.478,.023,.023),(-.423,.477,.064,.045),(-.375,.501,.097,.067),
        (-.307,.544,.134,.119),(-.217,.545,.141,.122),(-.152,.523,.068,.075)],"a99b92")
for s in [-1,1]:
    m.eye((s*.104,.547,-.346),(s*.70,.18,-.69),.048,.034,"12b4d0","8e6d50")
    m.ear((s*.10,.594,-.203),(s*.230,.707,-.130),.051,"756574","c7a994",outward=(s*.25,.2,-1))
    for j in range(3):
        scute(m,(s*(.034+.033*j),.639-.023*j,-.241),(s*(.057+.038*j),.570-.018*j,-.381+.031*j),
              .049,(s*.5,.80,-.43),slate,pale,gold,seed=j)
    scute(m,(s*.135,.580,-.247),(s*.170,.522,-.142),.043,(s,.32,-.4),
          slate,pale,gold,seed=4)
    scute(m,(s*.039,.579,-.369),(s*.125,.586,-.328),.027,(s*.4,.6,-1),
          slate,"b6b0b6",gold,seed=2)
    # A warm elliptical horn curls back, then hooks forward at its gilded point.
    m.stroke([(s*.085,.619,-.201,.040,.047),(s*.110,.684,-.185,.044,.048),
              (s*.143,.735,-.135,.042,.043),(s*.163,.786,-.106,.033,.034),
              (s*.165,.824,-.117,.025,.029),(s*.154,.848,-.150,.017,.019),
              (s*.142,.848,-.174,.003,.004)],"b48557",finish="alloy",sides=14,
             bands=["6a5355","bc9565","c4a273","a68059","d2ac76","e3c391"])
    m.stroke([(s*.132,.726,-.151,.029,.026),(s*.140,.764,-.178,.020,.020),
              (s*.138,.788,-.197,.004,.004)],"c09568",finish="alloy")
cat_face(m,.065,.474,-.425,"534650","eed3b1")
finish(m,"arcantler")
