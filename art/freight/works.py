"""Publish the P09 cryoplant and A04 road exchange as independent masters."""
from argparse import ArgumentParser
from importlib import import_module
from pathlib import Path
import json,sys,tempfile
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
OUT=HERE.parents[1]/'assets'/'freight'
STUDY=Path(tempfile.gettempdir())/'lf-art'/'freight'
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE)]+[str(HERE.parent/name) for name in ('metals','industry','habitat')]
import fabricate as fab
import common,materials,metallurgy,rig
from generate import inspect

MODELS=['cold','dispatch']


def setup():
    materials.PALETTE.update({
        'frost':('C6E4E8',.781,.019,'mineral',4.79),
        'hoar':('E8F4F8',.862,.025,'mineral',5.17),
        'perlite':('D3DDD9',.611,.031,'paint',1.319),
        'cryogen':('A1EBFF',.34,.012,'',1,2.913),
        'oxy':('269376',.378,.107,'paint',1.187),
        'oxy_light':('65F9C6',.329,.023,'',1.,2.185),
        'hydro':('8450B9',.348,.091,'paint',1.087),
        'hydro_light':('DDA5FF',.326,.019,'',1.,2.321),
        'rad':('3B4855',.279,.798,'metal',1.095),
        'satin':('A7B4C7',.374,.839,'metal',1.128),
        'teal':('256470',.411,.114,'paint',.928),
        'coal':('202D3A',.396,.106,'paint',1.128),
        'cerulean':('3494B5',.43,.106,'paint',.983),
        'parking':('48545B',.63,.069,'paint',.686),
        'lane':('FFD373',.492,.106,'paint',1.121),
        'guide':('98EEFF',.331,.08,'',1.,1.721),
    })
    metallurgy.reset()
    metallurgy.setup(False)


def data(model,positions):
    if model=='cold':
        return metallurgy.contract(model,positions)
    names=['RailIn','RailStation','RailOut']
    assert set(metallurgy.STATES).issubset(positions)
    return dict(rail_ports={k:positions[k] for k in names},operating_states=metallurgy.STATES,
                axes=metallurgy.MOTIONS,godot_collision_boxes=metallurgy.PROXIES,
                handling=rig.contract())


def build(model,study):
    folder,target=(STUDY,STUDY) if study else (HERE,OUT)
    folder.mkdir(parents=True,exist_ok=True)
    target.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.name='Freight / '+model
    scene.unit_settings.system='METRIC'
    coll=bpy.data.collections.new(model.title())
    scene.collection.children.link(coll)
    print('Building',model,flush=True)
    setup()
    import_module(model).build()
    meshes=fab.finish(coll)
    for key,p in common.MARKERS.items():
        assert key not in bpy.data.objects,key
        empty=bpy.data.objects.new(key,None)
        empty.location=p
        empty.empty_display_type='PLAIN_AXES'
        empty.empty_display_size=.107
        coll.objects.link(empty)
    for group in (bpy.data.materials,bpy.data.images):
        for item in list(group):
            if not item.users:
                group.remove(item)
    scene['runtime_rig']=json.dumps(common.MOVES)
    scene['coordinates']='Z up. Forward +Y in Blender corresponds to -Z in Godot.'
    bpy.context.view_layer.update()
    corners=[obj.matrix_basis @ Vector(v) for obj in meshes for v in obj.bound_box]
    coords=[(p.x,p.z,-p.y) for p in corners]
    bounds=[[round(op(p[i] for p in coords),6) for i in range(3)] for op in [min,max]]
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
    assert set(common.MARKERS).issubset(stats['nodes'])
    assert set(common.MOVES).issubset(stats['nodes'])
    info=dict(model=model,glb='assets/freight/'+model+'.glb',source='art/freight/'+model+'.blend',
        generator='art/freight/works.py',blender=bpy.app.version_string,metres_per_unit=1,
        provenance='Original fabricated geometry, stroke signage and seeded PBR material maps.',
        godot_aabb=bounds,godot_markers=list(common.MARKERS),motion=common.MOVES,
        mesh=stats,**data(model,stats['nodes']))
    path.with_suffix('.json').write_text(json.dumps(info,indent=2)+'\n')
    print('Complete',model,stats['triangles'],'triangles',stats['bytes'],'bytes',bounds,flush=True)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--asset',nargs='+',choices=MODELS,default=MODELS)
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    for name in args.asset:
        build(name,args.study)
