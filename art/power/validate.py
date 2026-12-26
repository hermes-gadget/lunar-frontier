"""Footprint, channel keep-out and swept volume inspection."""
from powerkit import *

def corners(v):
    return [(round(min(p[i] for p in v),6),round(max(p[i] for p in v),6)) for i in range(3)]

def enclosed(key,v):
    a,b=SIZES[key]
    bounds=corners(v)
    assert bounds[0][0]>=-.5*a-.00001 and bounds[0][1]<=a*.5+.00001,(key,'X',bounds)
    assert bounds[1][0]>=-.5*b-.00001 and bounds[1][1]<=b*.5+.00001,(key,'Z',bounds)
    assert bounds[2][0]>=-.00001,(key,'floor',bounds)
    return bounds

def checked_mesh(v,f):
    return BVHTree.FromPolygons(v,f,all_triangles=True)

def extend_angular_envelope(drives,envelope):
    """Bound continuous Y-axis rotation, including peaks between BVH poses."""
    for part,faces,verts in drives:
        assert part.axis=='Y'
        # In Blender's x,z plane, positive rotation about Y decreases the
        # polar angle. Endpoints are included by the discrete inspection.
        low,high=sorted((0.,-part.travel))
        for pt in verts:
            radius=hypot(pt.x,pt.z)
            if not radius: continue
            start=low+atan2(pt.z,pt.x)
            for j in range(4):
                if (j*pi/2-start)%(2*pi)>high-low+1e-10: continue
                axis=(j%2)*2
                extreme=part.origin[axis]+(radius if j<2 else -radius)
                lo,hi=envelope[axis]
                envelope[axis]=(min(lo,extreme),max(hi,extreme))
    return [(round(lo,6),round(hi,6)) for lo,hi in envelope]

def validate(key,parts,samples):
    fixed={}
    drives=[]
    all_points=[]
    if key=='cell':
        through=BVHTree.FromPolygons([(s*2.54,t*.65,h) for s in SIDES for t in SIDES for h in (1.051,2.5)],
          [(0,1,3,2),(4,6,7,5),(0,2,6,4),(1,5,7,3),(0,4,5,1),(2,3,7,6)])
        def clear(name,mesh,v):
            assert not through.overlap(mesh) and not any(abs(p.y)<.65 and 1.051<=p.z<=2.50 for p in v),name
    for part in parts:
        ob=part.obj
        ob.data.calc_loop_triangles()
        v=[ob.matrix_world@p.co for p in ob.data.vertices]
        all_points.extend(v)
        faces=[tuple(t.vertices) for t in ob.data.loop_triangles]
        if part.parent:
            # Rigid lens mounts are authored on the leaf. Sweep their triangles
            # with the same transformation in the same BVH as the host body.
            assert hasattr(part.parent,'drive')
            _,host_faces,host_verts=next(d for d in drives if d[0] is part.parent)
            host_faces.extend(tuple(i+len(host_verts) for i in f) for f in faces)
            host_verts.extend(p-part.parent.origin for p in v)
        elif hasattr(part,'drive'):
            drives.append((part,faces,[p.co.copy() for p in ob.data.vertices]))
        else:
            fixed[part.name]=checked_mesh(v,faces)
            if key=='cell': clear(part.name,fixed[part.name],v)
    box=enclosed(key,all_points)
    assert abs(box[2][0])<.0001
    envelope=box[:]
    assert drives,key
    for j in range(samples+1):
        progress=j/samples
        checks=fixed.copy()
        for part,f,v in drives:
            matrix=Matrix.Translation(part.origin)@Matrix.Rotation(progress*part.travel,4,part.axis)
            points=[matrix@p for p in v]
            bounds=enclosed(key,points)
            envelope=[(min(a,c),max(b,d)) for (a,b),(c,d) in zip(bounds,envelope)]
            mover=checked_mesh(points,f)
            if key=='cell': clear(part.name,mover,points)
            for name,target in checks.items():
                hits=mover.overlap(target)
                if hits:
                    src=[tuple(round(x,4) for x in points[i]) for i in f[hits[0][0]]]
                    raise ValueError(f'{key} pose {j} overlap {part.name} with {name}, {len(hits)} pairs at {src}')
            checks[part.name]=mover
    envelope=extend_angular_envelope(drives,envelope)
    assert enclosed(key,list(zip(*envelope)))==envelope
    print('SWEEP',key,samples+1,'steps',len(drives),'drives',envelope,flush=True)
    return box,envelope
