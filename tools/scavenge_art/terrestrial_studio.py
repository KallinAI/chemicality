"""Surface brushes and small anatomical details shared by the field mammal sculpts."""
import numpy as np
from scipy.interpolate import PchipInterpolator

from field_finish import save_field_sculpt
from sculpt import Model, TAU, rgb, unit


class Studio(Model):
    def form(self, sections, color, *, paint=None, sides=40, divisions=28):
        """Smooth axial loft. Sections run nose to tail: z, height, width, depth."""
        data = np.asarray(sections)
        zs = np.linspace(data[0,0], data[-1,0], divisions)
        shape = PchipInterpolator(data[:,0], data[:,1:], axis=0)(zs)
        a = np.arange(sides)*TAU/sides
        rings = np.stack([np.column_stack((w*np.cos(a), y+h*np.sin(a), np.full(sides,z)))
                          for z,(y,w,h) in zip(zs,shape)])
        start = len(self.parts[self.group]["matte"])
        self.loft(rings, color)
        # Keep the skin triangles for conforming facial details to the skull.
        self.skin_triangles = np.concatenate([
            (pts+self.joints[self.group])[idx.reshape(-1,3)]
            for pts,_,_,_,idx in self.parts[self.group]["matte"][start:]])
        if paint:
            for p,n,c,_,_ in self.parts[self.group]["matte"][start:]:
                c[:,:3] = paint(p+self.joints[self.group], n)

    def oval(self, at, size, color, finish="matte", detail=22):
        self.orb(at, size, color, sides=detail, rings=max(8,detail//2), finish=finish)

    def stroke(self, path, color, *, finish="matte", sides=12, **kw):
        self.sweep(path, color, finish=finish, sides=sides, **kw)

    def eye(self, center, outward, width, height, iris, rim, pupil="201925"):
        """Convex iris in a dark rim. Catchlights sit on the forward-upper quadrant."""
        n=unit(outward); u=unit(np.cross((0,1,0),n)); v=unit(np.cross(n,u))
        p=np.array(center); rings=[]
        # Find the exterior along the eye normal. Even the rim sits on the
        # curved skin; the eyes do not disappear into a broad snout in profile.
        triangles = self.skin_triangles
        origin = triangles[:,0]
        e1=triangles[:,1]-origin
        e2=triangles[:,2]-origin
        h=np.cross(n,e2)
        det=np.einsum("ij,ij->i",e1,h)
        det=np.where(abs(det)<1e-12,np.inf,det)
        def surface(point):
            delta=point-origin
            a=np.einsum("ij,ij->i",delta,h)/det
            q=np.cross(delta,e1)
            b=q@n/det
            t=np.einsum("ij,ij->i",e2,q)/det
            hits=t[(a>=0)&(b>=0)&(a+b<=1)&(abs(t)<.14)]
            return point+n*(max(hits) if len(hits) else 0.0)

        for r,d in [(1,-.09),(.96,.04),(.85,.15),(.66,.26),(.46,.32),(.12,.35)]:
            ring=[]
            for a in np.arange(32)*TAU/32:
                x,y=np.cos(a),np.sin(a)
                ring.append(surface(p+u*x*width*r + v*y*height*r*(1-.18*abs(x))) + n*width*d)
            rings.append(ring)
        self.loft(rings,rim,bands=[rim,"31242c",iris,iris,pupil],finish="lens")
        self.oval(surface(p+v*.27*height+u*.18*width)+n*.36*width,(width*.15,)*3,"fff3da","lens",14)
        self.oval(surface(p-v*.25*height-u*.22*width)+n*.29*width,(width*.07,)*3,"c7d8d7","lens",12)

    def ear(self, base, tip, width, coat, lining, outward=(0,0,-1), roundness=.85):
        """Hollow pinna, outer back, folded margin and nested inner velvet."""
        p=np.array(base); q=np.array(tip); axis=unit(q-p)
        n=unit(np.array(outward)-np.dot(outward,axis)*axis)
        u=unit(np.cross(axis,n))
        outline=[]
        for a in np.arange(36)*TAU/36:
            t=(1-np.cos(a))/2
            outline.append(p+(q-p)*t+u*width*np.sin(a)*(1+(roundness-.83)*(2*t-1))*(1.28-.60*t))
        center=p+(q-p)*.45
        rings=[]
        for scale,depth in [(.04,-.55),(.75,-.42),(1,-.05),(.95,.11),(.73,.09),(.49,-.08),(.04,-.23)]:
            rings.append([center+(point-center)*scale+n*(width*depth) for point in outline])
        self.loft(rings,coat,bands=[coat,coat,coat,lining,lining,lining])

    def write(self, name):
        save_field_sculpt(self, name, signal=.78)


def blend(a,b,t):
    return a+(b-a)*np.clip(t,0,1)[:,None]
