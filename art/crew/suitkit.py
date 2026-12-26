"""Original cloth lofts, grouped skinning and fittings for the Traverse suit."""
from math import sin, cos, tan, pi, acos, atan2, sqrt, exp, radians, copysign
from pathlib import Path
from collections import defaultdict
import json
import bpy
from mathutils import Quaternion
from tooling import (Batch, PLAN, INSIDE, FRONT, frame, side, arch, local, mat,
                     rgba, materials, images, LABELS)
from rig import V, X, Y, Z, Matrix, SIDES, DIGITS, name, joints, head, end

ROOT=Path(__file__).resolve().parent
MAPS=ROOT/'maps'
OUT=ROOT.parents[1]/'assets/crew'
ROLES={'Inez':'f56024','Sam':'149f95','Noor':'9a71dc'}
pieces=defaultdict(list)
objects={}

def palette():
    LABELS.clear()
    LABELS.update(json.loads((MAPS/'crew_labels.json').read_text()))
    for label,file in [('stencil','crew_labels'),('twill_grain','twill_grain'),('twill_n','twill_n'),('twill_orm','twill_orm')]:
        im=bpy.data.images.load(str(MAPS/f'{file}.png'))
        if label in ('twill_n','twill_orm'): im.colorspace_settings.name='Non-Color'
        images[label]=im
    def fabric(name,tint,width):
        m=mat(name,tint,.018,.715,'twill',width,normal=.69)
        graph=m.node_tree
        rough=graph.nodes.new('ShaderNodeTexImage')
        rough.image=images['twill_orm']
        rough.location=(-820,31)
        channel=graph.nodes.new('ShaderNodeSeparateColor')
        channel.location=(-407,18)
        graph.links.new(rough.outputs[0],channel.inputs[0])
        bsdf=next(n for n in graph.nodes if n.type=='BSDF_PRINCIPLED')
        graph.links.new(channel.outputs['Green'],bsdf.inputs['Roughness'])
    for key,tint,width in [('Cloud','f2efe3',.186),('Canvas','c6c8c2',.161),('Tape','595f63',.132),
                         ('Slate','384450',.176),('Charcoal','222b32',.156),('RoleCloth',ROLES['Inez'],.182),
                         ('Sage','8c9c9f',.178),('Dyneema','d4c5ad',.116)]:
        fabric(key,tint,width)
    mat('Shell','ebeae0',.095,.374,'enamel',.348,normal=.52)
    mat('Ceramic','c2c9ca',.18,.347,'enamel',.321,normal=.43)
    mat('Guard','495661',.46,.361,'enamel',.31,normal=.5)
    mat('RolePaint',ROLES['Inez'],.24,.359,'enamel',.294,normal=.48)
    mat('Grip','55575a',.09,.658,'grip',.107,normal=.62)
    for name_,hex_,metal,rough in [
            ('Well','132028',.269,.316),('Gasket','1a2026',.034,.665),('Rubber','363c42',.081,.591),
            ('Oxide','505b65',.777,.398),('Metal','abb3b5',.841,.282),('Nickel','deded8',.91,.232),
            ('Coupler','bb7040',.742,.322),('Glare','b7965e',.925,.146),
            ('Smoke','393f4c',.736,.157),('Lens','153843',.65,.091),('Copper','ee6735',.203,.288),
            ('Red','bc3534',.16,.39),('Reef','287e89',.29,.32),
            ('Follow','efd99f',.193,.428),('Dusk','202c35',.124,.33)]:
        mat(name_,hex_,metal,rough)
    for key,color,gain in [('HelmetBeam','e3f5ff',3.9),('Pilot','9ffbec',1.7),('Alert','ffc077',1.5)]:
        mat(key,color,.044,.256,strength=gain)
    mat('stencil','ffffff',.05,.61)
    for key,(m,_) in materials.items(): m.name='LF_Suit_'+key

def clamp(x): return max(0.,min(1.,x))
def smooth(x):
    t=clamp(x)
    return t*t*(3.-2.*t)
def easing(x,a,b): return smooth((x-a)/(b-a))

