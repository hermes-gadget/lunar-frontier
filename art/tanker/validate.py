"""Probe all moving bodies against every solid at each sampled pose."""
from shipkit import *

def cuboid(lo,hi):
    corners=[(x,y,z) for x in (lo[0],hi[0]) for y in (lo[1],hi[1]) for z in (lo[2],hi[2])]
    body=BVHTree.FromPolygons(corners,[(0,1,3,2),(4,6,7,5),(0,2,6,4),(1,5,7,3),(0,4,5,1),(2,3,7,6)])
    return body,V(lo),V(hi)

def validate(key,parts,steps):
    assert steps>=1
    clearance={}
    if key=='tanker':
        clearance['Insertion']=cuboid((-6.1,-.9,3.20001),(-2.60,.9,4.74999))
        for name,z in [('Hydrogen',9.08),('Oxygen',5.54)]:
            clearance[name]=cuboid((4.20001,-.305,z-.305),(6.1,.305,z+.305))
        clearance['Bore']=cuboid((-5.,-5.,14.60001),(5.,5.,15.30))
    fixed={}
    moving={}
    warnings={}
    def probe(p,vertices,mesh,aperture=False):
        lo,hi=[V(tuple(op(q[i] for q in vertices) for i in range(3))) for op in (min,max)]
        for tag,(volume,a,b) in clearance.items():
            if tag=='Insertion' and p.name=='CargoShutter' and not aperture: continue
            if any(lo[i]>b[i] or hi[i]<a[i] for i in range(3)): continue
            if mesh.overlap(volume) or any(all(a[i]<q[i]<b[i] for i in range(3)) for q in vertices):
                warnings[(tag,p.name)]=[list(lo),list(hi)]
        floor=-.247 if p.name.startswith('CaptureLatch') else -.00001
        assert lo.z>=floor,(p.name,lo)
        for j in (0,1):
            assert abs(lo[j])<=SIZES[key][j]/2+.00001 and abs(hi[j])<=SIZES[key][j]/2+.00001,(p.name,lo,hi)
        return lo,hi
    for p in parts:
        mesh=p.obj.data
        mesh.calc_loop_triangles()
        faces=[tuple(t.vertices) for t in mesh.loop_triangles]
        if p.drive:
            moving[p]=([v.co.copy() for v in mesh.vertices],faces)
        else:
            verts=[p.obj.matrix_world@v.co for v in mesh.vertices]
            bvh=BVHTree.FromPolygons(verts,faces,all_triangles=True)
            fixed[p.name]=(bvh,*probe(p,verts,bvh))
    from cameras import VIEWS
    def point(p): return V((p[0],-p[2],p[1]))
    for tag,record in VIEWS[key].items():
        eye=point(record['position_m'])
        direction=(point(record['aim_m'])-eye).normalized()
        mount=next(p for p in parts if p.name==record['mount'])
        assert (mount.origin-eye).length<.0001,(key,tag,mount.origin,eye)
        assert (mount.socket[2]-direction).length<.0001
        for name,(bvh,lo,hi) in fixed.items():
            q,_,_,dist=bvh.ray_cast(eye,direction,1.08)
            assert q is None,(key,tag,'blocked',name,q,dist)
    if key=='tanker':
        bare=[p.name for p in parts if p.stage=='Keel' and not p.drive]
        for stage in ['Engine','OxygenTank','HydrogenTank','Guidance','Transfer','Adapter']:
            # At least one structural joint must tie this delivery directly to
            # the bare frame. Other modules may be missing in any order.
            members=[p.name for p in parts if p.stage==stage and not p.drive]
            joints=[(n,k) for n in members for k in bare if fixed[n][0].overlap(fixed[k][0])]
            print('HARDPOINT',stage,joints,flush=True)
            assert any(n==stage for n,k in joints),stage
    if key=='halcyon':
        for name in ('Harbour','Habitat','ThrustFrame','WingLeft','WingRight'):
            assert fixed[name][0].overlap(fixed['Spine'][0]),name
        fixed['TankerNose']=harrier()
        assert len(moving)==4
        assert all(p.name.startswith('CaptureLatch') for p in moving)
        assert all(min(q.z for q in points)+p.origin.z>0. for p,(points,faces) in moving.items())
    for j in range(steps+1):
        obstacles=fixed.copy()
        for p,(local_points,faces) in moving.items():
            actuate(p,j/steps)
            transform=Matrix.Translation(p.obj.location)@p.obj.rotation_euler.to_matrix().to_4x4()
            verts=[transform@q for q in local_points]
            bvh=BVHTree.FromPolygons(verts,faces,all_triangles=True)
            lo,hi=probe(p,verts,bvh,j==steps)
            for name,(other,a,b) in obstacles.items():
                if any(lo[i]>b[i] or hi[i]<a[i] for i in range(3)): continue
                hits=bvh.overlap(other)
                if hits:
                    src=[[round(x,4) for x in verts[v]] for v in faces[hits[0][0]]]
                    warnings.setdefault((p.name,name),(j,len(hits),src))
            obstacles[p.name]=(bvh,lo,hi)
        if not moving: break
    for p in moving: actuate(p,0.)
    bpy.context.view_layer.update()
    for problem,detail in warnings.items(): print('CONTACT',problem,detail,flush=True)
    assert not warnings,'Check overlap diagnostics.'
    print('CLEAR',key,steps+1,'poses',len(moving),'moving assemblies',flush=True)


def harrier():
    """The real tanker nose in contact pose, translated down 10 μm so the
    coincident face isn't reported as an intersection by the BVH."""
    from publish import read_glb
    import numpy as np
    path=RUNTIME/'tanker.glb'
    if not path.exists(): path=SCRATCH/'proof/tanker.glb'
    gl,chunk=read_glb(path)
    def fetch(i):
        acc=gl['accessors'][i]
        view=gl['bufferViews'][acc['bufferView']]
        size={'SCALAR':1,'VEC3':3}[acc['type']]
        dtype=np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[acc['componentType']])
        start=8+view.get('byteOffset',0)+acc.get('byteOffset',0)
        return np.ndarray((acc['count'],size),dtype,chunk,offset=start,
            strides=(view.get('byteStride',size*dtype.itemsize),dtype.itemsize))
    faces=[]
    vs=[]
    for g in gl['nodes']:
        pivot=g.get('translation',[0,0,0])
        delta=np.array(pivot,dtype=np.float64)
        delta[1]+=.22 if g['name']=='CaptureRing' else 0.
        for primitive in gl['meshes'][g['mesh']]['primitives']:
            q=fetch(primitive['attributes']['POSITION'])+delta
            if q[:,1].max()<14.: continue
            q[:,1]-=14.60001
            tri=fetch(primitive['indices']).astype(np.int32).reshape(-1,3)
            faces.extend((tri+len(vs)).tolist())
            vs.extend(np.column_stack((q[:,0],-q[:,2],q[:,1])).tolist())
    assert vs and abs(max(v[2] for v in vs)+.00001)<.000002
    return (BVHTree.FromPolygons(vs,faces,all_triangles=True),V((-6,-6,-16)),V((6,6,-.000006)))
