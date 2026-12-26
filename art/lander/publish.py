"""Pack an editable source and publish only a self-contained glTF 2.0 binary."""
import hashlib, struct, shutil, json, tempfile
from tooling import *

NAME='shearwater_07'
def read_glb(path):
    data=path.read_bytes()
    magic,version,total,jsize,jtag=struct.unpack_from('<4sIII4s',data,0)
    assert magic==b'glTF' and version==2 and total==len(data) and jtag==b'JSON'
    return json.loads(data[20:20+jsize]),data[20+jsize:]

def write_glb(path,head,chunk):
    body=json.dumps(head,separators=(',',':')).encode()
    body+=b' '*(-len(body)%4)
    path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,20+len(body)+len(chunk),len(body),b'JSON')+body+chunk)

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def export(groups,total):
    bpy.context.view_layer.update()
    src=SRC/(NAME+'.blend')
    runtime=DEST/(NAME+'.glb')
    DEST.mkdir(exist_ok=True,parents=True)
    stage=SRC/('_'+NAME+'.blend')
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(stage),compress=True,relative_remap=True)
    stage.replace(src)
    with tempfile.TemporaryDirectory(prefix='lf_shearwater_') as tmp:
        path=Path(tmp)/runtime.name
        result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_materials='EXPORT',
            export_image_format='AUTO',export_texcoords=True,export_normals=True,export_tangents=True,
            export_yup=True,export_animations=False,export_cameras=False,export_lights=False,export_apply=True)
        assert 'FINISHED' in result
        head,chunk=read_glb(path)
        mats={m.name:m for m in bpy.data.materials}
        for material in head['materials']:
            key=material['name']
            block=material['pbrMetallicRoughness']
            # Explicitly carry plain factors even if the exporter simplifies the
            # multiply or non-color packed roughness branches differently.
            if key=='SW07_stencil':
                material['alphaMode']='MASK'
                material['alphaCutoff']=.48
            if 'baseColorTexture' in block and key not in ('SW07_stencil','SW07_mfd'):
                block['baseColorFactor']=[round(x,7) for x in mats[key].diffuse_color]
            block['metallicFactor']=round(mats[key].metallic,6)
            if 'metallicRoughnessTexture' in block: block['roughnessFactor']=1.0
            print('SURFACE',key,block,flush=True)
        write_glb(path,head,chunk)
        assert path.stat().st_size < 50*1024**2 and src.stat().st_size < 50*1024**2
        assert all('bufferView' in img and 'uri' not in img for img in head['images'])
        assert all({'TEXCOORD_0','NORMAL','TANGENT'} <= set(p['attributes']) for m in head['meshes'] for p in m['primitives'])
        assert {g.name for g in groups}=={n['name'] for n in head['nodes']}
        tri=sum(head['accessors'][p['indices']]['count']//3 for m in head['meshes'] for p in m['primitives'])
        desc={
            'id':NAME,'units':'metres','forward_godot':[0,0,-1],
            'authorship':'Original Lunar Frontier procedural meshes, texture fields, crest and displays. DejaVu Sans rasterized lettering.',
            'source':'art/lander/shearwater_07.blend','generator':'art/lander/build.py',
            'blender_version':bpy.app.version_string,'source_bytes':src.stat().st_size,
            'runtime':'assets/lander/shearwater_07.glb','runtime_bytes':path.stat().st_size,'sha256':digest(path),
            'source_triangles':total,'runtime_triangles':tri,
            'runtime_meshes':len(head['meshes']),'materials':len(head['materials']),
            'lod':'Full authoring geometry. Enable Godot mesh LOD during import, preserve the hero view for close approach.',
            'textures':{i.name:list(i.size) for i in images.values()},
            'embedded_images':len(head['images']),
            'nodes':[{ 'name':g.name, 'parent':g.parent.name if g.parent else None,
                'godot_pivot_m':[round(g.origin.x,4),round(g.origin.z,4),round(-g.origin.y,4)],
                'source_triangles':sum(len(p.vertices)-2 for p in g.obj.data.polygons)}
                for g in groups],
        }
        print('ARCHIVE',desc['source_bytes'],desc['runtime_bytes'],desc['runtime_triangles'],flush=True)
        stage=runtime.with_suffix('.stage')
        shutil.copyfile(path,stage)
        stage.replace(runtime)
        (DEST/'manifest.json').write_text(json.dumps(desc,indent=2)+'\n')
