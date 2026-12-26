"""Mesh construction tools for the Hearth pressure vessel. Blender, Z up, metres.

The part files describe groups of editable, disconnected solids in millimetre-
scale detail. A Basis is a shop drawing seen from outside a face, so that markings
can be placed without backwards lettering on the opposite side.
"""
from dataclasses import dataclass, field
from math import cos, sin, pi, tau, radians, sqrt
from collections import OrderedDict
import bpy
from mathutils import Vector as V

X, Y, Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
ORIGIN = V((0,0,0))
BATCHES = OrderedDict()
MATERIALS = {}
UV_REPEAT = {}
RENDER_DETAIL = True


def norm(v):
    return V(v).normalized()


@dataclass
class Part:
    name: str
    center: tuple = (0, 0, 0)
    vertices: list = field(default_factory=list)
    faces: list = field(default_factory=list)
    surfaces: list = field(default_factory=list)
    uv_sets: list = field(default_factory=list)

    def loop(self, vertices):
        i = len(self.vertices)
        self.vertices.extend(vertices)
        return tuple(range(i, len(self.vertices)))

    def face(self, indices, surface, smooth=False, uvs=None):
        self.faces.append(indices)
        self.surfaces.append((surface, smooth))
        self.uv_sets.append(uvs)

    def finish(self, collection):
        mesh = bpy.data.meshes.new(self.name + '_mesh')
        center = V(self.center)
        mesh.from_pydata([tuple(v - center) for v in self.vertices], [], self.faces)
        mesh.update()
        if mesh.validate():
            raise ValueError('Invalid mesh ' + self.name)
        obj = bpy.data.objects.new(self.name, mesh)
        collection.objects.link(obj)
        obj.location = self.center
        map_index = {}
        for s, _ in self.surfaces:
            if s not in map_index:
                map_index[s] = len(map_index)
                mesh.materials.append(MATERIALS[s])
        uv = mesh.uv_layers.new(name='Panel_metres')
        uv_buffer = []
        for poly, (s, smooth), face, mapping in zip(mesh.polygons, self.surfaces, self.faces, self.uv_sets):
            poly.material_index = map_index[s]
            poly.use_smooth = smooth
            # Project flat parts in local construction coordinates. Rolled stock
            # uses an explicit distance unwrap along each tangential direction.
            density = UV_REPEAT.get(s, 1.0)
            if mapping is not None:
                for u, v in mapping:
                    uv_buffer.extend((u*density, v*density))
            else:
                n = poly.normal
                axis = max(range(3), key=lambda a: abs(n[a]))
                horizontal = (1,0,0)[axis]
                vertical = (2,2,1)[axis]
                sign = 1 if n[axis] > 0 else -1
                if axis == 1:
                    sign *= -1
                for j in face:
                    p = self.vertices[j]
                    uv_buffer.extend((p[horizontal]*density*sign, p[vertical]*density))
        uv.data.foreach_set('uv', uv_buffer)
        mesh.set_sharp_from_angle(angle=radians(48))
        mesh.update()
        return obj


def part(name, center=(0,0,0)):
    """Select a single rigid detail family. Movable pieces require their own pivot."""
    global ACTIVE
    if name not in BATCHES:
        BATCHES[name] = Part(name, tuple(center))
    ACTIVE = BATCHES[name]


def finish(collection):
    objects = []
    for p in BATCHES.values():
        if p.faces:
            objects.append(p.finish(collection))
        p.vertices.clear()
        p.faces.clear()
        p.surfaces.clear()
        p.uv_sets.clear()
    BATCHES.clear()
    return objects


def rect_loop(w, h, r=0, segments=3):
    """Counter-clockwise rounded rectangle. Smallest count 8 for clipped corners."""
    a, b = w / 2, h / 2
    if r <= 0:
        return [(a,b), (-a,b), (-a,-b), (a,-b)]
    r = min(r, min(a,b) - 0.00001)
    out = []
    for i, (dx,dy) in enumerate(((1,1), (-1,1), (-1,-1), (1,-1))):
        for j in range(segments + 1):
            angle = (i + j / segments) * pi / 2
            out.append((dx*(a-r) + r*cos(angle), dy*(b-r) + r*sin(angle)))
    return out


