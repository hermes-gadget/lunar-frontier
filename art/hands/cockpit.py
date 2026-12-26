"""Inspection against the actual Kestrel model. Never used for export."""
from handkit import *
from pilot_grip import AXIS,UP,DRIVER,ZERO,TILT,sample
from probe import SkinProbe
from mathutils.bvhtree import BVHTree
import numpy as np
import struct


def triangles(path,component):
    source=path.read_bytes()
    n=struct.unpack_from('<I',source,12)[0]
    doc=json.loads(source[20:n+20])
    buf=source[n+28:]
    def array(i):
        a=doc['accessors'][i]
        b=doc['bufferViews'][a['bufferView']]
        point=b.get('byteOffset',0)+a.get('byteOffset',0)
        item={'SCALAR':1,'VEC3':3}[a['type']]
        fmt={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
        return np.frombuffer(buf,dtype=fmt,count=item*a['count'],offset=point).reshape(-1,3)
    node=next(k for k in doc['nodes'] if k['name']==component)
    assert set(node)=={'name','mesh'},node
    for p in doc['meshes'][node['mesh']]['primitives']:
        xyz=array(p['attributes']['POSITION'])
        points=xyz[:,[0,2,1]]*np.array([1.,-1.,1.])-np.array(DRIVER)
        yield doc['materials'][p['material']],points,array(p['indices'])


def mock(component='HandController'):
    # Pull the true inspection mesh into memory after baking the hands.
    geo=bpy.data.meshes.new('Control study')
    points=[]
    faces=[]
    slots=[]
    data=triangles(HERE.parents[1]/'assets/rover/kestrel_s6.glb',component)
    for mat_,xyz,loop in data:
        i=len(geo.materials)
        m=bpy.data.materials.new(mat_['name'])
        base=mat_['pbrMetallicRoughness']
        m.diffuse_color=base.get('baseColorFactor',[1.,1.,1.,1.])
        m.roughness=.43
        geo.materials.append(m)
        faces.extend((loop+len(points)).tolist())
        points.extend(xyz)
        slots.extend([i]*len(loop))
    geo.from_pydata(points,[],faces)
    geo.polygons.foreach_set("material_index",slots)
    geo.update()
    mockup=bpy.data.objects.new('Yoke study',geo)
    bpy.context.collection.objects.link(mockup)
    return mockup


def transform(clip,u):
    angle=TILT*(1.-2.*u) if clip=='Yoke' else 0.
    return Matrix.Translation(ZERO)@Matrix.Rotation(angle,4,AXIS)@Matrix.Translation(-ZERO)


def inspect(controls):
    gloves=objects['Gauntlets']
    sleeve=objects['Pressure']
    views=[(k,SkinProbe(k)) for k in (gloves,sleeve,objects['SeatHarness'])]
    obstacles={}
    for component in ('PilotSeat','CommandDeck','Console','PressureLiner'):
        verts=[]
        cells=[]
        for mat_,xyz,indices in triangles(HERE.parents[1]/'assets/rover/kestrel_s6.glb',component):
            cells.extend((indices.astype(np.uint32)+len(verts)).tolist())
            verts.extend(xyz)
        obstacles[component]=BVHTree.FromPolygons(verts,cells,all_triangles=True)
    control_faces=[tuple(p.vertices) for p in controls.data.polygons]
    control_points=[v.co.copy() for v in controls.data.vertices]
    for clip,u in [('Yoke',i/8) for i in range(9)]+[('Rockers',1.)]:
        p=sample(clip,u)
        mat=transform(clip,u)
        wheel=BVHTree.FromPolygons([mat@pt for pt in control_points],control_faces,all_triangles=True)
        for s in SIDES:
            f=name(s,'Forearm')
            h=name(s,'Hand')
            arm=p.rot[f]@joints[f].axis
            hand=p.rot[h]@joints[h].axis
            print('DRIVE',clip,u,h,'reach',round(p.reach[name(s,'Arm')],3),
                  'wrist',round(arm.angle(hand)*180/pi,2),'elbow',tuple(round(x,3) for x in p.points[f]),
                  'thumb',tuple(round(x,3) for x in p.transform(name(s,'Thumb3'),end(s,'Thumb3'))),flush=True)
        bump=[]
        for ob,probes in views:
            points=probes.position(p)
            ob.data.calc_loop_triangles()
            indices=[tuple(t.vertices) for t in ob.data.loop_triangles]
            tree=BVHTree.FromPolygons(points,indices,all_triangles=True)
            overlap=tree.overlap(wheel)
            hits=set(t for i,j in overlap for t in indices[i])
            depths=defaultdict(float)
            for idx in hits:
                pt=V(points[idx])
                q,norm,face,d=wheel.find_nearest(pt)
                if (pt-q).dot(norm)>=0: continue
                v=ob.data.vertices[idx]
                key=ob.vertex_groups[max(v.groups,key=lambda x:x.weight).group].name
                depths[key]=max(d*1000,depths[key])
            for key,barrier in obstacles.items():
                contact=tree.overlap(barrier)
                if contact:
                    # The folded seat belt lies under the worn harness. Its
                    # stowed release and a compressed cushion touch the suit.
                    assert key=='PilotSeat' and ob.name=='SeatHarness', (key,ob.name,clip,u)
                    problem=points[[i for a,_ in contact for i in indices[a]]]
                    print('CLEARANCE',ob.name,key,len(contact),problem.min(axis=0).round(3),
                          problem.max(axis=0).round(3),flush=True)
            if ob==objects['SeatHarness']:
                for key,barrier in bump:
                    contact=tree.overlap(barrier)
                    problem=points[[i for a,_ in contact for i in indices[a]]]
                    problem=problem[(problem[:,2]<-.50)&(problem[:,1]>.05)]
                    for s in (-1,1):
                        side=problem[problem[:,0]*s>0]
                        assert len(side)==0, ('Knee catches sleeve',s,key,len(side),clip,u)
            else: bump.append((ob.name,tree))
            if ob==gloves: glove_tree=tree
            print('TOUCH',ob.name,len(overlap),{key:round(value,2) for key,value in depths.items()},flush=True)
            assert not (ob==sleeve and overlap), 'Yoke catches forearm'
            assert not (ob.name=='SeatHarness' and overlap), 'Yoke cable catches knee'
            assert max(depths.values(),default=0.) < 2.,'Check grip intersection'

        top=ZERO+X*.206+UP*.097+AXIS*.0575
        contact=glove_tree.find_nearest(mat@top)[3]*1000
        print('BUTTON',round(contact,2),flush=True)
        if clip=='Rockers': assert contact<1.0,'Unseated thumb button'
