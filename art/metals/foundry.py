"""Blender entry point for six mineral carriers, two finishing cells and a turnout."""
from argparse import ArgumentParser
from pathlib import Path
from importlib import import_module
import bpy
import json,sys,tempfile
from mathutils import Vector

HERE=Path(__file__).resolve().parent
EXPORT=HERE.parents[1]/'assets'/'metals'
STUDY=Path(tempfile.gettempdir())/'lf-art'/'metals'
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'industry'),str(HERE.parent/'habitat')]
import fabricate,common,materials,distant
from generate import inspect
from metallurgy import setup,contract,PALETTES,reset

FREIGHT=list(PALETTES)
CELLS=['smelter','assembler','junction']
MODELS=FREIGHT+[n+'_far' for n in FREIGHT]+CELLS


def build(model,args):
    print('Building',model,flush=True)
    src,folder=(STUDY,STUDY) if args.study else (HERE,EXPORT)
    src.mkdir(parents=True,exist_ok=True)
    folder.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.name='Materials / '+model
    scene.unit_settings.system='METRIC'
    scene.unit_settings.scale_length=1
    coll=bpy.data.collections.new(model.title())
    scene.collection.children.link(coll)
    far=model.endswith('_far')
    reset()
    setup(far)
    if model in CELLS:
        import_module(model).build()
    else:
        import_module('freight').pallet(model.removesuffix('_far'),far)
    meshes=fabricate.finish(coll)
    if far:
        distant.coat(meshes)
    for key,p in common.MARKERS.items():
        assert key not in bpy.data.objects,key
        marker=bpy.data.objects.new(key,None)
        marker.location=p
        marker.empty_display_type='PLAIN_AXES'
        marker.empty_display_size=.082
        coll.objects.link(marker)
    for group in (bpy.data.materials,bpy.data.images):
        for item in list(group):
            if not item.users:
                group.remove(item)
    scene['runtime_rig']=json.dumps(common.MOVES,ensure_ascii=False)
    scene['axes']='Metres, Z up, +Y face. Through track runs from -X to +X.'
    bpy.context.view_layer.update()
    corners=[obj.matrix_basis @ Vector(v) for obj in meshes for v in obj.bound_box]
    coords=[(p.x,p.z,-p.y) for p in corners]
    bounds=[[round(op(p[i] for p in coords),6) for i in range(3)] for op in [min,max]]
    bpy.ops.wm.save_as_mainfile(filepath=str(src/(model+'.blend')),compress=True,check_existing=False)
    for obj in meshes:
        tri=obj.modifiers.new('Export end caps','TRIANGULATE')
        tri.min_vertices=5
        tri.ngon_method='CLIP'
    path=folder/(model+'.glb')
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,
        export_normals=True,export_tangents=True,export_apply=True,export_texcoords=True,
        export_materials='EXPORT',export_vertex_color='MATERIAL',export_animations=False,
        export_extras=True,export_lights=False,export_cameras=False,
        use_selection=False,export_image_format='AUTO',check_existing=False)
    if 'FINISHED' not in result:
        raise RuntimeError('GLB export failed for '+model)
    stats=inspect(path)
    assert set(common.MARKERS).issubset(stats['nodes'])
    assert set(common.MOVES).issubset(stats['nodes'])
    meta=dict(model=model,glb='assets/metals/'+model+'.glb',source='art/metals/'+model+'.blend',
        generator='art/metals/foundry.py',blender=bpy.app.version_string,metres_per_unit=1,
        provenance='Original fabricated geometry, stroke stencils and seeded PBR maps. No external artwork.',
        lod=('Single vertex-colour surface for distant instancing.' if far else
             'Attach '+model+'_far.glb at the same point for distant instancing.' if model in FREIGHT else
             'Full resolution. Additional LODs depend on import settings.'),
        godot_aabb=bounds,godot_markers=list(common.MARKERS),motion=common.MOVES,
        mesh=stats,**contract(model,stats['nodes']))
    path.with_suffix('.json').write_text(json.dumps(meta,indent=2,ensure_ascii=False)+'\n')
    print('Complete',model,stats['triangles'],'triangles',stats['bytes'],'bytes',bounds,flush=True)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--asset',choices=MODELS,nargs='+',default=MODELS)
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    for model in args.asset:
        build(model,args)
