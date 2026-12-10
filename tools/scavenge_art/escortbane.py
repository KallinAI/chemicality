"""A needle-billed heron with a mane of trailing plum streamers and long wading toes."""
import math
import numpy as np
from faceted_scutes import PlateStudio
from woodland_shapes import finish

m=PlateStudio()
ivory=("756472","b3a0af","eee0d1","c2aab8")
violet=("302c50","56507d","9a8eac","8b7398")
lilac=("59435e","806583","cdb4c6","b296ab")
m.form([(-.205,.591,.063,.081),(-.124,.574,.112,.128),(.021,.538,.139,.151),
        (.166,.511,.113,.106),(.310,.483,.049,.048)],"aba0af")
for k in range(11):
    a=k*math.tau/11
    n=np.array([math.sin(a),.25,math.cos(a)])
    p=np.array([.10*n[0],.597,.016+.12*n[2]])
    m.scute(p,p+[.045*n[0],-.177,.107+.054*n[2]],.042,.017,n,ivory,finish="matte")
m.stroke([(0,.549,-.132,.090,.084),(0,.631,-.204,.073,.070),
          (0,.712,-.243,.054,.051),(0,.792,-.219,.043,.044),
          (0,.849,-.190,.054,.045)],"d5c5c9",sides=22)
for s in [-1,1]:
    for j in range(4):
        p=np.array([s*(.021+j*.009),.700-j*.019,-.246+j*.005])
        m.scute(p,p+[s*.025,-.168,.020+j*.014],.023,.012,(s*.68,.14,-.66),ivory,finish="matte")
for s,side in [(-1,"L"),(1,"R")]:
    x=s*.069;z=.083+.030*s
    m.joint("Leg"+side+"0",(x,.447,z))
    m.stroke([(x,.468,z,.040,.044),(x+s*.009,.346,z+.045,.022,.025),
              (x+s*.011,.272,z+.087,.010,.013),(x+s*.009,.259,z+.088,.014,.016),
              (x+s*.018,.065,z-.011,.009,.010),(x+s*.015,.047,z-.031,.014,.014)],
             "6c5b72",sides=12,bands=["9b8496","72647b","8e7383","5d5165","967e8c"])
    for j in [-1,0,1,2]:
        xx=x+s*.015;dx=.042*j if j!=2 else -.018*s; reach=-.125 if j!=2 else .087
        m.stroke([(xx,.049,z-.027,.011,.011),(xx+dx*.42,.026,z+reach*.39,.009,.009),
                  (xx+dx*.86,.022,z+reach*.83,.006,.006),(xx+dx,.008,z+reach,.0015,.002)],
                 "806c80",sides=8)
    m.joint("Wing"+side,(s*.100,.581,-.022))
    for row,(count,length) in enumerate([(6,.57),(6,.413),(5,.261),(4,.131)]):
        for j in range(count):
            u=j/(count-1)
            p=np.array([s*(.108+.013*row+.019*math.sin(math.pi*u)),.587-.019*u+.012*row,-.098+.226*u])
            q=p+[s*(.051+.029*u),-length*(.43+.26*u),length*(.83+.12*u)]
            m.scute(p,q,.047+.003*row,.019,(s,.36,.16),[violet,lilac,ivory,ivory][row],sweep=.012*s,finish="matte")
m.joint("Tail",(0,.477,.208))
for j in [-2,-1,0,1,2]:
    m.scute((j*.018,.484,.202),(j*.043,.266+.015*abs(j),.637-.045*abs(j)),
            .029,.011,(0,1,.35),violet,finish="matte")
m.joint("Head",(0,.814,-.192))
m.form([(-.349,.848,.028,.025),(-.299,.858,.065,.047),(-.231,.867,.090,.063),
        (-.149,.866,.076,.050),(-.098,.842,.041,.033)],"baadb9")
for s in [-1,1]:
    m.eye((s*.062,.869,-.271),(s*.73,.10,-.68),.032,.021,"da428f","533d53")
    for j in range(3):
        p=np.array([s*(.037+j*.014),.881-.018*j,-.248+j*.009])
        m.scute(p,p+[s*.044,.019-.005*j,.115+.025*j],.029,.012,(s,.36,-.23),ivory,finish="matte")
    for j in range(4):
        p=np.array([s*(.025+j*.014),.907-.015*j,-.201+.018*j])
        m.stroke([(*p,.023,.012),(*(p+[s*.016,.029,.089]),.027,.013),
                  (*(p+[s*.043,.048-.013*j,.190]),.017,.011),
                  (*(p+[s*.071,.026-.021*j,.276]),.010,.008),
                  (*(p+[s*.086,-.031-.027*j,.329-.013*j]),.003,.003),
                  (*(p+[s*.082,-.073-.025*j,.307-.013*j]),.001,.001)],"b44e9d",sides=10,
                 bands=["764875","aa428f","c354ac","ac4d9a","d08bbb"])
m.stroke([(0,.847,-.319,.036,.019),(0,.845,-.365,.032,.017),(0,.839,-.446,.020,.011),
          (0,.826,-.578,.002,.002)],"947a71",bands=["54444e","937b75","d3ad84"],sides=12)
finish(m,"escortbane")
