"""Pack editable O11 masters and self-contained GLBs, preserving local rig axes."""
from argparse import ArgumentParser
from pathlib import Path
from math import radians
from hashlib import sha256
import json,sys,tempfile
import bpy

HERE=Path(__file__).resolve().parent
OUT=HERE.parents[1]/'assets'/'meridian'
STUDY=Path(tempfile.gettempdir())/'lf-art'/'meridian'
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'freight')]
from works import fab,common,materials,metallurgy,setup,inspect
import blueprint as plan


def finish(asset):
    materials.PALETTE.update({
        'nightcell':('1B2B47',.217,.31),
        'indigocell':('262C4C',.205,.27),
        'bluecell':('1C3555',.227,.31),
        'gate':('497194',.278,.45),
        'contact':('BD9561',.257,.53),
        'trace':('58647A',.409,.36),
        'legend':('E5EBDD',.477,.021,'',1.,.148),
        'power_badge':('E46825',.43,.069,'',1.,.213),
        'data_badge':('3D9D9E',.43,.069,'',1.,.213),
        'opticblue':('197A9C',.073,.22),
        'opticdark':('0D234A',.065,.36),
        'crystalwhite':('D1FFFF',.074,.16),
        'indigo':('344F60',.479,.086,'paint',.953),
        'finblade':('405468',.512,.39,'metal',1.271),
        'solar':('2A4B71',.252,.23),
        'solar2':('32486B',.244,.28),
        'goldfoil':('B77E36',.544,.365),
    })
    if asset=='relay':
        materials.PALETTE.update({
            'perlite':('D3DDD9',.516,.074),
            'coal':('202D3A',.396,.106),
            'satin':('A7B4C7',.374,.839),
        })
        metallurgy.reset()
        metallurgy.setup(True)
    else:
        setup()
    for key in ('nightcell','indigocell','bluecell','opticblue','opticdark','solar','solar2'):
        shader=fab.MATERIALS[key].node_tree.nodes.get('Principled BSDF')
        shader.inputs['Coat Weight'].default_value=.309
        shader.inputs['Coat Roughness'].default_value=.123


def geometry(asset):
    if asset=='receiver':
        import aperture,footing,yoke
        footing.build()
        yoke.build()
        aperture.build()
        return dict(Elevation='Azimuth',YokeMarks='Azimuth',
                    FaceMarks='Elevation',Sightline='Elevation',GuideCamera='Elevation')
    import relay
    relay.build()
    return dict(TransmitOptic='Steering')


def rig(asset,parents):
    nodes=bpy.data.objects
    # Keep coordinates in construction space until all local translations
    # are computed. This also avoids non-identity parent inverse matrices.
    raw={obj.name:obj.location.copy() for obj in nodes}
    for child,parent in parents.items():
        obj=nodes[child]
        obj.parent=nodes[parent]
        obj.location=raw[child]-raw[parent]
    if asset=='receiver':
        nodes['Elevation'].rotation_euler.x=radians(plan.PARK)


def build(asset,study):
    src,dst=(STUDY,STUDY) if study else (HERE,OUT)
    src.mkdir(parents=True,exist_ok=True)
    dst.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.name='Meridian / '+asset
    scene.unit_settings.system='METRIC'
    collection=bpy.data.collections.new(asset.title())
    scene.collection.children.link(collection)
    print('Building',asset,flush=True)
    finish(asset)
    parents=geometry(asset)
    meshes=fab.finish(collection)
    for key,p in common.MARKERS.items():
        assert key not in bpy.data.objects,key
        obj=bpy.data.objects.new(key,None)
        obj.location=p
        obj.empty_display_size=.091
        obj.empty_display_type='PLAIN_AXES'
        collection.objects.link(obj)
    rig(asset,parents)
    for db in (bpy.data.materials,bpy.data.images):
        for item in list(db):
            if not item.users:
                db.remove(item)
    scene['runtime_rig']=json.dumps(common.MOVES)
    scene['coordinates']='Z up, forward +Y corresponds to -Z in Godot. Metres.'
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(src/(asset+'.blend')),compress=True,check_existing=False)
    for obj in meshes:
        tri=obj.modifiers.new('Export end caps','TRIANGULATE')
        tri.min_vertices=5
        tri.ngon_method='CLIP'
    path=dst/(asset+'.glb')
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_yup=True,export_format='GLB',
        export_apply=True,export_normals=True,export_tangents=True,export_texcoords=True,
        export_materials='EXPORT',export_extras=True,export_animations=False,
        export_lights=False,export_cameras=False,export_image_format='AUTO',
        use_selection=False,check_existing=False)
    if 'FINISHED' not in result:
        raise RuntimeError('Export failed for '+asset)
    stats=inspect(path)
    assert set(common.MARKERS).issubset(stats['nodes'])
    assert set(common.MOVES).issubset(stats['nodes'])
    data=plan.receiver() if asset=='receiver' else plan.relay()
    info=dict(model=asset,glb='assets/meridian/'+path.name,
              source='art/meridian/'+asset+'.blend',generator='art/meridian/build.py',
              provenance='Original geometry, stroke signs and seeded coating textures.',
              blender=bpy.app.version_string,metres_per_unit=1,
              motion=common.MOVES,parents=parents,markers=list(common.MARKERS),
              sha256=sha256(path.read_bytes()).hexdigest(),mesh=stats,**data)
    import gauge
    info['measurements']=gauge.measure(path,info)
    path.with_suffix('.json').write_text(json.dumps(info,indent=2)+'\n')
    print('Complete',asset,stats['triangles'],'triangles',stats['surfaces'],'surfaces',
          stats['bytes'],'bytes',flush=True)


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--study',action='store_true')
    parser.add_argument('--asset',nargs='+',choices=['receiver','relay'],default=['receiver','relay'])
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    for name in args.asset:
        build(name,args.study)
