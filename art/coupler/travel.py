"""Verify spline-free sliding and roller motion against the published receivers."""
from link import *
from publish import read_glb
import struct


def glb_collar(key, name):
    h,raw=read_glb(RUNTIME/(key+'.glb'))
    assert raw[4:8]==b'BIN\x00'
    raw=memoryview(raw)[8:]
    node=next(node for node in h['nodes'] if node['name']==name)
    assert not node.get('rotation') and not node.get('scale')
    vertices=[]
    indices=[]
    def vector(index,fmt):
        a=h['accessors'][index]
        v=h['bufferViews'][a['bufferView']]
        start=v.get('byteOffset',0)+a.get('byteOffset',0)
        stride=v.get('byteStride',struct.calcsize(fmt))
        return [struct.unpack_from(fmt,raw,start+i*stride) for i in range(a['count'])]
    for face in h['meshes'][node['mesh']]['primitives']:
        base=len(vertices)
        vertices.extend(pose(p) for p in vector(face['attributes']['POSITION'],'<3f'))
        unit=h['accessors'][face['indices']]['componentType']
        ix=[base+i for (i,) in vector(face['indices'],{5123:'<H',5125:'<I'}[unit])]
        indices.extend(ix[i:i+3] for i in range(0,len(ix),3))
    return BVHTree.FromPolygons(vertices,indices,all_triangles=True)


def geometry(part):
    m=part.obj.data
    m.calc_loop_triangles()
    return [v.co.copy() for v in m.vertices], [tuple(t.vertices) for t in m.loop_triangles]


def validate(parts):
    ref={p.name:p for p in parts}
    forms={p.name:geometry(p) for p in parts}

    def bvh(name, stroke=0., spin=0., epsilon=0.):
        p=ref[name]
        translation=p.origin.copy()+Z*epsilon
        rot=Matrix.Identity(3)
        if hasattr(p,'travel'):
            translation+=p.travel*stroke
        if hasattr(p,'angle'):
            rot=Matrix.Rotation(spin*p.angle,3,p.axis)
        vertices,ix=forms[name]
        world=[translation+rot@v for v in vertices]
        return BVHTree.FromPolygons(world,ix,all_triangles=True)

    host=glb_collar('halcyon',HOST)
    incoming=glb_collar('tanker',VISITOR)
    stable={name:bvh(name) for name in ('Receiver','Acquisition','Verified','FlightPlate')}
    issues=[]
    def check(a,b,trees):
        hits=trees[a].overlap(trees[b])
        if not hits:
            return
        idx=hits[0][0]
        vertices,faces=forms[a]
        points=[ref[a].origin+vertices[i] for i in faces[idx]]
        label=(a,b)
        if label not in issues:
            print('Clash',label,len(hits),'at',tuple(round(x,5) for x in sum(points,V())/3.),flush=True)
            by_finish={}
            mesh=ref[a].obj.data
            for first,_ in hits:
                material=mesh.materials[mesh.loop_triangles[first].material_index].name
                point=ref[a].origin+sum([vertices[i] for i in faces[first]],V())/3.
                by_finish.setdefault(material,[]).append(point)
            for key,pts in by_finish.items():
                print(key,len(pts),[[round(fn(k),5) for k in zip(*pts)] for fn in (min,max)],flush=True)
            issues.append(label)
    for name in stable:
        ring=host if ref[name].stage==HOST else incoming
        check(name,'collar',dict(stable,collar=ring))
        opposite=incoming if ref[name].stage==HOST else host
        check(name,'guest',dict(stable,guest=opposite))
        for other in stable:
            if ref[name].stage!=ref[other].stage:
                check(name,other,stable)
    stat=dict(stable,DockRing=host, CaptureRing=incoming)
    for i in range(21):
        turns=i/20
        for _,key,_ in LINES:
            arms=[key+'Stage'+str(j) for j in (1,2,3)]
            for j,(stroke,spin) in enumerate(((turns,0.),(1.,turns))):
                # Allow ten micrometres at the common end-contact plane.
                poses={k:bvh(k,stroke,spin,.00001) for k in arms}
                all_trees=dict(stat,**poses)
                for m,a in enumerate(arms):
                    if j and m: continue
                    for b in list(stat)+arms[m+1:]:
                        check(a,b,all_trees)
            for suffix in ('Tens','Ones'):
                name=key+suffix
                tree=bvh(name,0,turns)
                for b in ('Receiver','Acquisition'):
                    check(name,b,dict(stat,**{name:tree}))
    assert not issues,issues
    print('Port 01. 21 translation stops, 21 angular stops and 21 roller stops clear.',flush=True)