def connect(a, b, material, smooth=False, closed=True, reverse=False, uv=None):
    if len(a) != len(b):
        raise ValueError('Mismatched loops')
    for i in range(len(a) - (0 if closed else 1)):
        j = (i+1)%len(a)
        indices = (a[i],a[j],b[j],b[i])
        uvs = None if uv is None else ((uv[0][i],uv[1]), (uv[0][i+1],uv[1]),
                                       (uv[0][i+1],uv[2]),(uv[0][i],uv[2]))
        if reverse:
            indices = indices[::-1]
            uvs = None if uvs is None else uvs[::-1]
        ACTIVE.face(indices, material, smooth, uvs)


def bevel_stations(depth, b, detail=True):
    if not b:
        return ((0,-depth/2),(0,depth/2))
    d = depth/2
    if not detail:
        return ((b,-d),(0,-d+b),(0,d-b),(b,d))
    k = 1 - cos(pi/4)
    return ((b,-d),(k*b,-d+k*b),(0,-d+b),(0,d-b),(k*b,d-k*b),(b,d))


class Basis:
    def __init__(self, origin=(0,0,0), u=X, v=Y):
        self.o = V(origin)
        self.u, self.v = norm(u), norm(v)
        self.n = self.u.cross(self.v).normalized()
        if abs(self.u.dot(self.v)) > 1.e-5:
            raise ValueError('Non-orthogonal workshop axes')

    def p(self, x=0, y=0, z=0):
        return self.o + self.u*x + self.v*y + self.n*z

    def at(self, x=0, y=0, z=0, angle=0):
        s, c = sin(angle), cos(angle)
        return Basis(self.p(x,y,z), self.u*c + self.v*s, -self.u*s + self.v*c)

    def plate(self, pos, size, m, r=.02, bevel=.004, seg=3):
        """Plate with filleted perimeter and radiused front/back edges."""
        x,y,z = pos
        w,h,t = size
        if min(w,h,t) <= 0:
            raise ValueError(('Non-positive plate dimension', size))
        b = max(0, min(bevel, min(w,h,t)*.44))
        if r or b:
            r = max(r, b*1.25, .0001)
        if min(w,h)<.049 and b<.0035:
            seg=1
        elif r<=.018:
            seg=min(2,seg)
        profile = bevel_stations(t,b,RENDER_DETAIL and b>=.01)
        origin = self.p(x,y,z)
        prev = None
        for inset,lift in profile:
            rr = max(r - inset, .00004) if r else 0
            outline = rect_loop(w-2*inset,h-2*inset,rr,seg)
            layer = origin + self.n*lift
            loop = ACTIVE.loop(layer+self.u*a+self.v*b1 for a,b1 in outline)
            if prev:
                connect(prev,loop,m,True)
            else:
                ACTIVE.face(loop[::-1],m)
            prev = loop
        ACTIVE.face(loop,m)

    def patch(self, outline, z, thickness, m):
        """Extrude a counter-clockwise outline, with no caps lost to overlap."""
        base = ACTIVE.loop(self.p(a,b,z-thickness/2) for a,b in outline)
        top = ACTIVE.loop(self.p(a,b,z+thickness/2) for a,b in outline)
        connect(base,top,m)
        ACTIVE.face(base[::-1],m)
        ACTIVE.face(top,m)

    def ink(self, outline, z, m):
        ACTIVE.face(ACTIVE.loop(self.p(a,b,z) for a,b in outline),m)

    def line(self, a, b, z, thick, m):
        start, end = V(a), V(b)
        v = end - start
        if v.length < 1.e-7:
            return
        v.normalize()
        k = V((-v.y,v.x))*thick/2
        pad = v*thick*.16
        self.ink((start-pad-k,end+pad-k,end+pad+k,start-pad+k),z,m)

    def frame(self, pos, size, hole, m, r=.07, ir=.05, bevel=.006, seg=4, shift=(0,0)):
        """Extruded ring with a genuine opening. Hole may be offset vertically."""
        x,y,z = pos
        w,h,t = size
        iw,ih = hole
        b=min(bevel, t*.44, (w-iw-2*abs(shift[0]))*.22, (h-ih-2*abs(shift[1]))*.22)
        if b < -.0001 or min(w,h,t,iw,ih) <= 0:
            raise ValueError(('Invalid hollow frame', size,hole,b))
        b=max(0,b)
        for inner in [False,True]:
            prev=None
            for inset, height in bevel_stations(t,b,RENDER_DETAIL and b>=.01):
                if inner:
                    outline=rect_loop(iw+2*inset,ih+2*inset,ir+inset,seg)
                    o=self.p(x+shift[0],y+shift[1],z+height)
                else:
                    outline=rect_loop(w-2*inset,h-2*inset,max(.00001,r-inset),seg)
                    o=self.p(x,y,z+height)
                loop=ACTIVE.loop(o+self.u*a+self.v*c for a,c in outline)
                if prev:
                    connect(prev,loop,m,True,reverse=inner)
                else:
                    lower=loop
                prev=loop
            if not inner:
                outer_low,outer_high=lower,loop
        connect(outer_high, loop, m)
        connect(outer_low, lower, m, reverse=True)

    def radial(self, pos, profile, m, sides=24, caps=True, smooth=True, angle=0):
        """Revolve a sequence of (radius, depth) stations around the normal."""
        origin = self.p(*pos)
        ring = [self.u*cos(a*tau/sides+angle)+self.v*sin(a*tau/sides+angle) for a in range(sides)]
        prev=None
        acc=0
        uv_len=[i*tau*max(a for a,_ in profile)/sides for i in range(sides+1)]
        for radius,height in profile:
            base = origin + self.n*height
            loop=ACTIVE.loop(base+v*radius for v in ring)
            if prev:
                new=acc+sqrt((radius-last_r)**2+(height-last_h)**2)
                connect(prev,loop,m,smooth,uv=(uv_len,acc,new))
                acc=new
            else:
                first=loop
            prev=loop
            last_r,last_h=radius,height
        if caps:
            ACTIVE.face(first[::-1],m)
            ACTIVE.face(loop,m)
        else:
            connect(loop,first,m,smooth)

    def disc(self,pos,r,t,m,sides=24,bevel=.002,angle=0):
        b = min(bevel, r*.35, t*.42)
        self.radial(pos,[(r-k,h) for k,h in bevel_stations(t,b,False)],m,sides,
                    smooth=sides>8,angle=angle)

    def rim(self,pos,r,ir,t,m,sides=32,bevel=.002):
        b=min(bevel,t*.38,(r-ir)*.36)
        s=bevel_stations(t,b,False)
        self.radial(pos,[(r-k,h) for k,h in s]+[(ir+k,h) for k,h in s[::-1]],m,
                    sides,False,True)

    def stud(self, x,y,z,r=.013, finish='bright',base='iron',hero=False):
        # The underside of a seated fastener is never visible. The washer and
        # Allen socket are cut as flat details, keeping the hex head in relief.
        def flat(count,rad,lift,material):
            points=[(x+rad*cos(tau*i/count),y+rad*sin(tau*i/count)) for i in range(count)]
            self.ink(points,z+lift,material)
        flat(12,1.24*r,.12*r,base)
        self.disc((x,y,z+.28*r),r,.62*r,finish,6,0,pi/6)
        if hero:
            flat(6,r*.44,.613*r,'rubber')

    def studs(self,x,y,z,w,h,r=.013,**kwargs):
        for i in [-1,1]:
            for j in [-1,1]:
                self.stud(x+i*w/2,y+j*h/2,z,r,**kwargs)

    def handhold(self,x,y,z,w,h,r=.016,finish='orange',vertical=False):
        """Bent grip and both clamping shoes. w is grip length, h is stand-off."""
        b=self.at(x,y,z,pi/2 if vertical else 0)
        rad=min(.055,.37*w,.57*h)
        points=[b.p(-w/2,0,0)]
        for j in range(6):
            a=pi/2*j/5
            points.append(b.p(-w/2+rad*(1-cos(a)),0,h-rad+rad*sin(a)))
        for j in range(6):
            a=pi/2*j/5
            points.append(b.p(w/2-rad*(1-sin(a)),0,h-rad+rad*cos(a)))
        points.append(b.p(w/2,0,0))
        hose(points,r,finish,12)
        for s in [-1,1]:
            b.disc((s*w/2,0,h*.09),r*1.9,h*.22,'iron',16)
            b.disc((s*w/2,0,h*.215),r*1.32,h*.07,'bright',14)

    def label(self, text, x,y,z, height, m, anchor=0, width=.67, weight=.11, gap=.24):
        """Original nine-unit linework. No system font or font file required."""
        run = (width+gap)*height
        length=run*len(text)-height*gap
        start=x-(anchor+1)*length/2
        for i,glyph in enumerate(text):
            if glyph==' ':
                continue
            for pen in LETTERS[glyph].split('/'):
                coords=[(start+i*run+int(pen[j])*height*width/6,
                         y+(int(pen[j+1])/9-.5)*height) for j in range(0,len(pen),2)]
                for a,b in zip(coords,coords[1:]):
                    self.line(a,b,z,height*weight,m)

    def stripes(self,x,y,z,w,h,m,count=8,lean=.35):
        d=w/(count+lean)
        for i in range(count):
            sx=x-w/2+d*i
            self.ink(((sx,y-h/2),(sx+d*.55,y-h/2),(sx+d*(.55+lean),y+h/2),
                      (sx+d*lean,y+h/2)),z,m)


