"""Original surface-power stations for Lunar Frontier."""
from pathlib import Path
import sys,importlib,argparse,shutil,tempfile
HERE=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'volatiles'),str(HERE.parent/'works'),str(HERE.parent/'lander')]
from powerkit import *
from validate import validate
from archive import write_one

names=list(SIZES)
ap=argparse.ArgumentParser()
ap.add_argument('--asset',nargs='+',choices=names,default=names)
publish=ap.add_mutually_exclusive_group()
publish.add_argument('--proof',action='store_true')
publish.add_argument('--publish',action='store_true')
ap.add_argument('--view',nargs='+',choices=['hero','front','side','back','top','detail','stowed','closed','switch'],default=[])
ap.add_argument('--samples',type=int,default=4)
ap.add_argument('--width',type=int,default=984)
ap.add_argument('--steps',type=int,default=16)
ap.add_argument('--tag',default='view')
args=ap.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
if args.publish and args.asset!=names: ap.error('All three models are needed to publish.')
if args.steps<1: ap.error('Motion inspection needs both endpoints.')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
SCRATCH.mkdir(exist_ok=True,parents=True)
surfaces()
models={}

def collect(key):
    index=len(groups)
    importlib.import_module(key).build()
    parts=groups[index:]
    assert len(parts)==len(set(p.name for p in parts))
    assert {'PowerPort','DataPort','StatusLamp'}<=set(p.name for p in parts)
    col=bpy.data.collections.new(key.title())
    bpy.context.scene.collection.children.link(col)
    tri=0
    for p in parts:
        ob=p.finish()
        col.objects.link(ob)
        bpy.context.scene.collection.objects.unlink(ob)
        tri+=sum(len(f.vertices)-2 for f in ob.data.polygons)
    bpy.context.view_layer.update()
    print('BUILT',key,len(parts),'bodies',tri,'triangles',flush=True)
    box,travel=validate(key,parts,args.steps)
    lo,hi=zip(*box)
    models[key]={'parts':parts,'footprint':SIZES[key],'lo':lo,'hi':hi,'tri':tri,'collection':col,
          'sweep':{'x':travel[0],'y':travel[2],'z':[-travel[1][1],-travel[1][0]]}}

def archive(output):
    meta={'source':'art/power/night_grid.blend','generator':'art/power/build.py','blender':bpy.app.version_string,
       'provenance':'Original fictional Lunar Frontier stations, materials, signs, mechanical assemblies and socket geometry. DejaVu typefaces on the labels.',
       'coordinates':'Godot, metres, +Y up, control face −Z, rail flow +X. Each model origin is at the ground datum.',
       'controls':'All drives have identity rotation in the published operational pose. Rotate around the indicated local axis for the second pose.',
       'sampled_positions':args.steps+1,'models':{}}
    output.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(prefix='lf_power_') as tmp:
        for key,model in models.items():
            path=Path(tmp)/f'{key}.glb'
            desc=write_one(key,model,path)
            desc['asset']='assets/power/'+path.name
            desc['swept_bounds_m']=model['sweep']
            nodes={item['name']:item for item in desc['nodes']}
            for p in model['parts']:
                if hasattr(p,'drive'): nodes[p.name]['drive']=p.drive
                if hasattr(p,'band'): nodes[p.name]['gauge']=p.band
                if hasattr(p,'cooling'): nodes[p.name]['lamp']=p.cooling
            meta['models'][key]=desc
        bpy.ops.object.select_all(action='DESELECT')
        roots={}
        for key,q in [('cell',(-3.3,6.4,0)),('pylon',(3.5,6.4,0)),('fission',(0,-1.93,0))]:
            if key not in models: continue
            model=models[key]
            root=bpy.data.objects.new(key.title()+'Datum',None)
            root.empty_display_type='PLAIN_AXES'
            root.empty_display_size=.53
            root.location=q
            model['collection'].objects.link(root)
            for p in model['parts']:
                if not p.parent: p.obj.parent=root
            roots[key]=root
        bpy.context.view_layer.update()
        bpy.ops.file.pack_all()
        folder=SOURCE if args.publish else output
        stage=folder/'_night_grid.blend'
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(stage),compress=True,relative_remap=True)
        assert stage.stat().st_size<50*1024**2
        meta['source_bytes']=stage.stat().st_size
        stage.replace(folder/'night_grid.blend')
        for key,model in models.items():
            for p in model['parts']:
                if not p.parent: p.obj.parent=None
            stage=output/f'{key}.stage'
            shutil.copyfile(Path(tmp)/f'{key}.glb',stage)
            stage.replace(output/f'{key}.glb')
            bpy.data.objects.remove(roots[key],do_unlink=True)
        (output/'manifest.json').write_text(json.dumps(meta,indent=2)+'\n')

for key in args.asset: collect(key)
if args.publish or args.proof:
    archive(RUNTIME if args.publish else SCRATCH/'proof')
if args.view:
    from gallery import show
    show(models,args)
