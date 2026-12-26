"""Rebuild one or both original Hearth modules from the procedural workshop."""
from argparse import ArgumentParser
from pathlib import Path
import json, struct, sys, tempfile, time
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
OUTPUT=ROOT/'assets'/'habitat'
TEMP=Path(tempfile.gettempdir())/'lf-art'/'habitat'
sys.path.insert(0,str(HERE))
sys.dont_write_bytecode=True
import fabricate
import finish
import hull
import yard


def point(name, xyz, parent, radius=.09):
    obj=bpy.data.objects.new(name,None)
    obj.empty_display_type='PLAIN_AXES'
    obj.empty_display_size=radius
    obj.location=xyz
    parent.objects.link(obj)
    return obj


def shell_points(lock):
    if lock:
        return {
            'LockConnector':(0,-1.8,.9),'LockSill':(0,1.8,.9),'LockToe':(0,5.8,0),
            'LockCycle':(0,0,.9),'LockLightA':(0,-.79,3.41),'LockLightB':(0,.63,3.41),
            'LockLightApron':(0,2.19,3.263),'LockInnerKeypad':(1.516,1.218,2.19),
            'LockOuterKeypad':(-1.516,1.884,2.19),'LockExtraction':(1.39,.613,2.18),
        }
    return {
        'HabPortalFront':(0,5,.90),'HabPortalRear':(0,-5,.9),
        'HabStart':(0,2.13,.9),'HabLookout':(-1.74,1.17,.9),
        'HabLightA':(0,3.51,3.63),'HabLightB':(0,1.17,3.63),
        'HabLightC':(0,-1.17,3.63),'HabLightD':(0,-3.51,3.63),
        'HabKeypad':(1.516,4.415,2.19),'HabOuterKeypad':(-1.516,5.081,2.19),
        'HabRearKeypad':(-1.516,-4.415,2.19),'HabRearOuterKeypad':(1.516,-5.081,2.19),
        'HabBench':(2.11,-1.17,1.82),'HabBunk':(1.67,-3.51,1.668),
        'HabAirPanel':(1.85,3.208,1.627),'HabStoresPanel':(-1.89,-3.51,2.292),
        'HabLightBench':(2.135,-1.23,3.037),'HabLightBerth':(1.945,-3.44,2.834),
        'HabLightGalley':(-2.115,-1.196,3.037),
        'HabServicePort':(-3.45,-2.005,1.28),'HabServiceStarboard':(3.45,2.005,1.28),
    }


def bake_static(lock,objects):
    # All moving parts keep their original object spaces. Join only rigid
    # families so each shader is submitted once per hull or interior section.
    groups={
        'LockShell':('LockPressureJacket','LockHullFixtures','LockCompressionBands',
                     'LockOuterApron','LockLandingGear','LockRoof'),
        'LockInterior':('LockLandingDeck','LockOuterLining','LockVentilation',
                        'LockConsumables','LockDustModule'),
        'LockRamp':('LockRamp','RampRailPort','RampRailStarboard','RampTruss')
    } if lock else {
        'HabShell':('HabPressureJacket','HabHullFixtures','HabCompressionBands',
                    'HabFrontApron','HabRearApron','HabLandingGear','HabRadiators'),
        'HabInterior':('HabLandingDeck','HabVentilation','HabFrontLining','HabRearLining'),
        'HabFurniture':('HabBerth','HabStores','HabBenchFrame','HabGalley','HabNursery',
                        'HabSampleReturn','HabLifeSupport','HabFieldGear')
    }
    by_name={o.name:o for o in objects}
    for dest,names in groups.items():
        bpy.ops.object.select_all(action='DESELECT')
        selected=[by_name[n] for n in names if n in by_name]
        if not selected:
            continue
        for o in selected:
            assert o.location.length<1e-6
            o.select_set(True)
        first=selected[0]
        bpy.context.view_layer.objects.active=first
        if len(selected)>1:
            bpy.ops.object.join()
        first.name=dest
        first.data.name=dest+'_mesh'
    bpy.ops.object.select_all(action='DESELECT')
    return groups