TOP = Basis()


def wall(axis,sign,distance=0,offset=0,up=0):
    """Elevation view on the X or Y face, looking back along its normal."""
    n = sign*(X if axis=='x' else Y)
    h = Z.cross(n)
    return Basis(n*distance+h*offset+Z*up,h,Z)


def transverse(a,b):
    n=norm(V(b)-V(a))
    up = Z if abs(n.z)<.93 else Y
    u=up.cross(n).normalized()
    return Basis((V(a)+V(b))/2,u,n.cross(u)), (V(a)-V(b)).length


def rod(a,b,r,material,sides=16,bevel=.002):
    base,t=transverse(a,b)
    base.disc((0,0,0),r,t,material,sides,bevel)


def bar(a,b,w,h,material,r=.01,bevel=.003):
    base,t=transverse(a,b)
    base.plate((0,0,0),(w,h,t),material,r,bevel,2)


def hose(points,r,m,sides=12):
    """Parallel-transport drawing of smooth swept pipes or flexible cords."""
    pts=[V(p) for p in points]
    prev=None
    acc=0
    circumference=[tau*r*j/sides for j in range(sides+1)]
    for i,p in enumerate(pts):
        left=norm(p-pts[i-1]) if i>0 else ORIGIN
        right=norm(pts[i+1]-p) if i<len(pts)-1 else ORIGIN
        n=(left+right).normalized()
        if i==0:
            u=(Z if abs(n.z)<.95 else Y).cross(n).normalized()
        else:
            u=(u-u.dot(n)*n).normalized()
        v=n.cross(u)
        loop=ACTIVE.loop(p+u*r*cos(a*tau/sides)+v*r*sin(a*tau/sides) for a in range(sides))
        if prev:
            new=acc+(p-pts[i-1]).length
            connect(prev,loop,m,True,uv=(circumference,acc,new))
            acc=new
        else:
            ACTIVE.face(loop[::-1],m)
        prev=loop
    ACTIVE.face(loop,m)


