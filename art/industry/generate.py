"""Build the complete modular rail and processing family in a clean Blender file."""
from argparse import ArgumentParser
from pathlib import Path
from importlib import import_module
from math import pi
import json,sys,tempfile,struct
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
WORKSHOP=HERE.parent/'habitat'
OUTPUT=HERE.parents[1]/'assets'/'industry'
TEMP=Path(tempfile.gettempdir())/'lf-art'/'industry'
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(WORKSHOP)]
import fabricate,materials,common

MODELS={'rail':'track','sled':'track','ore':'cargo','ice':'cargo','cassette':'cargo',
        'digger':'digger','press':'press'}
MODELS.update({key+'_far':'distant' for key in ('rail','sled','ore','ice','cassette')})
MODELS.update({'digger_'+key:'identity' for key in ('ice','silica','ilmenite')})


def inspect(path):
    with path.open('rb') as stream:
        magic,version,size,length,fmt=struct.unpack('<4sIII4s',stream.read(20))
        assert magic==b'glTF' and version==2 and fmt==b'JSON' and size==path.stat().st_size
        glb=json.loads(stream.read(length))
    parts=[p for m in glb['meshes'] for p in m['primitives']]
    assert all({'POSITION','NORMAL','TANGENT','TEXCOORD_0'}.issubset(p['attributes']) for p in parts)
    if path.stem.endswith('_far'):
        assert all('COLOR_0' in p['attributes'] for p in parts)
    else:
        assert all('baseColorFactor' in m['pbrMetallicRoughness'] for m in glb['materials'])
    assert all('bufferView' in im for im in glb.get('images',[]))
    access=glb['accessors']
    return dict(bytes=size,triangles=sum(access[p['indices']]['count']//3 for p in parts),
        vertices=sum(access[p['attributes']['POSITION']]['count'] for p in parts),
        nodes={n['name']:list(round(v,6) for v in n.get('translation',[0,0,0])) for n in glb['nodes']},
        surfaces=len(parts),materials=len(glb['materials']),
        normal_mapped_materials=sum('normalTexture' in m for m in glb['materials']),
        embedded_1024_png=[im['name'] for im in glb.get('images',[])])


def build(model,args):
    print('Building',model,flush=True)
    src,out=(TEMP,TEMP) if args.study else (HERE,OUTPUT)
    src.mkdir(parents=True,exist_ok=True)
    out.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.name='Industrial line — '+model
    scene.unit_settings.system='METRIC'
    scene.unit_settings.scale_length=1
    coll=bpy.data.collections.new(model.title())
    scene.collection.children.link(coll)
    distant=MODELS[model]=='distant'
    tiles={} if distant or MODELS[model]=='identity' else materials.maps()
    for pair in tiles.values():
        for item in pair:
            item.name=item.name.replace('Hearth_','LFI_')
    materials.finish(tiles)
    common.fixed()
    mod=import_module(MODELS[model])
    getattr(mod,model)()
    meshes=fabricate.finish(coll)
    if distant:
        mod.coat(meshes)
    for name,position in common.MARKERS.items():
        node=bpy.data.objects.new(name,None)
        node.location=position
        node.empty_display_type='PLAIN_AXES'
        node.empty_display_size=.086
        coll.objects.link(node)
    for mat in list(bpy.data.materials):
        if not mat.users:
            bpy.data.materials.remove(mat)
    for item in list(bpy.data.images):
        if not item.users:
            bpy.data.images.remove(item)
    bpy.context.view_layer.update()
    points=[o.matrix_basis @ Vector(v) for o in meshes for v in o.bound_box]
    points=[(p.x,p.z,-p.y) for p in points]
    aabb=[[round(op(p[k] for p in points),5) for k in range(3)] for op in (min,max)]
    scene['unit']='1 metre. Travel along +Y on the track and +X through machines.'
    scene['runtime_rig']=json.dumps(common.MOVES,ensure_ascii=False)
    bpy.ops.wm.save_as_mainfile(filepath=str(src/(model+'.blend')),compress=True,check_existing=False)
    for obj in meshes:
        tri=obj.modifiers.new('Export caps','TRIANGULATE')
        tri.min_vertices=5
        tri.ngon_method='CLIP'
    path=out/(model+'.glb')
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',
        export_yup=True,export_tangents=True,export_normals=True,export_apply=True,
        export_texcoords=True,export_materials='EXPORT',export_animations=False,
        export_extras=True,export_lights=False,export_cameras=False,
        export_image_format='AUTO',use_selection=False,check_existing=False)
    if 'FINISHED' not in result:
        raise RuntimeError('GLB export failed for '+model)
    metrics=inspect(path)
    manifest=dict(model=model,glb='assets/industry/'+model+'.glb',
        source='art/industry/'+model+'.blend',generator='art/industry/generate.py',
        provenance='Original procedural solids, sections, UVs, stencils and seeded coating maps. No external assets.',
        blender=bpy.app.version_string,metres_per_unit=1,
        lod=('Independent single-surface distant mesh groups for MultiMesh.' if distant else
            'Full-detail geometry. Use '+model+'_far.glb for distant instances.' if model+'_far' in MODELS else
            'Full-resolution source. Additional LODs depend on Godot import.'),
        godot_aabb=aabb,godot_markers=list(common.MARKERS),motion=common.MOVES,mesh=metrics)
    (out/(model+'.json')).write_text(json.dumps(manifest,indent=2,ensure_ascii=False)+'\n')
    print('Complete',model,aabb,metrics['triangles'],'triangles',metrics['bytes'],'bytes',flush=True)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--asset',nargs='+',choices=MODELS,default=list(MODELS))
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    for model in args.asset:
        build(model,args)