def glb_metrics(path):
    with path.open('rb') as stream:
        magic,version,size,length,fmt=struct.unpack('<4sIII4s',stream.read(20))
        if magic!=b'glTF' or version!=2 or fmt!=b'JSON' or size!=path.stat().st_size:
            raise ValueError('Corrupt GLB')
        d=json.loads(stream.read(length))
    access=d['accessors']
    batches=[b for m in d['meshes'] for b in m['primitives']]
    assert all({'NORMAL','TANGENT','TEXCOORD_0'}.issubset(b['attributes']) for b in batches)
    assert all('bufferView' in im for im in d.get('images',[]))
    assert all('baseColorFactor' in m['pbrMetallicRoughness'] for m in d['materials'])
    return dict(bytes=size,triangles=sum(access[b['indices']]['count']//3 for b in batches),
                vertices=sum(access[b['attributes']['POSITION']]['count'] for b in batches),
                meshes=len(d['meshes']),surface_count=len(batches),materials=len(d['materials']),
                embedded_maps=len(d.get('images',[])),
                normal_mapped_materials=sum('normalTexture' in m for m in d['materials']),
                nodes=[a['name'] for a in d['nodes']])


def build(lock,args):
    start=time.monotonic()
    prefix='airlock' if lock else 'habitat'
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.name='L01 Seam airlock' if lock else 'H01 Hearth cabin'
    scene.unit_settings.system='METRIC'
    scene.unit_settings.scale_length=1
    src, out=(TEMP,TEMP) if args.study else (HERE,OUTPUT)
    src.mkdir(parents=True,exist_ok=True)
    out.mkdir(parents=True,exist_ok=True)
    coll=bpy.data.collections.new('L01' if lock else 'H01')
    scene.collection.children.link(coll)
    print('Building',prefix,flush=True)
    finish.make()
    hull.shell(lock)
    yard.finish_yard(lock)
    if not args.shell_only:
        import cabin
        cabin.outfit(lock)
    objects=fabricate.finish(coll)
    for label,p in shell_points(lock).items():
        point(label,p,coll)
    corners=[o.matrix_basis @ Vector(c) for o in objects for c in o.bound_box]
    extents=[[round(op(p[k] for p in corners),4) for k in range(3)] for op in (min,max)]
    maps={a.name:list(a.size) for a in bpy.data.images if a.name.startswith('Hearth_')}
    scene['scale']='Metres, +Y is the airlock end. Blender Z maps to Godot Y.'
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(src/(prefix+'.blend')),compress=True,check_existing=False)
    print('Boundaries',extents,'  Seconds until saved',round(time.monotonic()-start,2),flush=True)
    if args.no_export:
        return
    path=out/(prefix+'.glb')
    groups=bake_static(lock,objects)
    # Preserve editable panels in the Blend. Split only the n-gon caps during
    # export, before the tangent basis is calculated for the OpenGL normal maps.
    for obj in bpy.context.scene.objects:
        if obj.type!='MESH':
            continue
        tri=obj.modifiers.new('Export caps','TRIANGULATE')
        tri.min_vertices=5
        tri.ngon_method='CLIP'
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',
             export_yup=True,export_normals=True,export_tangents=True,
             export_texcoords=True,export_materials='EXPORT',export_animations=False,
             export_extras=True,export_lights=False,export_cameras=False,
             export_image_format='AUTO',export_apply=True,
             use_selection=False,check_existing=False)
    if 'FINISHED' not in result:
        raise RuntimeError('Export failed')
    metrics=glb_metrics(path)
    print({k:v for k,v in metrics.items() if k!='nodes'},flush=True)
    manifest=dict(id='L01' if lock else 'H01',model=prefix,
        provenance='Original parametric mesh, authored vector lettering and seeded material maps. No external models, fonts or images.',
        source='art/habitat/'+prefix+'.blend',authoring_script='art/habitat/generate.py',
        blender=bpy.app.version_string,meters_per_unit=1,blender_aabb=extents,
        glb='assets/habitat/'+prefix+'.glb',source_texture_sizes=maps,
        lod='Full resolution. No reduced meshes embedded. Lower levels depend on Godot import settings.',
        rigid_families=groups,
        mesh=metrics,godot_markers={n:[p[0],p[2],-p[1]] for n,p in shell_points(lock).items()})
    (out/(prefix+'.json')).write_text(json.dumps(manifest,indent=2)+'\n')
    print('Finished',prefix,'in',round(time.monotonic()-start,2),'seconds',flush=True)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--asset',choices=('habitat','airlock','all'),default='all')
    p.add_argument('--shell-only',action='store_true',help='Skip fit-out in scratch studies only')
    p.add_argument('--study',action='store_true',help='Write to temporary study directory only')
    p.add_argument('--no-export',action='store_true')
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    if (args.shell_only or args.no_export) and not args.study:
        p.error('Draft flags are only available in study mode')
    for which in ('habitat','airlock'):
        if args.asset in ('all',which):
            build(which=='airlock',args)
