"""Shearwater tooling for Blender. World space is metres, +Y forward, +Z up.

A Frame provides local drawing axes u (right), v (up) and n (out).
A Batch leaves a single editable component made of independent solid parts.
"""
import bpy, bmesh
from math import atan2, pi, sin, cos, acos, sqrt, hypot
from mathutils import Vector, Matrix
from pathlib import Path
import json

SRC = Path(__file__).resolve().parent
MAPS = SRC / "maps"
LABELS = json.loads((MAPS/'stencil.json').read_text())
DEST = SRC.parents[1]/'assets/lander'
V = Vector
X,Y,Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
def frame(u,v):
    u,v = V(u).normalized(),V(v).normalized()
    return u,v,u.cross(v).normalized()
PLAN=frame(X,Y)
FRONT=frame(-X,Z)
INSIDE=frame(X,Z)
def side(s):
    return frame(Y*s,Z)
def local(p, f, u=0,v=0,d=0):
    return V(p)+f[0]*u+f[1]*v+f[2]*d

def arch(w,h,a,b=None):
    """Clipped rectangle centered on origin. a,b are top and bottom setbacks."""
    b=a if b is None else b
    x,y=w/2,h/2
    a,b=min(a,x*.97,y*.97),min(b,x*.97,y*.97)
    out = [(-x+b,-y),(x-b,-y)]
    if b: out += [(x,-y+b)]
    if a: out += [(x,y-a),(x-a,y),(-x+a,y),(-x,y-a)]
    else: out += [(x,y),(-x,y)]
    if b: out += [(-x,-y+b)]
    return out

def winding(shape):
    if sum(p[0]*q[1]-p[1]*q[0] for p,q in zip(shape,shape[1:]+shape[:1])) < 0:
        return shape[::-1]
    return shape

def rgba(h):
    c = tuple(int(h[j:j+2],16)/255 for j in (0,2,4))
    return tuple(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c)+(1.,)

materials={}
images={}
def mat(name,h,metal=.0,rough=.45,tile=None,repeat=1.,strength=0.,normal=1.):
    m = bpy.data.materials.new("SW07_"+name)
    m.use_nodes=True
    color = rgba(h)
    m.diffuse_color=color
    m.metallic=metal
    m.roughness=rough
    m.use_backface_culling=True
    tree=m.node_tree
    b=next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value=color
    b.inputs['Metallic'].default_value=metal
    b.inputs['Roughness'].default_value=rough
    materials[name]=(m,repeat)
    def node(type,x,y):
        n=tree.nodes.new(type)
        n.location=(x,y)
        return n
    def tex(k,x,y,data=False):
        img=images.get(k)
        if img is None:
            img=bpy.data.images.load(str(MAPS/f'sw07_{k}.png'))
            if data: img.colorspace_settings.name="Non-Color"
            images[k]=img
        n=node('ShaderNodeTexImage',x,y)
        n.image=img
        return n
    link=tree.links.new
    if name in ('stencil','mfd'):
        n=tex(name,-700,300)
        link(n.outputs[0],b.inputs['Base Color'])
        if name=='stencil':
            cut=node('ShaderNodeMath',-350,20)
            cut.operation='GREATER_THAN'
            cut.inputs[1].default_value=.48
            link(n.outputs[1],cut.inputs[0])
            link(cut.outputs[0],b.inputs['Alpha'])
        else:
            link(n.outputs[0],b.inputs['Emission Color'])
            b.inputs['Emission Strength'].default_value=.92
    elif tile:
        base=tex(tile+'_grain',-800,400)
        multiply=node('ShaderNodeMixRGB',-350,350)
        multiply.blend_type='MULTIPLY'
        multiply.inputs[0].default_value=1.
        multiply.inputs[2].default_value=color
        link(base.outputs[0],multiply.inputs[1])
        link(multiply.outputs[0],b.inputs['Base Color'])
        if tile in ('enamel','blanket'):
            orm=tex(tile+'_orm',-800,80,True)
            split=node('ShaderNodeSeparateColor',-420,80)
            link(orm.outputs[0],split.inputs['Color'])
            link(split.outputs['Green'],b.inputs['Roughness'])
        nm=tex(tile+'_n',-800,-280,True)
        bump=node('ShaderNodeNormalMap',-410,-260)
        bump.inputs['Strength'].default_value=normal
        link(nm.outputs[0],bump.inputs['Color'])
        link(bump.outputs['Normal'],b.inputs['Normal'])
    if strength>0:
        b.inputs['Emission Color'].default_value=color
        b.inputs['Emission Strength'].default_value=strength
    return m