def blend(first,second,at,axis,span):
    # Project onto a single bend plane, independent of circumferential radius.
    def weights(p):
        t=easing((p-at).dot(axis),-span,span)
        return [(first,1-t),(second,t)]
    return weights

def torso_weights(p):
    a=easing(p.z,1.034,1.169)
    b=easing(p.z,1.18,1.301)
    return [('Pelvis',1-a),('Spine',a-b),('Chest',b)]

class Piece(Batch):
    """A continuous deformable section or a rigid attachment at a bone."""
    def __init__(self,layer,binding):
        self.layer=layer
        self.binding=binding
        super().__init__(layer)
        pieces[layer].append(self)

    def bolt(self,p,n,r=.003,m='Metal',detail=False):
        if detail:
            self.turn(p,n,[(-.28*r,1.23*r),(.08*r,1.23*r),(.23*r,1.09*r)],'Gasket',10)
            self.turn(p,n,[(.11*r,r),(.47*r,r),(.58*r,.88*r),(.58*r,.45*r,'Well'),(.37*r,.42*r,'Well')],m,6,False)
        else:
            self.turn(p,n,[(-.12*r,r),(.27*r,r),(.4*r,.81*r)],m,6,False)

def assemble(rig):
    # Preserve the authored normals, UV islands and exact joint influences
    # across the join. Each layer can be toggled independently in Godot.
    for layer,sections in pieces.items():
        bundle=Batch(layer)
        b=bundle.target()
        bins=defaultdict(list)
        for part in sections:
            for width,buf in part.buffers.items():
                if width: buf.edge_round(width)
                if not buf.points: continue
                start=b.add(buf.points)
                offset=len(b.polys)
                b.polys.extend(tuple(i+start for i in ids) for ids in buf.polys)
                b.uv.update((i+offset,uv) for i,uv in buf.uv.items())
                b.colors.extend(buf.colors)
                b.smooth.extend(buf.smooth)
                if isinstance(part.binding,str):
                    bins[(part.binding,1.)].extend(range(start,start+len(buf.points)))
                else:
                    for i,p in enumerate(buf.points):
                        weights=part.binding(V(p))
                        assert abs(sum(w for _,w in weights)-1.)<.0001
                        for key,w in weights:
                            if w>.00001: bins[(key,round(w,5))].append(start+i)
            part.buffers.clear()
        ob=bundle.finish()
        bound={}
        for (key,w),indices in bins.items():
            assert key in joints
            if key not in bound: bound[key]=ob.vertex_groups.new(name=key)
            bound[key].add(indices,w,'REPLACE')
        mod=ob.modifiers.new('Pressure suit skeleton','ARMATURE')
        mod.object=rig
        ob.parent=rig
        objects[layer]=ob
        print('SKIN',layer,len(ob.data.vertices),sum(len(p.vertices)-2 for p in ob.data.polygons),flush=True)
    bpy.context.view_layer.update()

def cross_section(axis,ref):
    u=V(ref)-axis*axis.dot(ref)
    if u.length<.03:
        u=Y-axis*axis.y
    u.normalize()
    return u,axis.cross(u).normalized()

