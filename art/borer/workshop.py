"""Shared metric stock, vertex finishes and engraved paint for the G12."""
from math import sin, cos, pi, tau
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent / p) for p in ('mole', 'habitat')]
import atelier
from atelier import V, X, Y, Z, BOTH, PLAN, O, frame, side, sweep
from fabricate import LETTERS
from tooling import Batch
GLYPHS = dict(LETTERS, k='0009/5602/2350')


def prepare(tier):
    # Retain the Mole's material vocabulary and local cavity bake. The distant
    # silhouette needs just one surface plus the small live lenses.
    atelier.PALETTE['Ceramic'][2].update(clay='d7561a', pearl='d9d7c9', red='cc3720',
                                        orange='fc761f', ivory='e6e3d7')
    atelier.PALETTE['Graphite'][2].update(paint='142535', ash='515d67')
    atelier.PALETTE['Steel'][2].update(bronze='ac582d', machined='c6d2d8')
    atelier.reset(tier != 'high')
    Part.far = tier == 'far'
    for group, finish in atelier.FINISH.items():
        finish.name = 'Gallery' + group


class Part(atelier.Part):
    far = False

    def end(self):
        obj = super().end()
        if self.name=='Cradle' or self.name.startswith('Rotor'):
            # The stock picks up a trace of cold regolith at running grade.
            mesh = obj.data
            paint = mesh.color_attributes.active_color.data
            for face in mesh.polygons:
                for i in face.loop_indices:
                    z = mesh.vertices[mesh.loops[i].vertex_index].co.z
                    if z>.49:
                        continue
                    dust = .58*(1.-z/.49)**2
                    r,g,b,_ = paint[i].color
                    paint[i].color = (r*(1.-dust)+.079*dust,
                                      g*(1.-dust)+.083*dust,
                                      b*(1.-dust)+.092*dust,1.)
        if not self.low or self.name in ('Pilot','Work'):
            return obj
        # Match the existing plant_surface.gdshader contract on the cheaper
        # kits. The two finish coefficients replace texture coordinates and
        # sRGB pigment travels in COLOR_0, all on a single opaque surface.
        mesh = obj.data
        attr = mesh.color_attributes.active_color
        color = [0.]*(len(attr.data)*4)
        attr.data.foreach_get('color_srgb',color)
        attr.data.foreach_set('color',color)
        uv = []
        for polygon in mesh.polygons:
            finish = mesh.materials[polygon.material_index]
            # glTF export flips V about 1.
            uv.extend([finish.metallic, 1.-finish.roughness]*polygon.loop_total)
        mesh.uv_layers.active.data.foreach_set('uv', uv)
        mesh.materials.clear()
        mesh.materials.append(atelier.FINISH['Graphite'])
        mesh.update()
        return obj

    def box(self,p,size,m,a=0,r=0,f=PLAN):
        if self.low and a < (.106 if self.far else .03):
            a = 0
        super().box(p,size,m,a,r,f)

    def turn(self,p,axis,profile,m,n=24,smooth=True,caps=True):
        if self.low:
            n = max(6, (n//8)*2) if self.far else max(6, n//2)
        return Batch.turn(self,p,axis,profile,m,n,smooth,caps)

    def stripe(self,p,f,amount,pitch,wide,height,color='seal'):
        b = self.target()
        for i in range(amount):
            q = V(p)+f[0]*(i-(amount-1)*.5)*pitch
            off = b.add([q+f[0]*(x*wide)+f[1]*(y*height)
                         for x,y in [(-.9,-.5),(.1,-.5),(.9,.5),(-.1,.5)]])
            b.face(range(off,off+4),color)

    def label(self, p, f, text, height, color, weight=.13, gap=.235):
        """Project the same nine-unit stroke drawings as the habitat plates."""
        u, v, normal = f
        pitch = height*(.67 + gap)
        start = V(p) - u*((pitch*len(text) - gap*height)*.5)
        b = self.target()
        for i, letter in enumerate(text):
            if letter == ' ':
                continue
            for stroke in GLYPHS[letter].split('/'):
                points = [start + u*(i*pitch + int(x)*height*.67/6)
                          + v*((int(y)/9 - .5)*height)
                          for x, y in zip(stroke[::2], stroke[1::2])]
                for a, c in zip(points, points[1:]):
                    path = (c-a).normalized()*height*weight
                    h = normal.cross(path)*.5
                    pad = path*.21
                    offset = b.add([a-pad-h, c+pad-h, c+pad+h, a-pad+h])
                    b.face(range(offset, offset+4), color)

    def studs(self, p, f, w, h, r=.022):
        if self.low:
            return
        u, v, n = f
        for x in BOTH:
            for y in BOTH:
                self.lug(p + u*(x*w*.5) + v*(y*h*.5), n, r)

    def panel(self, p, f, w, h, color='ivory', radius=.077):
        """Folded access skin over a narrow insulating gasket."""
        self.box(p, (w, h, .049), 'seal', radius, .008, f)
        self.box(p + f[2]*.031, (w-.033, h-.033, .045), color, radius*.92, .012, f)
        self.studs(p + f[2]*.054, f, w-.166, h-.166)
        return p + f[2]*.057


def face(s):
    """View one bank from the outside. The other bank is clocked 180°."""
    return frame(X*s, Z)


def radial(theta):
    return X*cos(theta) + Y*sin(theta)
