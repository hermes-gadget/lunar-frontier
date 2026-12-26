"""Build and validate the volatile-processing family with Blender 4.5 LTS."""
from pathlib import Path
import argparse, sys, importlib, tempfile, shutil
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent/'works'),str(HERE.parent/'lander')]
from plantkit import *
from payloads import load, one_surface
from archive import write_one, describe
from publish import read_glb, digest
from check_motion import check_sweep
from review import add_light

PLANTS=['purifier','electrolyser','thermal']
LOADS=['water','oxygen','hydrogen']
ALL=PLANTS+LOADS+[k+'_far' for k in LOADS]
args=argparse.ArgumentParser()
args.add_argument('--asset',nargs='+',choices=ALL,default=ALL)
args.add_argument('--publish',action='store_true')
args.add_argument('--view',nargs='+',choices=['hero','back','track','controls','line'],default=[])
args.add_argument('--samples',type=int,default=4)
args.add_argument('--width',type=int,default=964)
opts=args.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
if opts.publish and opts.asset!=ALL: args.error('Publication requires the full family.')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
palette()
data={}

def check_corridor(parts):
    verts=[V((sx*2.511,sy*.65,h)) for sx in (-1,1) for sy in (-1,1) for h in (1.051,2.50)]
    faces=[(0,1,3,2),(4,6,7,5),(0,2,6,4),(1,5,7,3),(0,4,5,1),(2,3,7,6)]
    through=BVHTree.FromPolygons(verts,faces)
    for part in parts:
        ob=part.obj
        ob.data.calc_loop_triangles()
        xform=ob.matrix_world
        v=[xform@p.co for p in ob.data.vertices]
        f=[tuple(p.vertices) for p in ob.data.loop_triangles]
        test=BVHTree.FromPolygons(v,f,all_triangles=True)
        if through.overlap(test) or any(abs(p.y)<=.65 and 1.051<=p.z<=2.5 for p in v):
            raise ValueError('Sled passage obstructed by '+part.name)

def collect(key):
    marker=len(groups)
    if key in PLANTS:
        importlib.import_module(key).build()
        allocation=[5.,4.]
    else:
        load(key.removesuffix('_far'),key.endswith('_far'))
        allocation=[.740,1.064]
    parts=groups[marker:]
    col=bpy.data.collections.new(key.title())
    bpy.context.scene.collection.children.link(col)
    count=0
    for part in parts:
        ob=part.finish()
        col.objects.link(ob)
        bpy.context.scene.collection.objects.unlink(ob)
        if key.endswith('_far'): one_surface(ob)
        count+=sum(len(p.vertices)-2 for p in ob.data.polygons)
    bpy.context.view_layer.update()
    xyz=[p.obj.matrix_world@v.co for p in parts for v in p.obj.data.vertices]
    lo=[round(min(p[j] for p in xyz),6) for j in range(3)]
    hi=[round(max(p[j] for p in xyz),6) for j in range(3)]
    print('BUILD',key,count,lo,hi,flush=True)
    assert all(min(lo[j],-hi[j])>=-allocation[j]/2-.0001 for j in range(2)) and abs(lo[2])<.0001
    if key in PLANTS:
        check_corridor(parts)
        check_sweep(key,parts)
        assert set(p.name for p in parts)>={'RailLeft','RailRight','PowerPort','DataPort','StatusLamp'}
    else: assert hi[2]<=1.025
    data[key]={'parts':parts,'footprint':allocation,'lo':lo,'hi':hi,'tri':count,'collection':col}