def loft(b,rings,m,n=28,ref=X,shape=1.,warp=None,caps=True,mask=None,axis=None,phase=0):
    """Sweep elliptical or eased rectangular rings along an anatomical path.

    Each row is a centre point and two radii, optionally a material and curve
    exponent. A callback adds local seams, diagonal wrinkling or toe curvature.
    """
    target=b.target()
    loc=[V(row[0]) for row in rings]
    inks=[row[3] if len(row)>3 and row[3] else m for row in rings]
    count=len(rings)
    shell=[]
    refs=V(ref)
    heights=[0.]
    for i,row in enumerate(rings):
        p=loc[i]
        if i: heights.append(heights[-1]+(p-loc[i-1]).length)
        norm=(loc[min(i+1,count-1)]-loc[max(0,i-1)]).normalized() if axis is None else V(axis).normalized()
        u,v=cross_section(norm,refs)
        refs=u
        degree=row[4] if len(row)>4 else shape
        pts=[]
        for j in range(n):
            a=2*pi*j/n+phase
            x,y=cos(a),sin(a)
            spoke=u*copysign(abs(x)**degree,x)*row[1]+v*copysign(abs(y)**degree,y)*row[2]
            pt=p+spoke
            if warp: pt=warp(i,a,pt,p,spoke,norm)
            pts.append(pt)
        shell.append(pts)
    start=target.add([p for row in shell for p in row])
    if caps:
        target.face(range(start+n-1,start-1,-1),inks[0])
        target.face(range(start+(count-1)*n,start+count*n),inks[-1])
    circum=2*pi*sum((r[1]+r[2])/2 for r in rings)/count
    for i in range(count-1):
        j0=start+n*i
        for j in range(n):
            a=j0+j
            d=j0+(j+1)%n
            ink=mask(i,j,inks[i]) if mask else inks[i]
            if not ink: continue
            scale=materials[ink][1]
            texture=[(s*circum/(scale*n),heights[t]/scale) for s,t in [(j,i),(j+1,i),(j+1,i+1),(j,i+1)]]
            target.face((a,d,d+n,a+n),ink,True,texture)
    return shell

def oval(b,p,ru,rv,rn,m,f=PLAN,n=20,rows=12,shape=1.):
    p=V(p)
    profile=[]
    for i in range(rows+1):
        a=pi*(i/rows-.5)*.967
        profile.append((p+f[2]*(rn*copysign(abs(sin(a))**shape,sin(a))),ru*cos(a)**shape,rv*cos(a)**shape))
    return loft(b,profile,m,n=n,ref=f[0],shape=shape)

def ring(b,p,n,r,w,m,bead=.0015,count=24):
    d=w*.5
    t=min(bead,w*.32)
    b.turn(p,n,[(-d,r-t),(-d+t,r),(.5*d,r),(d,r-t)],m,count)

def cord(b,path,r,m,n=6,close=False):
    pts=[V(a) for a in path]
    if close: pts=pts+[pts[0]]
    # Use parallel transported frames so long diagonal seams do not flip.
    first=(pts[1]-pts[0]).normalized()
    ref=Z if abs(first.z)<.88 else X
    loft(b,[(p,r,r) for p in pts],m,n,ref,caps=not close)

def fasteners(b,p,f,w,h,r=.00225,m='Metal',detail=False):
    for i in SIDES:
        for j in SIDES:
            b.bolt(local(p,f,w*i*.5,h*j*.5),f[2],r,m,detail)

def module(b,p,f,w,h,d,a=.007,m='Guard',inside='Well',r=.0014):
    b.box(p,(w,h,d),m,a,r,f)
    centre=p+f[2]*(d*.5+.00055)
    b.box(centre,(w-a*1.88,h-a*1.88,.003),inside,a*.56,r*.73,f)
    return centre+f[2]*.00155

def stitches(b,path,m='Dyneema',r=.00093,pitch=.009):
    pts=list(map(V,path))
    for a,c in zip(pts,pts[1:]):
        length=(c-a).length
        run=max(1,round(length/pitch))
        for j in range(run):
            b.shaft(a.lerp(c,(j+.18)/run),a.lerp(c,(j+.77)/run),r,m,4,smooth=False)

def tape(b,origin,axis,r,span,m,n=24):
    b.turn(origin,axis,[(-span*.5,r*.974),(-span*.447,r),(span*.447,r),(span*.5,r*.974)],m,n)

def seam_loop(b,shell,row,r=.0015,ink='Canvas'):
    cord(b,shell[row],r,ink,6,True)

def toggle(b,p,f,w,h):
    # Recessed central strap release. Hook and crossbar are separate solids.
    b.box(p,(w,h,.009),'Gasket',.003,.001,f)
    b.bezel(p+f[2]*.006,w*.94,h*.94,.005,.004,.0028,'Metal',f,.0007)
    b.box(p+f[2]*.008,(w*.65,h*.668,.006),'Oxide',.002,.0008,f)
    b.box(p+f[2]*.012,(w*.454,h*.24,.003),'RolePaint',.0008,.00045,f)
