"""Publish one self-contained runtime model per installation and one source."""
from fieldkit import *
from publish import read_glb, write_glb, digest
import tempfile, shutil

def describe(g):
    record={'name':g.name,'parent':g.parent.name if g.parent else None,
            'pivot_m':godot(g.obj.matrix_world.translation),
            'position_local_m':godot(g.obj.location)}
    if g.motion: record['control']=g.motion
    if g.socket:
        kind,xyz,out=g.socket
        record['socket']={'kind':kind,'position_m':godot(xyz),'outward':godot(out)}
    return record

def write_one(key,model,path):
    bpy.ops.object.select_all(action='DESELECT')
    names={}
    for part in model['parts']:
        part.obj.select_set(True)
        names[part.obj.name]=part.name
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_materials='EXPORT',
        use_selection=True,export_image_format='AUTO',export_texcoords=True,export_normals=True,export_tangents=True,
        export_yup=True,export_animations=False,export_cameras=False,export_lights=False,export_apply=True)
    assert 'FINISHED' in result
    h,payload=read_glb(path)
    assert set(n['name'] for n in h['nodes'])==set(names)
    for node in h['nodes']:
        node['name']=names[node['name']]
        h['meshes'][node['mesh']]['name']=node['name']
    # A single sampler/image pair can be reused by multiple ceramic variants.
    textures=[]
    indices={}
    for i,t in enumerate(h['textures']):
        if t not in textures: textures.append(t)
        indices[i]=textures.index(t)
    h['textures']=textures
    for m in h['materials']:
        base=m['pbrMetallicRoughness']
        master=bpy.data.materials[m['name']]
        if m['name']=='LF_Field_stencil':
            m['alphaMode']='MASK'
            m['alphaCutoff']=.48
        if 'baseColorTexture' in base:
            base['baseColorFactor']=[round(q,7) for q in master.diffuse_color]
        base['metallicFactor']=round(master.metallic,6)
        if 'metallicRoughnessTexture' in base: base['roughnessFactor']=1.
        for info in (m,base):
            for label,value in info.items():
                if label.endswith('Texture'):
                    value['index']=indices[value['index']]
    primitives=[p for mesh in h['meshes'] for p in mesh['primitives']]
    assert all({'TANGENT','NORMAL','TEXCOORD_0'}<=set(p['attributes']) for p in primitives)
    assert all('bufferView' in img and 'uri' not in img for img in h['images'])
    assert not h['buffers'][0].get('uri')
    tri=sum(h['accessors'][p['indices']]['count']//3 for p in primitives)
    assert tri==model['tri']
    write_glb(path,h,payload)
    assert path.stat().st_size < 50*1024**2
    lo,hi=model['lo'],model['hi']
    result={'asset':f'assets/works/{key}.glb','sha256':digest(path),'bytes':path.stat().st_size,
        'footprint_xz_m':model['footprint'],
        'min_xyz_m':[lo[0],lo[2],-hi[1]],'max_xyz_m':[hi[0],hi[2],-lo[1]],
        'triangles':tri,'meshes':len(h['meshes']),'surfaces':len(primitives),'materials':len(h['materials']),
        'maps':{i['name']:list(bpy.data.images[i['name']+'.png'].size) for i in h['images']},
        'nodes':[describe(g) for g in model['parts']]}
    print('PUBLISHED',key,tri,path.stat().st_size,flush=True)
    return result

def release(catalog):
    OUTPUT.mkdir(exist_ok=True,parents=True)
    desc={'source':'art/works/field_utilities.blend','generator':'art/works/build.py',
          'blender':bpy.app.version_string,
          'coordinates':'Godot metres, up +Y, controls toward -Z. Positive X is the depot transport direction.',
          'origin':'Original Lunar Frontier models, mechanical assemblies, wafer pattern, signage and PBR maps. DejaVu Sans and Mono rasterized labels.',
          'lod':'Full authored meshes. Generate secondary mesh LOD during import.',
          'models':{}}
    with tempfile.TemporaryDirectory(prefix='lf_field_') as tmp:
        for key,model in catalog.items():
            desc['models'][key]=write_one(key,model,Path(tmp)/f'{key}.glb')
        bpy.ops.object.select_all(action='DESELECT')
        # Studio arrangement only. Runtime geometry is at each base datum.
        for key,datum in [('solar',(-3.8,2.6,0)),('battery',(-3.8,-2.6,0)),('mast',(3.8,2.6,0)),('depot',(3.8,-2.6,0))]:
            root=bpy.data.objects.new(key.title()+'Datum',None)
            root.empty_display_type='PLAIN_AXES'
            root.empty_display_size=.438
            catalog[key]['collection'].objects.link(root)
            root.location=datum
            for part in catalog[key]['parts']:
                if not part.parent: part.obj.parent=root
        bpy.context.view_layer.update()
        bpy.ops.file.pack_all()
        stage=HERE/'_field_utilities.blend'
        bpy.ops.wm.save_as_mainfile(filepath=str(stage),compress=True,relative_remap=True)
        assert stage.stat().st_size<50*1024**2
        desc['source_bytes']=stage.stat().st_size
        stage.replace(HERE/'field_utilities.blend')
        for key,model in catalog.items():
            for part in model['parts']:
                if not part.parent: part.obj.parent=None
            stage=OUTPUT/f'{key}.stage'
            shutil.copyfile(Path(tmp)/f'{key}.glb',stage)
            stage.replace(OUTPUT/f'{key}.glb')
        (OUTPUT/'manifest.json').write_text(json.dumps(desc,indent=2)+'\n')
