"""Build the crew and laboratory pressure wings from original workshop drawings."""
from pathlib import Path
from argparse import ArgumentParser
import sys,json,tempfile,struct
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
OUTPUT=HERE.parents[1]/'assets'/'settlement'
TEMP=Path(tempfile.gettempdir())/'lf-art'/'settlement'
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'habitat')]
import fabricate
import shared as s
import shell


def batch(objects):
    """Keep logical families separate in the editable source."""
    names={obj.name:obj for obj in objects}
    parts={
        'Shell':('Jacket','Rings','Windows','LandingGear','Radiators'),
        'Cabin':('Deck','Lighting','FrontRing','RearRing'),
        'Accommodations':('InezBerth','SamBerth','NoorBerth','BunkRacks'),
        'Study':('InezDesk','SamDesk','NoorDesk','Chairs','Archive'),
        'Dayroom':('Mess','Galley','Hospitality','Recreation'),
        'Engineering':('Service','Machining','Recovery','Repair'),
        'Research':('Flight','Lab','Samples','Control'),
        'LifeSupport':('Water','Garden','Climate'),
    }
    baked={}
    for dest,sources in parts.items():
        group=[names[s.MODULE+src] for src in sources if s.MODULE+src in names]
        if not group:
            continue
        baked[s.MODULE+dest]=[obj.name for obj in group]
        bpy.ops.object.select_all(action='DESELECT')
        for obj in group:
            assert obj.location.length<.0001,obj.name
            obj.select_set(True)
        first=group[0]
        bpy.context.view_layer.objects.active=first
        if len(group)>1:
            bpy.ops.object.join()
        first.name=s.MODULE+dest
        first.data.name=first.name+'_mesh'
    bpy.ops.object.select_all(action='DESELECT')
    return baked


def inspect(path):
    with path.open('rb') as fd:
        magic,version,size,length,fmt=struct.unpack('<4sIII4s',fd.read(20))
        assert magic==b'glTF' and version==2 and size==path.stat().st_size and fmt==b'JSON'
        j=json.loads(fd.read(length))
    ps=[a for m in j['meshes'] for a in m['primitives']]
    assert all({'NORMAL','TANGENT','TEXCOORD_0'}.issubset(p['attributes']) for p in ps)
    assert all('baseColorFactor' in m['pbrMetallicRoughness'] for m in j['materials'])
    access=j['accessors']
    return dict(bytes=size,triangles=sum(access[p['indices']]['count']//3 for p in ps),
                vertices=sum(access[p['attributes']['POSITION']]['count'] for p in ps),
                meshes=len(j['meshes']),materials=len(j['materials']),surfaces=len(ps),
                embedded_maps=[m['name'] for m in j['images']],
                normal_mapped_materials=sum('normalTexture' in m for m in j['materials']),
                nodes={o['name']:[round(v,5) for v in o.get('translation',[0,0,0])] for o in j['nodes']})


def build(model,args):
    src,out=(TEMP,TEMP) if args.study else (HERE,OUTPUT)
    src.mkdir(exist_ok=True,parents=True)
    out.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    workshop=model=='workshop'
    s.reset(workshop)
    scene=bpy.context.scene
    scene.name=s.CODE+' / '+s.ROLE
    scene.unit_settings.system='METRIC'
    scene.unit_settings.scale_length=1
    coll=bpy.data.collections.new(s.MODULE)
    scene.collection.children.link(coll)
    print('Building',model,flush=True)
    s.pigments()
    shell.build()
    if not args.shell_only:
        if workshop:
            import research
            research.build()
        else:
            import quarters
            quarters.build()
    meshes=fabricate.finish(coll)
    for name,p in s.PORTS.items():
        assert name not in bpy.data.objects,('Duplicate marker',name)
        node=bpy.data.objects.new(name,None)
        node.location=p
        node.empty_display_size=.066
        node.empty_display_type='PLAIN_AXES'
        coll.objects.link(node)
    for m in list(bpy.data.materials):
        if not m.users:
            bpy.data.materials.remove(m)
    bpy.context.view_layer.update()
    corners=[s.gcoords(obj.matrix_basis @ Vector(p)) for obj in meshes for p in obj.bound_box]
    bounds=[[op(v[k] for v in corners) for k in range(3)] for op in (min,max)]
    scene['assembly']='Metres. +Y is the entry, -Y the powered rear hatch.'
    scene['interaction_points']='All markers are direct children of the imported GLB root.'
    bpy.ops.wm.save_as_mainfile(filepath=str(src/(model+'.blend')),compress=True,check_existing=False)
    groups=batch(meshes)
    for obj in scene.objects:
        if obj.type=='MESH':
            mod=obj.modifiers.new('Export end caps','TRIANGULATE')
            mod.min_vertices=5
            mod.ngon_method='CLIP'
    path=out/(model+'.glb')
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,
        export_normals=True,export_tangents=True,export_texcoords=True,export_apply=True,
        export_materials='EXPORT',export_animations=False,export_extras=True,export_lights=False,
        export_cameras=False,export_image_format='AUTO',use_selection=False,check_existing=False)
    if 'FINISHED' not in result:
        raise RuntimeError('Failed to export '+model)
    stats=inspect(path)
    assert set(s.PORTS).issubset(stats['nodes'])
    manifest=dict(model=model,code=s.CODE,role=s.ROLE,metres_per_unit=1,blender=bpy.app.version_string,
        glb='assets/settlement/'+model+'.glb',source='art/settlement/'+model+'.blend',
        generator='art/settlement/generate.py',provenance='Original modular drawings, stroke lettering, props and seeded PBR maps. No external assets.',
        lod='Full detail. Additional levels depend on Godot import settings.',
        texture_size=[1024,1024],godot_aabb=bounds,mesh=stats,rigid_batches=groups,
        godot_markers={n:s.gcoords(v) for n,v in s.PORTS.items()},
        godot_anchors=s.ANCHORS,arrival_meshes={} if workshop else {
            name:['Crew'+name+kind for kind in ('Meal','Photos','Curtain','Kit')] for name,*_ in s.PEOPLE},
        godot_collision_boxes=s.COLLISION,study_lights=s.LAMPS)
    (out/(model+'.json')).write_text(json.dumps(manifest,indent=2)+'\n')
    print('Complete',model,stats['triangles'],'triangles',stats['bytes'],'bytes',bounds,flush=True)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--shell-only',action='store_true')
    p.add_argument('--asset',choices=['crew_wing','workshop'],nargs='+',default=['crew_wing','workshop'])
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    if args.shell_only and not args.study:
        p.error('Study shells only')
    for module in args.asset:
        build(module,args)
