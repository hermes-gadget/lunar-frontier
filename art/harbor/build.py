"""Publish the optional, rigged D01 retrofit as a single depot-local scene."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
import json,sys,tempfile
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
OUT=HERE.parents[1]/'assets'/'harbor'
STUDY=Path(tempfile.gettempdir())/'lf-art'/'harbor'
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'freight')]
from works import fab,common,materials,setup,inspect
import kinematics as movement
import portal,hoist,receipt


def build(study):
    source,target=(STUDY,STUDY) if study else (HERE,OUT)
    source.mkdir(parents=True,exist_ok=True)
    target.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.name='Harbor / Side lift'
    scene.unit_settings.system='METRIC'
    coll=bpy.data.collections.new('D01 side lift')
    scene.collection.children.link(coll)
    materials.PALETTE.update({'indigo':('334956',.448,.107,'paint',1.015)})
    setup()
    portal.build()
    hoist.build()
    receipt.build()
    meshes=fab.finish(coll)
    for key,p in movement.SOCKETS.items():
        empty=bpy.data.objects.new(key,None)
        empty.location=movement.blender(p)
        empty.empty_display_type='PLAIN_AXES'
        empty.empty_display_size=.102
        coll.objects.link(empty)
    for group in (bpy.data.materials,bpy.data.images):
        for item in list(group):
            if not item.users:
                group.remove(item)
    scene['coordinates']='Parent beneath the Harbor depot root. Forward +Y in Blender, -Z in Godot.'
    scene['runtime_rig']=json.dumps(common.MOVES)
    bpy.context.view_layer.update()
    vertices=[obj.matrix_basis @ Vector(c) for obj in meshes for c in obj.bound_box]
    points=[(v.x,v.z,-v.y) for v in vertices]
    bounds=[[round(op(p[i] for p in points),6) for i in range(3)] for op in (min,max)]
    bpy.ops.wm.save_as_mainfile(filepath=str(source/'handler.blend'),compress=True,check_existing=False)
    for obj in meshes:
        caps=obj.modifiers.new('Export end caps','TRIANGULATE')
        caps.min_vertices=5
        caps.ngon_method='CLIP'
    path=target/'handler.glb'
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,
        export_tangents=True,export_normals=True,export_apply=True,export_texcoords=True,
        export_materials='EXPORT',export_animations=False,export_extras=True,
        export_lights=False,export_cameras=False,check_existing=False,use_selection=False,
        export_image_format='AUTO')
    if 'FINISHED' not in result:
        raise RuntimeError('Unable to export D01 lift')
    stats=inspect(path)
    assert set(common.MOVES)|set(movement.SOCKETS)|{'Crane','TransferLive'}==set(stats['nodes'])
    info=dict(model='handler',glb='assets/harbor/handler.glb',source='art/harbor/handler.blend',
              generator='art/harbor/build.py',metres_per_unit=1,blender=bpy.app.version_string,
              provenance='Original truss, stock shutter, spreader geometry, marks and coating maps.',
              godot_aabb=bounds,godot_markers=list(movement.SOCKETS),
              sha256=sha256(path.read_bytes()).hexdigest(),
              motion=common.MOVES,handling=movement.contract(),mesh=stats)
    path.with_suffix('.json').write_text(json.dumps(info,indent=2)+'\n')
    print('Complete D01 lift',stats['triangles'],'triangles',stats['surfaces'],'surfaces',
          stats['bytes'],'bytes',bounds,flush=True)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    build(args.study)
