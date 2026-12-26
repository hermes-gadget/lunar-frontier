"""Build S13 as one game asset and three independently editable kit sections."""
from argparse import ArgumentParser
from pathlib import Path
from mathutils import Vector
import json,tempfile,sys
import bpy

HERE=Path(__file__).resolve().parent
OUT=HERE.parents[1]/'assets'/'overpass'
STUDY=Path(tempfile.gettempdir())/'lf-art'/'overpass'
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'freight'),str(HERE.parent/'launchpad')]
import works
from works import fab,materials,common,metallurgy,inspect
import route,trackway,piers,drives,span,hardware,batch
from common import marker

SECTIONS={
    'inbound':(-15.,['RailLeft','LandingLeft','PowerPort','OperatorPanel','OperatorStand','StatusLamp']),
    'span':(0.,['RailStation','TrafficA','TrafficB','Walkway']),
    'outbound':(15.,['LandingRight','RailRight']),
}


def shape(segment):
    for key in SECTIONS[segment][1]:
        marker(key,route.blender(route.PORTS[key]))
    trackway.build(segment)
    if segment=='span':
        span.build()
    else:
        piers.build(segment)
        drives.build(segment)


def library(root,segment,objects):
    """Write a true scene with only that section and its packed dependencies."""
    path=root/(segment+'.blend')
    scene=bpy.data.scenes.new('S13 / '+segment)
    scene.unit_settings.system='METRIC'
    scene['assembly_centre_x']=offset=SECTIONS[segment][0]
    try:
        for obj in objects:
            scene.collection.objects.link(obj)
            obj.location.x-=offset
        scene.view_layers[0].update()
        bpy.data.libraries.write(str(path),{scene},fake_user=True,compress=True)
    finally:
        for obj in objects:
            obj.location.x+=offset
        bpy.data.scenes.remove(scene)
    with bpy.data.libraries.load(str(path),link=False) as (src,_):
        assert set(src.objects)=={obj.name for obj in objects},path
        assert len(src.scenes)==1
    print('Kit source',path,len(objects),'objects',flush=True)


def export(path,meshes):
    for obj in meshes:
        tri=obj.modifiers.new('Export end caps','TRIANGULATE')
        tri.min_vertices=5
        tri.ngon_method='CLIP'
    bpy.context.view_layer.update()
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,
        export_normals=True,export_tangents=True,export_apply=True,export_texcoords=True,
        export_materials='EXPORT',export_animations=False,export_extras=True,
        export_lights=False,export_cameras=False,use_selection=False,
        export_image_format='AUTO',check_existing=False)
    if 'FINISHED' not in result:
        raise RuntimeError('Could not export S13')
    for obj in meshes:
        obj.modifiers.clear()
    return inspect(path)


def build(study,with_kit,reference):
    folder,dst=(STUDY,STUDY) if study else (HERE,OUT)
    folder.mkdir(exist_ok=True,parents=True)
    dst.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.name='S13 / Overpass'
    scene.unit_settings.system='METRIC'
    hardware.LIGHTS.clear()
    materials.PALETTE.update({
        'indigo':('354F60',.426,.12,'paint',.893),
        'apricot':('D4A355',.417,.14,'paint',1.183),
        'warm':('FFE6BB',.293,.021,'',1.,3.02),
    })
    print('Building S13',flush=True)
    works.setup()
    sections={}
    for segment in SECTIONS:
        keys=set(fab.BATCHES)|set(common.MARKERS)
        shape(segment)
        sections[segment]=sorted((set(fab.BATCHES)|set(common.MARKERS))-keys)
    temporary=bpy.data.collections.new('Shop')
    scene.collection.children.link(temporary)
    meshes=fab.finish(temporary)
    for key,p in common.MARKERS.items():
        assert key not in bpy.data.objects,key
        empty=bpy.data.objects.new(key,None)
        empty.location=p
        empty.empty_display_type='PLAIN_AXES'
        empty.empty_display_size=.153
        temporary.objects.link(empty)
    for segment,keys in sections.items():
        col=bpy.data.collections.new(segment.title())
        scene.collection.children.link(col)
        for key in keys:
            obj=temporary.objects[key]
            col.objects.link(obj)
            temporary.objects.unlink(obj)
    assert len(temporary.objects)==0
    bpy.data.collections.remove(temporary)
    for bank in (bpy.data.materials,bpy.data.images):
        for item in list(bank):
            if not item.users:
                bank.remove(item)
    scene['runtime_rig']=json.dumps(common.MOVES)
    scene['coordinates']='Blender Z up, metres, +Y toward Godot -Z.'
    scene['travel_m']=route.TRAVEL
    bpy.context.view_layer.update()
    corners=[obj.matrix_basis @ Vector(v) for obj in meshes for v in obj.bound_box]
    points=[(v.x,v.z,-v.y) for v in corners]
    bounds=[[round(op(p[i] for p in points),6) for i in range(3)] for op in (min,max)]
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/'overpass.blend'),compress=True,check_existing=False)
    if with_kit:
        for segment,keys in sections.items():
            library(folder,segment,[bpy.data.objects[key] for key in keys])
    STUDY.mkdir(exist_ok=True,parents=True)
    controls=set(metallurgy.MOTIONS)|set(metallurgy.STATES)
    with tempfile.TemporaryDirectory(dir=STUDY) as temp:
        raw=(STUDY if reference else Path(temp))/'unjoined.glb'
        original=export(raw,meshes)
        packed=batch.pack(raw,controls)
    path=dst/'overpass.glb'
    path.write_bytes(packed)
    stats=inspect(path)
    assert stats['triangles']==original['triangles']
    assert set(common.MARKERS).issubset(stats['nodes'])
    assert set(common.MOVES)==set(metallurgy.MOTIONS)
    assert set(common.MOVES).issubset(stats['nodes'])
    assert set(metallurgy.STATES).issubset(stats['nodes'])
    info=dict(model='overpass',glb='assets/overpass/overpass.glb',source='art/overpass/overpass.blend',
              generator='art/overpass/build.py',blender=bpy.app.version_string,metres_per_unit=1,
              provenance='Original crossing, stroke markings and seeded PBR material maps.',
              godot_aabb=bounds,godot_markers=list(common.MARKERS),motion=common.MOVES,
              axes=metallurgy.MOTIONS,operating_states=metallurgy.STATES,
              godot_collision_boxes=metallurgy.PROXIES,lights=hardware.LIGHTS,
              rail_ports={k:stats['nodes'][k] for k in ('RailLeft','RailStation','RailRight')},
              handling=route.contract(),mesh=stats,
              kit={s:dict(source='art/overpass/'+s+'.blend',x=SECTIONS[s][0],nodes=keys)
                   for s,keys in sections.items()})
    path.with_suffix('.json').write_text(json.dumps(info,indent=2)+'\n')
    print('Complete S13',stats['triangles'],'triangles',stats['bytes'],'bytes',bounds,flush=True)


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--study',action='store_true')
    parser.add_argument('--no-kit',action='store_true')
    parser.add_argument('--reference',action='store_true')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    build(args.study,not args.no_kit,args.reference)