def arrange(keys,linestyle=False):
    homes={}
    for i,key in enumerate(keys):
        root=bpy.data.objects.new(key.title()+'Datum',None)
        root.empty_display_type='PLAIN_AXES'
        root.empty_display_size=.237
        data[key]['collection'].objects.link(root)
        root.location=V([(i-(len(keys)-1)*.5)*1.164,0,0]) if linestyle else V((((i%3)-1)*5.933,5.4-(i//3)*3.88,0))
        for part in data[key]['parts']:
            if not part.parent: part.obj.parent=root
        homes[key]=root
    bpy.context.view_layer.update()
    return homes

def restore(homes):
    for key,root in homes.items():
        for part in data[key]['parts']:
            if not part.parent: part.obj.parent=None
        bpy.data.objects.remove(root,do_unlink=True)
    bpy.context.view_layer.update()

def simple(key,model,path):
    bpy.ops.object.select_all(action='DESELECT')
    model['parts'][0].obj.select_set(True)
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_materials='EXPORT',
             use_selection=True,export_vertex_color='MATERIAL',export_texcoords=False,export_normals=True,
             export_yup=True,export_animations=False,export_cameras=False,export_lights=False,export_apply=True)
    assert 'FINISHED' in result
    head,blob=read_glb(path)
    p=head['meshes'][0]['primitives']
    assert len(p)==1 and 'COLOR_0' in p[0]['attributes'] and not head.get('images')
    count=head['accessors'][p[0]['indices']]['count']//3
    assert count==model['tri']
    lo,hi=model['lo'],model['hi']
    return {'asset':'assets/volatiles/'+path.name,'sha256':digest(path),'bytes':path.stat().st_size,
        'triangles':count,'meshes':1,'materials':1,'surfaces':1,'maps':{},
        'min_xyz_m':[lo[0],lo[2],-hi[1]],'max_xyz_m':[hi[0],hi[2],-lo[1]],'nodes':[describe(g) for g in model['parts']]}

def publish():
    desc={'source':'art/volatiles/volatile_line.blend','generator':'art/volatiles/build.py','blender':bpy.app.version_string,
      'coordinates':'Godot in metres, Y up. Utility controls face −Z. Flow at stationary machines along +X. Sled payload long axis Z.',
      'origin':'Lunar Frontier original industrial designs, procedural materials and lettering atlas. DejaVu Sans and Mono for raster labels.',
      'lod':'Standalone one-surface, texture-free far models for sled payloads. Full-detail utility meshes allow secondary imported mesh LOD.',
      'models':{}}
    with tempfile.TemporaryDirectory(prefix='lf_thermal_') as td:
        for key,model in data.items():
            path=Path(td)/f'{key}.glb'
            out=(simple if key.endswith('_far') else write_one)(key,model,path)
            out['asset']='assets/volatiles/'+path.name
            desc['models'][key]=out
        bpy.ops.object.select_all(action='DESELECT')
        homes=arrange(ALL)
        bpy.ops.file.pack_all()
        stage=ROOT/'_volatile_line.blend'
        bpy.ops.wm.save_as_mainfile(filepath=str(stage),compress=True,relative_remap=True)
        assert stage.stat().st_size<50*1024**2
        desc['source_bytes']=stage.stat().st_size
        stage.replace(ROOT/'volatile_line.blend')
        restore(homes)
        for key in ALL:
            stage=DEST/f'{key}.stage'
            shutil.copyfile(Path(td)/f'{key}.glb',stage)
            stage.replace(DEST/f'{key}.glb')
        (DEST/'manifest.json').write_text(json.dumps(desc,indent=2)+'\n')

def preview():
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=opts.samples
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=4
    scene.render.resolution_x=opts.width
    scene.render.resolution_y=round(opts.width*.67)
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    world=bpy.data.worlds.new('Review')
    scene.world=world
    world.use_nodes=True
    n=world.node_tree.nodes
    ray=n.new('ShaderNodeLightPath')
    mix=n.new('ShaderNodeMixRGB')
    mix.inputs[1].default_value=(.159,.185,.25,1)
    mix.inputs[2].default_value=(.007,.011,.019,1)
    world.node_tree.links.new(ray.outputs[0],mix.inputs[0])
    world.node_tree.links.new(mix.outputs[0],n.get('Background').inputs['Color'])
    add_light('SUN',4.37,(1,.953,.884),(13,9,9),(0,0,0))
    add_light('AREA',392,(.681,.798,1),(-5,0,8),(0,0,2),4,8)
    add_light('AREA',171,(.89,.949,1),(1,-5,6),(0,0,1.15),2,5)
    bpy.ops.mesh.primitive_plane_add(size=61,location=(0,0,-.004))
    bpy.context.object.data.materials.append(mat('StudyFloor','444449',0,.88))
    cam=bpy.data.objects.new('Inspection',bpy.data.cameras.new('Inspection'))
    scene.collection.objects.link(cam)
    scene.camera=cam
    output=Path('/tmp/lf-art/volatiles')
    output.mkdir(parents=True,exist_ok=True)
    def shot(name,p,target,focal):
        cam.location=p
        cam.rotation_euler=(V(target)-V(p)).to_track_quat('-Z','Y').to_euler()
        cam.data.lens=focal
        scene.render.filepath=str(output/(name+'.png'))
        bpy.ops.render.render(write_still=True)
    for view in opts.view:
        if view=='line':
            for suffix in ('','_far'):
                active=[k+suffix for k in LOADS if k+suffix in data]
                if not active: continue
                for k,item in data.items(): item['collection'].hide_render=k not in active
                homes=arrange(active,True)
                shot('payloads'+suffix,(1.626,4.44,2.16),(0,.003,.433),43)
                restore(homes)
            continue
        for key,model in data.items():
            if key not in PLANTS: continue
            for k,item in data.items(): item['collection'].hide_render=k!=key
            h=model['hi'][2]
            d=1.023*max(6.2,h*1.19)
            angle={'hero':(.861,1.246,.858),'back':(-1.03,-1.053,.68),'track':(1.392,.306,.32)}
            if view=='controls': shot(key+'_'+view,(2.69,5.796,2.491),(.434,1.623,1.911),39)
            else: shot(key+'_'+view,V(angle[view])*d,(0,0,h*.443),36)
for key in opts.asset: collect(key)
if opts.publish: publish()
if opts.view: preview()