def flex(points,r,m,sides=10,steps=6):
    coords=[V(p) for p in points]
    samples=[]
    for i in range(len(coords)-1):
        a,b,c,d=coords[max(0,i-1)],coords[i],coords[i+1],coords[min(len(coords)-1,i+2)]
        for j in range(steps):
            t=j/steps
            samples.append(.5*(2*b+t*(-a+c)+t*t*(2*a-5*b+4*c-d)+t*t*t*(-a+3*b-3*c+d)))
    hose(samples+[coords[-1]],r,m,sides)


def sheet(rows,material,flip=False,smooth=True):
    """Connect matching rows of points with a distance-based UV layout."""
    cols=len(rows[0])
    dist=[0]
    for i in range(cols-1):
        dist.append(dist[-1]+(rows[0][i+1]-rows[0][i]).length)
    h=0
    for i,row in enumerate(rows):
        loop=ACTIVE.loop(row)
        if i:
            new=h+(rows[i][0]-rows[i-1][0]).length
            connect(prev,loop,material,smooth,False,flip,uv=(dist,h,new))
            h=new
        prev=loop


# Nine units high, six units across. Pairs of digits are the pen's x,y position.
LETTERS={
    'A':'000629496660/0363','B':'00094968645505/5564615000',
    'C':'681908011061','D':'00094967624000','E':'69090060/0545','F':'000969/0545',
    'G':'681908011051636333','H':'0009/0565/6960','I':'0969/3930/0060',
    'J':'0969624001','K':'0900/0369/2560','L':'090060','M':'0009356960',
    'N':'00096069','O':'100108195968615010','P':'00095968655404','Q':'100108195968625010/3360',
    'R':'00095968655404/3460','S':'68190806155564615001','T':'0969/3930','U':'090110506169',
    'V':'093069','W':'0910345069','X':'0960/0069','Y':'093469/3430','Z':'09690060',
    '0':'100108195968615010/1168','1':'173930/1060','2':'0719596866040060',
    '3':'095968655525/5564615000','4':'5950/590363','5':'6909055564615001',
    '6':'68190801105061645505','7':'096920','8':'15556568591908061504011050616455',
    '9':'01506168591908061565','-':'0464','/':'0069','+':'0464/3731',
    '.':'3031',':':'3736/3231','<':'580452','>':'186412','%':'0069/08191808/51615051',
}
