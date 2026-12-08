"""Relief brushes following the curved ceramic faces of the kiln creatures."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from sculpt import TAU, rgb, unit


class MaskSurface:
    """Parameterize a Studio.form by longitudinal distance and angle from its crown."""
    def __init__(self, sections):
        sections=np.asarray(sections)
        self.profile=PchipInterpolator(sections[:,0],sections[:,1:],axis=0)

    def point(self,side,z,a,lift):
        y,w,h=self.profile(z)
        dy,dw,dh=self.profile.derivative()(z)
        sa,ca=np.sin(a),np.cos(a)
        normal=unit((side*h*sa,w*ca,-h*dw*sa*sa-w*ca*(dy+dh*ca)))
        return np.array([side*w*sa,y+h*ca,z])+normal*lift

    def ridge(self,m,side,path,color):
        m.stroke([(*self.point(side,z,a,h),r,r*.70) for z,a,h,r in path],color,sides=12)

    def eye(self,m,side,zc,angle,width,arc):
        # Bowed almond-shaped iris and eyelids conform to the face, down to
        # the sharply tapered tear duct and upswept corner behind the eye.
        def socket(a,size,lift):
            x,y=np.cos(a),np.sin(a)
            return self.point(side,zc+width*x*size,angle-(arc*y*(1-.26*abs(x))+.25*x)*size,lift)
        angles=np.arange(48)*TAU/48
        rings=[]
        for size,depth in [(1.12,-.003),(1.02,.010),(.89,.016),(.81,.020),
                           (.72,.022),(.55,.025),(.39,.027),(.11,.029)]:
            rings.append(np.array([socket(a,size,depth) for a in angles]))
        if side>0:
            rings=[r[::-1] for r in rings]
        m.loft(rings,"493b42",bands=["aa9076","6d5553","322d37","224053","187eae","36c4ef","202e44"],finish="lens")
        # Upper lid and bony orbit meet above the wet rim. The lower edge is
        # softer, with a small warm patch next to the mouth.
        for top,thickness,col,scale in [(1,.010,"795f55",1.02),(1,.012,"dac2a8",1.16),(-1,.007,"ad8e79",1.07)]:
            path=[]
            for a in np.linspace(.035,np.pi-.035,20):
                r=.002+thickness*np.sin(a)**.7
                path.append((*socket(top*a,scale,.011),r,r*.72))
            m.stroke(path,col,sides=10)
        p=self.point(side,zc-.011,angle-.18,.031)
        m.oval(p,(.009,.011,.009),"e6f7f5","lens",detail=14)
        p=self.point(side,zc+.013,angle+.10,.030)
        m.oval(p,(.0035,.0045,.0035),"8acfe7","lens",detail=9)


def fired_clay(points,normals):
    x,y,z=points.T
    # Cool shaded edges, streaks and warm speckling in the pale enamel.
    vein=np.sin(37*z+13*x+8*y)+.46*np.sin(61*x-14*z)
    warm=np.clip(.32+.48*normals[:,1]+.16*np.sin(18*z+16*x)+.10*np.cos(18*y),0,1)
    base=rgb("b6a299")+(rgb("decec0")-rgb("b6a299"))*warm[:,None]
    return base*(1-.14*np.exp(-np.square(vein*3)))[:,None]
