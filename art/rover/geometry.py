"""Geometry toolkit for the Kestrel S6. Source coordinates are metres, +Y forward."""
from contextlib import contextmanager
from math import atan2, cos, sin, pi, tau, sqrt

import bpy
import numpy as np
from mathutils import Vector as V

O, X, Y, Z = (V(v) for v in [(0, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1)])
MATERIALS = {}
CENTRES = {}
TARGET = None
REV = 2
CURRENT = None


def frame(n, up=None):
    """Right handed plane, counterclockwise contours face the outside."""
    n = V(n).normalized()
    u = V(up) if up is not None else (Z if abs(n.z) < 0.996 else Y)
    a = u.cross(n).normalized()
    return a, n.cross(a), n


def register(obj, parent, center):
    TARGET.objects.link(obj)
    obj.parent = parent
    obj.location = V(center) - CENTRES.get(parent, O)
    CENTRES[obj] = V(center)
    return obj


def empty(name, parent=None, center=O, size=.05):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = 'PLAIN_AXES'
    obj.empty_display_size = size
    return register(obj, parent, center)


def duplicate(obj, parent, center, name):
    return register(bpy.data.objects.new(name, obj.data), parent, center)


def project_uv(mesh):
    """Oriented planar projection for each hard-surface face, in metres.

    A deterministic orientation on adjacent coplanar faces keeps the grain
    continuous across panel seams. UV tiling intentionally extends beyond 0..1.
    """
    uv = mesh.uv_layers.new(name="Kestrel_surface")
    lengths = np.empty(len(mesh.polygons), np.int32)
    normals = np.empty(len(mesh.polygons)*3, np.float32)
    coords = np.empty(len(mesh.vertices)*3, np.float32)
    indices = np.empty(len(mesh.loops), np.int32)
    mesh.vertices.foreach_get("co", coords)
    mesh.polygons.foreach_get("normal", normals)
    mesh.polygons.foreach_get("loop_total", lengths)
    mesh.loops.foreach_get("vertex_index", indices)
    p = coords.reshape(-1, 3)[indices]
    normals = normals.reshape(-1, 3)
    facing = np.argmax(np.abs(normals), axis=1)
    sign = np.sign(normals[np.arange(len(facing)), facing])
    axis = np.repeat(facing, lengths)
    sign = np.repeat(sign, lengths)
    u = np.where(axis == 0, p[:, 1], p[:, 0])
    v = np.where(axis == 2, p[:, 1], p[:, 2])
    u *= np.where(axis == 1, -sign, sign)
    uv.data.foreach_set("uv", np.column_stack((u, v)).astype(np.float32).ravel())


class Batch:
    """One editable mesh per functional assembly, disconnected mechanical parts."""
    def __init__(self, name, parent, center):
        self.name, self.parent = name, parent
        self.center = CENTRES.get(parent, O) if center is None else V(center)
        self.verts = []
        self.faces = []
        self.slots = {}
        self.indices = []
        self.smooth = []
        self.object = None

    def loop(self, points):
        start = len(self.verts)
        self.verts.extend(points)
        return tuple(range(start, len(self.verts)))

    def face(self, loop, mat, smooth=False):
        self.faces.append(loop)
        self.indices.append(self.slots.setdefault(mat, len(self.slots)))
        self.smooth.append(smooth)

    def join(self, a, b, mat, smooth=False, closed=True):
        for j in range(0 if closed else 1, len(a)):
            self.face((a[j-1], a[j], b[j], b[j-1]), mat, smooth)

    def emit(self):
        if not self.verts:
            return
        me = bpy.data.meshes.new(self.name+"_Geo")
        me.from_pydata([v-self.center for v in self.verts], [], self.faces)
        for key in self.slots:
            me.materials.append(MATERIALS[key])
        me.polygons.foreach_set("material_index", self.indices)
        me.polygons.foreach_set("use_smooth", self.smooth)
        me.update()
        me.set_sharp_from_angle(angle=pi * .33)
        project_uv(me)
        self.object = register(bpy.data.objects.new(self.name, me), self.parent, self.center)
        del self.verts, self.faces, self.indices, self.smooth


