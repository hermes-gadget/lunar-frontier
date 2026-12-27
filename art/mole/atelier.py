"""Metric drawings for the Mole. Blender +Y is the direction of travel."""
from math import sin, cos, pi, tau
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from pathlib import Path
import bpy
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent/'lander'))
from tooling import Batch, frame, side, X, Y, Z, FRONT, INSIDE, PLAN, materials, mat, rgba

DEST = HERE.parents[1]/'assets/mole'
BOTH = (-1, 1)
O = V((0., 0., 0.))
PALETTE = {
    'Ceramic': (.18, .37, {'ivory':'e9e5d7','bone':'fff8e8','mist':'adbfc5','orange':'fc6618',
                          'amber':'ff992d','rust':'bc4521','hazard':'ffb934','teal':'238b8f'}),
    'Steel': (.64, .36, {'copper':'e2874c','brass':'efae57','alloy':'a3b4be','silver':'e0e6e7',
                         'blue':'758ea4','armor':'606f82','titanium':'788090','tip':'fff8e3'}),
    'Graphite': (.27, .55, {'seal':'151d24','black':'0d1219','ink':'303e4b','grid':'475965',
                            'carbon':'24313a','rubber':'1d232a'}),
    'Light': (.06, .25, {'lamp':'dbf4ff','pilot':'62f6dd'}),
}
TINT = {}
GROUP = {}
FINISH = {}


def reset(low):
    """Clear staging data only. Leave reusable tooling and finish maps intact."""
    import tooling
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    tooling.groups.clear()
    materials.clear()
    FINISH.clear()
    Part.low = low
    for group, (metal, rough, names) in PALETTE.items():
        for name, tone in names.items():
            mat(name, tone, metal, rough, repeat=.92)
            TINT[name] = rgba(tone)
            GROUP[name] = group
        finish = bpy.data.materials.new('Mole'+group)
        finish.use_nodes = True
        finish.use_backface_culling = True
        finish.metallic, finish.roughness = metal, rough
        tree = finish.node_tree
        shader = tree.nodes.get('Principled BSDF')
        shader.inputs['Metallic'].default_value = metal
        shader.inputs['Roughness'].default_value = rough
        color = tree.nodes.new('ShaderNodeVertexColor')
        color.layer_name = 'Coat'
        color.location = (-590, 240)
        tree.links.new(color.outputs['Color'],shader.inputs['Base Color'])
        if group=='Light':
            shader.inputs['Emission Color'].default_value = (.62,.89,1.,1.)
            shader.inputs['Emission Strength'].default_value = 1.6
        FINISH[group] = finish


def cavity(mesh):
    """Short, local occlusion rays on the authoring mesh. Dynamic parts
    have separate occlusion fields so they cast no permanent shadow on a neighbour."""
    tree = BVHTree.FromPolygons([v.co for v in mesh.vertices],
                               [p.vertices[:] for p in mesh.polygons])
    values = []
    for point in mesh.vertices:
        n = point.normal
        u = n.cross(Z if abs(n.z)<.92 else X).normalized()
        v = n.cross(u)
        start = point.co + n*.003
        value = 1.
        for t in (u, -u, v, -v):
            distance = tree.ray_cast(start, n*.47+t*.88, .24)[3]
            if distance is not None:
                value -= .158*(1.-distance/.24)
        values.append(value)
    return values


def consolidate(obj):
    """Retain four PBR responses at most per independently moving part."""
    mesh = obj.data
    names = [m.name.partition('_')[2] for m in mesh.materials]
    kinds = list(dict.fromkeys(GROUP[k] for k in names))
    dim = cavity(mesh)
    layers = mesh.color_attributes.new(name='Coat', type='BYTE_COLOR', domain='CORNER')
    mesh.color_attributes.active_color = layers
    rgb = []
    indices = []
    for poly in mesh.polygons:
        name = names[poly.material_index]
        kind = GROUP[name]
        r,g,b,_ = TINT[name]
        indices.append(kinds.index(kind))
        # Modest grain changes on the cast sides, brighter exposed chamfers.
        wear = 1.04 if kind=='Steel' and poly.area<.003 else 1.
        for vert in poly.vertices:
            a = 1. if kind=='Light' else dim[vert]*wear
            rgb.extend((r*a,g*a,b*a,1.))
    layers.data.foreach_set('color',rgb)
    mesh.materials.clear()
    for k in kinds:mesh.materials.append(FINISH[k])
    mesh.polygons.foreach_set('material_index',indices)
    mesh.update()


class Part(Batch):
    """The low drawing omits minor fasteners and keeps the same mechanism axes."""
    low = False

    def __init__(self, name, mount=O):
        super().__init__(name)
        self.mount = V(mount)

    def end(self):
        obj = self.finish()
        obj.location = self.mount
        consolidate(obj)
        return obj

    def target(self,r=0):
        return super().target(0 if self.low else r)

    def turn(self,p,axis,profile,m,n=24,smooth=True,caps=True):
        count = max(6, (n//4)*2) if self.low else n
        return super().turn(p,axis,profile,m,count,smooth,caps)

    def pipe(self,path,r,m,round=.06,n=10):
        super().pipe(path,r,m,round,6 if self.low else n)

    def lug(self, p, axis, r=.026, recess=False):
        if self.low:
            self.shaft(p,p+axis*r*.55,r,'silver',6,smooth=False)
        else:
            self.bolt(p,axis,r,'silver',recess)

    def circle(self,p,f,r,n,start=0.):
        for i in range(n):
            a = i*tau/n+start
            yield V(p)+r*(f[0]*cos(a)+f[1]*sin(a))

    def band(self,p,axis,h,r,m,n=24):
        self.shaft(V(p)-axis*h*.5, V(p)+axis*h*.5, r, m, n)

    def stripe(self,p,f,amount,pitch,wide,height,color='seal'):
        for i in range(amount):
            q=V(p)+f[0]*(i-(amount-1)*.5)*pitch
            self.prism(q,[(-wide*.9,-height*.5),(.1*wide,-height*.5),
                          (.9*wide,height*.5),(-.1*wide,height*.5)],.005,color,f)


def radial(a):
    return Y*cos(a)+Z*sin(a)


def sweep(piece, rings, m):
    """Join a series of consistently wound sections into a capped ribbon."""
    b=piece.target()
    count=len(rings[0])
    start=b.add([p for profile in rings for p in profile])
    b.face(range(start+count-1,start-1,-1),m)
    for k in range(len(rings)-1):
        for j in range(count):
            a=start+k*count+j
            c=start+k*count+(j+1)%count
            b.face((a,c,c+count,a+count),m)
    end=start+(len(rings)-1)*count
    b.face(range(end,end+count),m)