def surfaces():
    mat('ivory','e6e4d9',.125,.36,'enamel',.95)
    mat('mist','a9b5b9',.37,.36,'enamel',.91)
    mat('bone','f1ede0',.083,.34,'enamel',.82)
    mat('ink','303b44',.51,.41,'enamel',.77)
    mat('armor','576472',.68,.4,'enamel',.82)
    mat('orange','ff661a',.25,.32,'enamel',.76)
    mat('brass','d68042',.87,.31,'enamel',.7)
    mat('copper','e89c57',.83,.28,'blanket',1.12,normal=.72)
    mat('silver','dbddda',.8,.31,'blanket',.98,normal=.56)
    mat('grid','465460',.56,.57,'grip',.69)
    mat('web','34404b',.03,.72,'cloth',.28)
    mat('bag','c5beaa',.03,.65,'cloth',.32)
    mat('strap','e87030',.02,.61,'cloth',.34)
    mat('seal','10161b',.09,.69)
    mat('black','101920',.41,.31)
    mat('alloy','a3afb1',.81,.39)
    mat('titanium','69717c',.84,.3)
    mat('chrome','dfe1e0',.9,.257)
    mat('ceramic','d9d7d0',.13,.5)
    mat('glass','172e3b',.67,.115)
    mat('teal','126866',.2,.37)
    mat('amber','ffa64d',.06,.24,strength=2.1)
    mat('pilot','65ffda',.0,.26,strength=2.55)
    mat('lamp','ffe6c6',.02,.27,strength=4.5)
    mat('tube','d9f6ff',.02,.27,strength=3.5)
    mat('stencil','ffffff',.06,.53)
    mat('mfd','ffffff',.04,.3)

class Buffer:
    def __init__(self):
        self.points=[]
        self.polys=[]
        self.colors=[]
        self.smooth=[]
        self.uv={}
    def add(self,vs):
        base=len(self.points)
        self.points.extend(vs)
        return base
    def face(self,vertices,m,smooth=False,uv=None):
        i=len(self.polys)
        self.polys.append(tuple(vertices))
        self.colors.append(m)
        self.smooth.append(smooth)
        if uv is not None: self.uv[i]=uv
    def edge_round(self,dist):
        """Bevel only panels flagged for a particular metric radius."""
        raw=bpy.data.meshes.new('tooling')
        raw.from_pydata(self.points,[],self.polys)
        keys=list(dict.fromkeys(self.colors))
        raw.polygons.foreach_set('material_index',[keys.index(m) for m in self.colors])
        bm=bmesh.new()
        bm.from_mesh(raw)
        bpy.data.meshes.remove(raw)
        bm.normal_update()
        bmesh.ops.bevel(bm,geom=list(bm.edges),offset=dist,segments=2 if dist>=.009 else 1,
                         affect='EDGES',profile=.5,clamp_overlap=True)
        bm.normal_update()
        bm.verts.index_update()
        self.points=[tuple(v.co) for v in bm.verts]
        self.polys=[tuple(v.index for v in f.verts) for f in bm.faces]
        self.colors=[keys[f.material_index] for f in bm.faces]
        self.smooth=[False]*len(self.polys)
        bm.free()