@contextmanager
def batch(name, parent, center=None):
    global CURRENT
    previous = CURRENT
    CURRENT = Batch(name, parent, center)
    yield CURRENT
    CURRENT.emit()
    CURRENT = previous


def poly(points, mat, n=None, smooth=False):
    p = [V(v) for v in points]
    if n is not None and (p[1]-p[0]).cross(p[2]-p[1]).dot(n) < 0:
        p.reverse()
    CURRENT.face(CURRENT.loop(p), mat, smooth)


def shell(contours, mat, closed=True, smooth=False):
    prev = None
    for i, points in enumerate(contours):
        loop = CURRENT.loop(points)
        if prev is None:
            if closed:
                CURRENT.face(loop[::-1], mat, False)
        else:
            CURRENT.join(prev, loop, mat, smooth, closed=len(loop)>2)
        prev = loop
    if closed:
        CURRENT.face(prev, mat, False)


def prism(points, n, depth, mat):
    p = [V(v) for v in points]
    n = V(n).normalized()
    if (p[1]-p[0]).cross(p[2]-p[1]).dot(n) < 0:
        p.reverse()
    shell([[v-n*depth*.5 for v in p], [v+n*depth*.5 for v in p]], mat)


def round_2d(width, height, radius, seg=3):
    hw, hh = width*.5, height*.5
    r = min(hw-.00005, hh-.00005, radius)
    if r <= 0.00001:
        return [(hw, hh), (-hw, hh), (-hw, -hh), (hw, -hh)]
    points = []
    for idx, (sx, sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for i in range(seg+1):
            a = (idx+i/seg)*pi/2
            points.append(((hw-r)*sx+cos(a)*r, (hh-r)*sy+sin(a)*r))
    return points


def panel(p, n, w, h, thick, mat, r=.02, b=.005, up=None, seg=3):
    """Rounded, edge-rolled aerospace sheet. Dimensions include all bevels."""
    a, u, n = frame(n, up)
    p = V(p)
    t = thick*.5
    rr = min(r, min(w,h)*.49)
    bevel = min(b, t*.90, rr*.90)
    if bevel > .0001 and REV > 0:
        depths = [(-t, bevel), (-t+bevel*.293, bevel*.293),
                  (-t+bevel, 0), (t-bevel, 0),
                  (t-bevel*.293, bevel*.293), (t, bevel)]
    else:
        depths = [(-t,0), (t,0)]
    if REV == 0:
        seg = 1
    contours = []
    for z, inset in depths:
        origin = p + n*z
        contours.append([origin+a*x+u*y for x,y in round_2d(
            w-inset*2,h-inset*2,rr-inset,seg)])
    shell(contours, mat, smooth=True)


def bezel(p, n, w, h, depth, mat, border, r, up=None, seg=4):
    """Extruded rim around an empty opening."""
    a, u, n = frame(n, up)
    p = V(p)
    contours = []
    for z, inset in [(-depth*.5, 0), (depth*.5, 0),
                     (depth*.5, border), (-depth*.5, border)]:
        origin = p+n*z
        contours.append(CURRENT.loop([origin+a*x+u*y for x,y in
            round_2d(w-2*inset, h-2*inset, max(.0001,r-inset),seg)]))
    for i, section in enumerate(contours):
        CURRENT.join(contours[i-1], section, mat, i%2==1)


def cyl(p, n, radius, length, mat, steps=24, bevel=.002, offset=0):
    b = min(radius*.45, length*.32, bevel)
    if REV < 1 or b < .0001:
        profile = [(-length/2,radius),(length/2,radius)]
    else:
        profile = [(-length/2,radius-b), (-length/2+b,radius),
                   (length/2-b,radius), (length/2,radius-b)]
    lathe(p,n,profile,mat,steps,offset,smooth=steps>=10)


def lathe(p, n, profile, mat, steps=48, offset=0, smooth=True, closed=False):
    """Rotate (axial displacement, radius) cross sections around an axis."""
    p = V(p)
    x,y,n = frame(n)
    basis = [x*cos(i*tau/steps+offset)+y*sin(i*tau/steps+offset) for i in range(steps)]
    if REV < 1 and steps>20:
        basis = basis[::2]
    a = None
    for index, (length, radius) in enumerate(profile):
        origin = p+n*length
        c = CURRENT.loop([origin+v*radius for v in basis])
        if a is not None:
            CURRENT.join(a, c, mat, smooth)
        else:
            start = c
            if not closed:
                CURRENT.face(c[::-1], mat)
        a = c
    if closed:
        CURRENT.join(a, start, mat, smooth)
    else:
        CURRENT.face(a, mat)


def annulus(p,n,r,inner,length,mat,steps=36):
    lathe(p,n,[(-length/2,r),(length/2,r),(length/2,inner),(-length/2,inner)],
          mat,steps,closed=True)


def ring(p,n,major,minor,mat,steps=36,section=8):
    profile = [(sin(tau*i/section)*minor,major+cos(tau*i/section)*minor)
               for i in range(section)]
    lathe(p,n,profile,mat,steps,closed=True)


def rod(a,b,r,mat,steps=12,bevel=.002):
    v = V(b)-V(a)
    cyl(V(a)+v*.5, v, r, v.length, mat, steps, bevel)


def beam(a,b,w,h,mat,up=None,r=.008,bv=.002,seg=2):
    direction = V(b)-V(a)
    if up is not None and abs(direction.normalized().dot(V(up).normalized())) > .995:
        up = None
    panel(V(a)+direction*.5, direction,w,h,direction.length,mat,r,bv,up,seg)


def tube(points, radius, mat, sides=8, close=False, smoothing=True):
    """Sweep a tube along a polyline with a minimally rotating frame."""
    pts = [V(p) for p in points]
    prev = None
    axis = None
    for i, v in enumerate(pts):
        d = pts[(i+1)%len(pts) if close else min(i+1,len(pts)-1)]-pts[
            i-1 if close else max(i-1,0)]
        if axis is None:
            axis, other, _ = frame(d)
        else:
            other = d.cross(axis).normalized()
            axis = other.cross(d).normalized()
        new = CURRENT.loop([v+radius*(axis*cos(tau*j/sides)+other*sin(tau*j/sides))
                            for j in range(sides)])
        if prev is None:
            start = new
        else:
            CURRENT.join(prev, new, mat, smoothing)
        prev = new
    if close:
        CURRENT.join(prev, start, mat, smoothing)
    else:
        CURRENT.face(start[::-1], mat)
        CURRENT.face(prev,mat)


def curve(points, radius, mat, sides=8, segments=10):
    p,q,r,s = (V(v) for v in points)
    path = []
    for i in range(segments+1):
        t = i/segments
        t0 = 1-t
        path.append(p*t0**3+q*(3*t*t0*t0)+r*(3*t*t*t0)+s*t**3)
    tube(path,radius,mat,sides)


def bolt(p,n,size=.013,mat='Titanium'):
    n = V(n).normalized()
    p = V(p)
    cyl(p+n*size*.22,n,size,size*.56,mat,6,0)
    if size > .008 and REV > 1:
        cyl(p+n*size*.51,n,size*.40,size*.035,'Graphite',6,0,pi/6)


def edge_loop(p,n,w,h,r,diameter,mat,up=None):
    x,y,n=frame(n,up)
    tube([V(p)+x*a+y*b for a,b in round_2d(w,h,r,5)],diameter*.5,mat,8,True)
