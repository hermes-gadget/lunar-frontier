"""Profile export, service clearance checks and editable masters."""
import json,shutil,tempfile
from mathutils.bvhtree import BVHTree
from legacy import *
from sites import SITES
from archive import write_one
from publish import digest,read_glb

def tree(p):
    mesh=p.obj.data
    return BVHTree.FromPolygons([p.obj.matrix_world@v.co for v in mesh.vertices],
            [f.vertices[:] for f in mesh.polygons])

def validate(parts,key,steps):
    look={p.name:p for p in parts}
    assert {'Survey','Recorder','Sample','Indicator','Stand'}==set(ANCHORS)
    assert min(len(CONTACTS),len(SHAPES))>=3
    for rec in CONTACTS:
        if rec.get('node'): assert rec['node'] in look
    still={p:tree(p) for p in parts if p.name not in DRIVES}
    door=look['ServiceHatch']
    cart=look['SampleCassette']
    # The moving hinge sleeves share a shaft. Check the actual triangle
    # sweep outside that mechanical bearing, including all other members.
    def overlap(p,b,other,q):
        hits=b.overlap(other)
        if p is door:
            faces=door.obj.data.polygons
            hits=[(a,b) for a,b in hits if
                any(hypot(door.obj.data.vertices[v].co.y,door.obj.data.vertices[v].co.z)>.089
                    for v in faces[a].vertices)]
        if p.name.startswith('Dish') and q.name=='Bearings':
            mesh=p.obj.data
            def axle(face):
                return all(abs(mesh.vertices[v].co.x)>.945 and
                        hypot(mesh.vertices[v].co.y,mesh.vertices[v].co.z)<.13
                        for v in mesh.polygons[face].vertices)
            hits=[(a,b) for a,b in hits if not axle(a)]
        return len(hits)
    assert not tree(door).overlap(tree(cart))
    failures=[]
    for p,other in [(door,cart),(cart,door)]+[(p,None) for p in parts if p.name.startswith('Dish')]:
        stops=still.copy()
        if other: stops[other]=tree(other)
        for j in range(steps+1):
            drive(p,j/steps)
            bpy.context.view_layer.update()
            active=tree(p)
            for q,static in stops.items():
                # The axle itself is continuous, so only the dish reflects
                # into the space above the static bearing.
                count=overlap(p,active,static,q)
                if count:
                    failures.append((p.name,q.name,j,count))
        if p is not door: drive(p,0.)
    drive(door,0.)
    bpy.context.view_layer.update()
    if failures:
        print('INTERFERENCE',failures[:4],failures[-4:],flush=True)
        assert not failures
    print('CLEAR',key,steps+1,'samples per drive',flush=True)

def single(mesh):
    pigment=mesh.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='CORNER')
    for poly in mesh.polygons:
        tint=mesh.materials[poly.material_index].diffuse_color[:]
        for i in poly.loop_indices: pigment.data[i].color=tint
        poly.material_index=0
    mat=bpy.data.materials.new('LF_Survey_Profile')
    mat.use_nodes=True
    mat.use_backface_culling=True
    graph=mat.node_tree
    bs=graph.nodes.get('Principled BSDF')
    bs.inputs['Metallic'].default_value=.267
    bs.inputs['Roughness'].default_value=.492
    node=graph.nodes.new('ShaderNodeVertexColor')
    node.layer_name='Pigment'
    graph.links.new(node.outputs['Color'],bs.inputs['Base Color'])
    mesh.materials.clear()
    mesh.materials.append(mat)
    mesh.update()

def export_far(path,p,tri):
    bpy.ops.object.select_all(action='DESELECT')
    p.obj.select_set(True)
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_materials='EXPORT',
        use_selection=True,export_image_format='AUTO',export_texcoords=False,export_normals=True,export_tangents=False,
        export_yup=True,export_animations=False,export_cameras=False,export_lights=False,export_apply=True)
    assert 'FINISHED' in result
    h,_=read_glb(path)
    assert len(h['nodes'])==len(h['meshes'])==len(h['meshes'][0]['primitives'])==1
    prim=h['meshes'][0]['primitives'][0]
    assert 'COLOR_0' in prim['attributes']
    assert not h.get('images') and not h['buffers'][0].get('uri')
    assert h['accessors'][prim['indices']]['count']==tri*3
    return {'asset':'assets/relics/'+path.name,'sha256':digest(path),'bytes':path.stat().st_size,
            'triangles':tri,'surfaces':1}

def publish(key,assembly,parts,args,model,collection,bounds):
    validate(parts,key,args.steps)
    far=assembly.proxy()
    name,code=NAMES[key]
    stem=name.lower()
    tri=collection(name.title()+' • Approach',[far])
    single(far.obj.data)
    print('PROFILE',tri,bounds([far]),flush=True)
    if not (args.publish or args.proof): return
    assert tri<9000
    output=RUNTIME if args.publish else SCRATCH/'proof'
    output.mkdir(exist_ok=True,parents=True)
    master=SOURCE if args.publish else output
    with tempfile.TemporaryDirectory(prefix='lf_site_') as tmp:
        glb=Path(tmp)/f'{key}.glb'
        distant=Path(tmp)/f'{key}_far.glb'
        desc=write_one(key,model,glb)
        profile=export_far(distant,far,tri)
        desc.update({'asset':'assets/relics/'+glb.name,'profile':profile,
            'name':name.title(),'vehicle':code,'source':'art/relics/'+stem+'.blend',
            'generator':'art/relics/build.py','blender':bpy.app.version_string,
            'provenance':'Original Lunar Frontier models, pigments, engineering signage and survey marks. Rasterized DejaVu lettering.',
            'coordinates':'Godot metres. +Y up, -Z forward. Fit at the local ground origin and apply yaw in radians.',
            'keepout_xz_m':[0.,0.,*SIZES[key]],'site':SITES[key],
            'anchors':ANCHORS,'contacts':CONTACTS,'collision':SHAPES,'drives':DRIVES,'sweep_samples':args.steps+1})
        bpy.ops.object.select_all(action='DESELECT')
        far.obj.hide_set(True)
        far.obj.hide_render=True
        bpy.ops.file.pack_all()
        temp=master/('_'+stem+'.blend')
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(temp),compress=True,relative_remap=True)
        desc['source_bytes']=temp.stat().st_size
        assert desc['source_bytes']<50*1024**2
        temp.replace(master/(stem+'.blend'))
        for file in (glb,distant):
            stage=output/(file.name+'.stage')
            shutil.copyfile(file,stage)
            stage.replace(output/file.name)
        (output/(key+'.json')).write_text(json.dumps(desc,indent=2)+'\n')