class Batch:
    def __init__(self,name,origin=(0,0,0),parent=None):
        self.name=name
        self.origin=V(origin)
        self.parent=parent
        self.scale=V((1.,1.,1.))
        self.buffers={0:Buffer()}
        self.obj=None
        groups.append(self)

    def target(self,r=0):
        if r not in self.buffers: self.buffers[r]=Buffer()
        return self.buffers[r]

    def prism(self,p,shape,thick,m,f=PLAN,r=0):
        shape=winding(shape)
        u,v,n=f
        q=V(p)
        count=len(shape)
        b=self.target(r)
        base=b.add([q+u*x+v*y+n*z for z in [-thick/2,thick/2] for x,y in shape])
        b.face(range(base+count-1,base-1,-1),m)
        b.face(range(base+count,base+count*2),m)
        for i in range(count):
            j=base+(i+1)%count
            k=base+i
            b.face((k,j,j+count,k+count),m)

    def box(self,p,size,m,a=0,r=0,f=PLAN):
        self.prism(p,arch(size[0],size[1],a),size[2],m,f,r)

    def rim(self,p,outer,inner,thick,m,f=PLAN,r=0):
        """An open extrusion with a real inner wall. Contours must correspond."""
        outer,inner=winding(outer),winding(inner)
        u,v,n=f
        q=V(p)
        count=len(outer)
        assert len(inner)==count
        b=self.target(r)
        base=b.add([q+u*x+v*y+n*z for z in [-thick/2,thick/2] for pts in [outer,inner] for x,y in pts])
        for i in range(count):
            t=base+i
            j=base+(i+1)%count
            c=count
            b.face((t,j,j+c*2,t+c*2),m)
            b.face((j+c,t+c,t+c*3,j+c*3),m)
            b.face((t+c*2,j+c*2,j+c*3,t+c*3),m)
            b.face((t,t+c,j+c,j),m)

    def bezel(self,p,w,h,d,edge,a,m,f=PLAN,r=0):
        self.rim(p,arch(w,h,a),arch(w-2*edge,h-2*edge,max(a-edge*.52,.001) if a else 0),d,m,f,r)

    def shaft(self,a,b,r,m,n=16,r2=None,smooth=True):
        a,b=V(a),V(b)
        v=(b-a)
        if v.length < 1.e-5: return
        self.turn(a,v,[(0,r),(v.length,r if r2 is None else r2)],m,n,smooth)

    def turn(self,p,axis,profile,m,n=24,smooth=True,caps=True):
        """Lathe a list of (height,radius[,material-to-next-station]) tuples."""
        axis=V(axis).normalized()
        u=axis.cross(Z if abs(axis.z)<.94 else X).normalized()
        v=axis.cross(u)
        p=V(p)
        colors=[entry[2] if len(entry)>2 else m for entry in profile]
        rad=[u*cos(j*2*pi/n)+v*sin(j*2*pi/n) for j in range(n)]
        b=self.target()
        base=b.add([p+axis*entry[0]+rv*entry[1] for entry in profile for rv in rad])
        if caps:
            b.face(range(base+n-1,base-1,-1),colors[0])
            b.face(range(base+(len(profile)-1)*n,base+len(profile)*n),colors[-1])
        # Preserve continuous texels around revolved surfaces, even across end caps.
        circ=2*pi*max(a[1] for a in profile)/n
        z=0
        for j in range(len(profile)-1):
            z2=z+hypot(profile[j+1][0]-profile[j][0],profile[j+1][1]-profile[j][1])
            start=base+j*n
            mat_id=colors[j]
            scale=materials[mat_id][1]
            for i in range(n):
                t=start+i
                k=start+(i+1)%n
                uv=None
                if mat_id in ('copper','silver','ivory','mist','ink','orange','armor','web','brass','bag','strap','bone'):
                    uv=[(x*circ/scale,y/scale) for x,y in [(i,z),(i+1,z),(i+1,z2),(i,z2)]]
                b.face((t,k,k+n,t+n),mat_id,smooth,uv)
            z=z2

    def beam(self,a,b,w,h,m,r=.005,up=Z):
        a,b=V(a),V(b)
        v=(b-a).normalized()
        normal=v.cross(up)
        if normal.length<.0001: normal=v.cross(X)
        f=frame(normal,v)
        self.box((a+b)*.5,(w,(a-b).length,h),m,0,r,f)

    def pipe(self,path,r,m,round=.06,n=10):
        """Sweep a circular hose through a series of radius-blended turns."""
        path=list(map(V,path))
        pts=[path[0]]
        for a,p,b in zip(path,path[1:],path[2:]):
            d=min(round,(p-a).length*.44,(p-b).length*.44)
            left=p+(a-p).normalized()*d
            right=p+(b-p).normalized()*d
            for t in (0,.2,.4,.6,.8,1.):
                pts.append(left*(1-t)**2+p*(2*t*(1-t))+right*t*t)
        pts.append(path[-1])
        t=(pts[1]-pts[0]).normalized()
        u=t.cross(X if abs(t.x)<.92 else Y).normalized()
        ring=[]
        for j,p in enumerate(pts):
            t=(pts[min(j+1,len(pts)-1)]-pts[max(j-1,0)]).normalized()
            v=t.cross(u).normalized()
            u=v.cross(t)
            ring.extend(p+(u*cos(i*pi*2/n)+v*sin(i*pi*2/n))*r for i in range(n))
        b=self.target()
        base=b.add(ring)
        for j in range(len(pts)-1):
            start=base+j*n
            for i in range(n):
                t=start+i
                k=start+(i+1)%n
                b.face((t,k,k+n,t+n),m,True)
        b.face(range(base+n-1,base-1,-1),m)
        b.face(range(base+len(ring)-n,base+len(ring)),m)

    def bolt(self,p,n,r=.015,m='alloy',detail=False):
        if detail:
            self.turn(p,n,[(-.28*r,1.23*r),(.08*r,1.23*r),(.23*r,1.09*r)],'seal',12)
            self.turn(p,n,[(.1*r,r),(.47*r,r),(.58*r,.88*r),(.58*r,.45*r,'black'),(.37*r,.42*r,'black')],m,6,False)
        else:
            self.turn(p,n,[(-.12*r,r),(.27*r,r),(.4*r,.81*r)],m,6,False)

    def tag(self,key,p,w,h,f=PLAN):
        if isinstance(key,int):
            a,b=(key%3)/3+1/1536,1-(key//3+1)/2+1/1024
            c,d=a+510/1536,b+510/1024
            m='mfd'
        else:
            a,b,c,d=LABELS[key]
            m='stencil'
        buf=self.target()
        base=buf.add([local(p,f,x*w*.5,y*h*.5) for x,y in ((-1,-1),(1,-1),(1,1),(-1,1))])
        buf.face(range(base,base+4),m,False,[(a,b),(c,b),(c,d),(a,d)])

    def finish(self):
        vs,polys,colors,sm,uv=[],[],[],[],{}
        for r,b in self.buffers.items():
            if r: b.edge_round(r)
            off=len(vs)
            vs.extend([(V(v)-self.origin)*self.scale for v in b.points])
            for key,value in b.uv.items(): uv[key+len(polys)]=value
            polys.extend([tuple(k+off for k in poly) for poly in b.polys])
            colors.extend(b.colors)
            sm.extend(b.smooth)
        self.buffers.clear()
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata(vs,[],polys)
        mesh.update()
        idx={}
        for k in dict.fromkeys(colors):
            idx[k]=len(idx)
            mesh.materials.append(materials[k][0])
        mesh.polygons.foreach_set('material_index',[idx[k] for k in colors])
        mesh.polygons.foreach_set('use_smooth',sm)
        # Metric planar unwrap per hard-surface facet. Dynamic centering keeps
        # precision independent of the whole vehicle's coordinate system.
        duv=[]
        for i,poly in enumerate(mesh.polygons):
            if i in uv:
                for a,b in uv[i]: duv.extend((a,b))
            else:
                norm=poly.normal
                s=materials[colors[i]][1]
                if abs(norm.z)>=max(abs(norm.x),abs(norm.y)):
                    a,b=0,1
                    flip=norm.z<0
                elif abs(norm.y)>=abs(norm.x):
                    a,b=0,2
                    flip=norm.y>0
                else:
                    a,b=1,2
                    flip=norm.x<0
                for j in poly.vertices:
                    p=vs[j]
                    duv.extend((p[a]/(-s if flip else s),p[b]/s))
        mesh.uv_layers.new(name='Surface').data.foreach_set('uv',duv)
        mesh.set_sharp_from_angle(angle=1.0)
        mesh.update()
        obj=bpy.data.objects.new(self.name,mesh)
        self.obj=obj
        normals=obj.modifiers.new("Machined edge normals","WEIGHTED_NORMAL")
        normals.keep_sharp=True
        normals.mode="FACE_AREA_WITH_ANGLE"
        normals.weight=48
        tri=obj.modifiers.new("Split cap polygons","TRIANGULATE")
        tri.min_vertices=5
        tri.keep_custom_normals=True
        bpy.context.scene.collection.objects.link(obj)
        if self.parent:
            obj.parent=self.parent.obj
            obj.location=self.origin-self.parent.origin
        else: obj.location=self.origin
        return obj

groups=[]
