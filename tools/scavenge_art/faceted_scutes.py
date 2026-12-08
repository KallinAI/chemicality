"""Convex folded scutes, pigment seams and set eyes for the transition-metal creatures."""
import numpy as np
from sculpt import TAU, rgb, unit
from terrestrial_studio import Studio


def muzzle_paint(low, high, chin, nose_z, jaw_y):
    """Cross-grain marks on the hide give way to the light keratin beak and chin."""
    low, high, chin = map(rgb, (low, high, chin))
    def shade(points, normals):
        x,y,z = points.T
        stripe = .5+.28*np.cos(44*z+21*y+5*abs(normals[:,0]))
        base = low+(high-low)*stripe[:,None]
        muzzle = np.clip((nose_z-z)*13+(jaw_y-y)*6,0,1)
        return base+(chin-base)*muzzle[:,None]
    return shade


class PlateStudio(Studio):
    def form(self, sections, color, **kwargs):
        super().form(sections, color, **kwargs)
        self.core_group = self.group

    def clearance(self, points, normal):
        """Seat a plate on the curved underlying skin, preserving the thickness of its keel."""
        if getattr(self, "core_group", None) != self.group:
            return np.zeros(len(points))
        tri = self.skin_triangles
        origin = tri[:,0]
        e1, e2 = tri[:,1]-origin, tri[:,2]-origin
        h = np.cross(normal,e2)
        det = np.einsum("ij,ij->i",e1,h)
        det = np.where(abs(det)<1e-10,np.inf,det)
        heights = []
        for point in points:
            delta = point-origin
            a = np.einsum("ij,ij->i",delta,h)/det
            q = np.cross(delta,e1)
            b = (q@normal)/det
            t = np.einsum("ij,ij->i",e2,q)/det
            hits = t[(a>=0)&(b>=0)&(a+b<=1)&(t<.19)&(t>-.025)]
            heights.append(max(0, max(hits)+.002) if len(hits) else 0)
        return np.array(heights)

    def scute(self, root, tip, width, rise, outward, colors, *, finish="alloy", sweep=0):
        """Loft a closed asymmetric keel with a rolled base and a thin contrasting bevel."""
        root, tip = np.asarray(root), np.asarray(tip)
        spine = unit(tip - root)
        normal = unit(outward - spine * np.dot(outward, spine))
        across = np.cross(normal, spine)
        section = [(1,0),(.81,.46),(.35,.78),(.07,1),(-.32,.72),
                   (-.83,.33),(-1,0),(-.76,-.30),(-.15,-.45),(.68,-.34)]
        levels = [(0,.30,.20),(.16,.78,.73),(.36,1,1),(.60,.83,.86),
                  (.80,.53,.59),(.94,.19,.25),(1,.012,.035)]
        rings = []
        for u,w,h in levels:
            p = root + (tip-root)*u + across*sweep*np.sin(u*np.pi) + normal*rise*.40*np.sin(u*np.pi)
            rings.append([p+across*x*width*w+normal*y*rise*h for x,y in section])
        direction = unit(outward)
        seated = []
        for ring, (u,w,h) in zip(rings, levels):
            datum = np.asarray(ring)-np.array([y for _,y in section])[:,None]*normal*rise*h
            seated.append(self.clearance(datum,direction))
        parts = self.parts[self.group][finish]
        start = len(parts)
        self.loft(rings, colors[1], finish)
        low, mid, light, rim = map(rgb, colors)
        for vertices, _, pigment, _, _ in parts[start:]:
            points = vertices+self.joints[self.group]-root
            u = np.clip(points@spine/np.linalg.norm(tip-root),0,1)
            w = np.interp(u, [x[0] for x in levels], [x[1] for x in levels])
            x = (points@across-sweep*np.sin(u*np.pi))/(w*width)
            z = points@normal/rise
            broad = np.clip(.20+.52*z+.05*np.cos(32*u+4*x),0,1)[:,None]
            color = low+(mid-low)*broad
            gleam = np.clip(.50*z+.10*x+.20*(x>0)-.15,0,.83)[:,None]
            color += (light-color)*gleam
            edge = np.clip((abs(x)-.78)*3+.23*u,0,.84)
            # A hand-painted vein climbs one shoulder of the facet, then forks
            # across the tip. Its path is fixed in the plate's own coordinates.
            seam = np.clip(1-abs(x-(u*1.50-.83))*3.0,0,1)
            shoulder = np.clip((u-.55)*2.1,0,.88)
            edge = np.maximum(edge, seam*(.23+.65*u))
            edge = np.maximum(edge, shoulder*np.clip((x+.32)*1.4,0,1))
            edge = np.maximum(edge, np.clip((u-.82)*4.1,0,.86))
            pigment[:,:3] = color + (rim-color)*edge[:,None]
        # Re-loft to accumulate normals from the conformed polygon faces.
        painted = [piece[2] for piece in parts[start:]]
        del parts[start:]
        self.loft([np.asarray(r)+direction*d[:,None] for r,d in zip(rings,seated)], colors[1], finish)
        for piece, color in zip(parts[start:],painted):
            piece[2][:] = color

    def ink(self, path, normal, color, finish="matte"):
        """Follow a skin contour with a tapered mouth fold, nostril or lid."""
        n = unit(normal)
        p = np.array([v[:3] for v in path])
        p += n*self.clearance(p,n)[:,None]
        self.stroke([(*point, row[3], row[3]) for point,row in zip(p,path)],color,finish=finish)

    def iris(self, center, outward, width, height, *, pupil=True):
        """Dished bronze-black socket, glass turquoise iris and raised white glint."""
        p = np.array(center)
        n = unit(outward)
        u = unit(np.cross((0,1,0),n))
        v = np.cross(n,u)
        p = p + n*self.clearance([p],n)[0]
        rings = []
        for r,d in [(1.10,-.20),(1.0,.03),(.87,.08),(.77,.12),(.62,.21),(.44,.28),(.11,.33),(.015,.34)]:
            rings.append([p+u*np.cos(a)*r*width+v*np.sin(a)*r*height+n*width*d
                          for a in np.arange(24)*TAU/24])
        colors = ["424451","b68a56","152638","07546c","0cabc3",
                  "065671" if pupil else "45dded","08283c" if pupil else "66ebf0"]
        self.loft(rings, colors[0], "lens", bands=colors)
        self.oval(p+n*width*.34+u*width*.19+v*height*.27,(width*.14,)*3,"dbffff","signal",14)
