"""Publish the launch complex as separate editable masters and self-contained GLBs."""
from argparse import ArgumentParser
from pathlib import Path
from importlib import import_module
import json,tempfile,sys
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
STUDY=Path(tempfile.gettempdir())/'lf-art'/'launchpad'
OUT=HERE.parents[1]/'assets'/'launchpad'
MODELS=['launch','gallery']
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'freight')]
import works
import fabricate as fab
import common,materials,metallurgy
import flight,hardware
from generate import inspect


def prepare(model):
    hardware.LIGHTS.clear()
    materials.PALETTE.update({
        'indigo':('385266',.417,.11,'paint',.773),
        'fireclay':('A46B4B',.84,.03,'mineral',1.042),
        'scorch':('3F3837',.91,.03,'mineral',1.087),
        'magnesia':('B5AAA0',.87,.03,'mineral',1.214),
        'cenere':('797576',.83,.09,'mineral',1.442),
        'coolblock':('706F72',.84,.09,'mineral',1.24),
        'cinder':('775144',.87,.032,'mineral',1.21),
        'stack':('794437',.49,.12,'paint',1.472),
        'thermal':('DE8A36',.311,.59,'metal',1.998),
        'quilt':('C87F4D',.412,.383,'paint',2.307),
        'thermalgrey':('CDC9BE',.561,.168,'paint',1.694),
        'apricot':('DBA966',.54,.12,'paint',1.382),
        'marine':('416576',.471,.12,'paint',1.301),
        'cushion':('467877',.742,.021,'paint',2.91),
        'rangeviolet':('9A71DC',.528,.045),
        'rangejade':('149F95',.528,.045),
        'rangeamber':('F56024',.528,.045),
        'cutoff':('D62821',.328,.214,'paint',1.363),
        'display':('182935',.28,.023),
        'halo':('B7E7EE',.27,.04,'',1.,1.233),
        'alert':('FF6543',.24,.034,'',1.,2.78),
        'warm':('FFE8CD',.252,.024,'',1.,3.855),
        'optics':('83ACB8',.086,.227),
    })
    works.setup()
    mat=fab.MATERIALS['optics']
    mat.surface_render_method='BLENDED'
    mat.use_backface_culling=False
    mat.diffuse_color=(*mat.diffuse_color[:3],.115)
    bs=mat.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Alpha'].default_value=.115
    bs.inputs['IOR'].default_value=1.469
    bs.inputs['Coat Weight'].default_value=.304
    bs.inputs['Coat Roughness'].default_value=.087
    for key,p in (flight.L01 if model=='launch' else flight.G01).items():
        if model=='launch' and key=='OperatorPanel':
            continue
        common.marker(key,flight.blender(p))


def contract(model,stats):
    assert set(common.MARKERS).issubset(stats['nodes'])
    assert set(common.MOVES)==set(metallurgy.MOTIONS)
    assert set(common.MOVES).issubset(stats['nodes'])
    assert set(metallurgy.STATES).issubset(stats['nodes'])
    data=dict(godot_markers=list(common.MARKERS),motion=common.MOVES,mesh=stats,
              axes=metallurgy.MOTIONS,operating_states=metallurgy.STATES,
              godot_collision_boxes=metallurgy.PROXIES,lights=hardware.LIGHTS)
    if model=='launch':
        data['handling']=flight.launch_data()
        data['rail_ports']={key:stats['nodes'][key] for key in ('RailIn','RailStation','RailOut')}
    else:
        data['operating_states'].update(
            GalleryLight='Warm cabin light strips. Pair with CabinLightL and CabinLightR.',
            GalleryGuide='Warm lock light strips. Pair with LockLight.')
        data['access']=flight.gallery_data()
    return data


def build(model,study):
    folder,target=(STUDY,STUDY) if study else (HERE,OUT)
    folder.mkdir(exist_ok=True,parents=True)
    target.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.name='Ascent / '+model
    scene.unit_settings.system='METRIC'
    group=bpy.data.collections.new(model.title())
    scene.collection.children.link(group)
    print('Building',model,flush=True)
    prepare(model)
    import_module(model).build()
    meshes=fab.finish(group)
    for key,p in common.MARKERS.items():
        assert key not in bpy.data.objects,key
        empty=bpy.data.objects.new(key,None)
        empty.location=p
        empty.empty_display_type='PLAIN_AXES'
        empty.empty_display_size=.159
        group.objects.link(empty)
    for bank in (bpy.data.materials,bpy.data.images):
        for item in list(bank):
            if item.users==0:
                bank.remove(item)
    scene['runtime_rig']=json.dumps(common.MOVES)
    scene['coordinates']='Blender metres, Z up. +Y corresponds to Godot -Z.'
    bpy.context.view_layer.update()
    corners=[obj.matrix_basis @ Vector(v) for obj in meshes for v in obj.bound_box]
    points=[(p.x,p.z,-p.y) for p in corners]
    bounds=[[round(op(p[i] for p in points),6) for i in range(3)] for op in [min,max]]
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/(model+'.blend')),compress=True,check_existing=False)
    for obj in meshes:
        tri=obj.modifiers.new('Export end caps','TRIANGULATE')
        tri.min_vertices=5
        tri.ngon_method='CLIP'
    path=target/(model+'.glb')
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,
        export_normals=True,export_tangents=True,export_apply=True,export_texcoords=True,
        export_materials='EXPORT',export_animations=False,export_extras=True,
        export_lights=False,export_cameras=False,use_selection=False,
        export_image_format='AUTO',check_existing=False)
    if 'FINISHED' not in result:
        raise RuntimeError('Could not export '+model)
    stats=inspect(path)
    info=dict(model=model,glb='assets/launchpad/'+model+'.glb',source='art/launchpad/'+model+'.blend',
        generator='art/launchpad/site_build.py',blender=bpy.app.version_string,metres_per_unit=1,
        provenance='Original lunar launch facilities, stroke signage and seeded PBR material maps.',
        godot_aabb=bounds,**contract(model,stats))
    path.with_suffix('.json').write_text(json.dumps(info,indent=2)+'\n')
    print('Complete',model,stats['triangles'],'triangles',stats['bytes'],'bytes',bounds,flush=True)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--asset',choices=MODELS,nargs='+',default=MODELS)
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    for model in args.asset:
        build(model,args.study)
