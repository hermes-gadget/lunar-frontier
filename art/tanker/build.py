"""Build one of the two original spacecraft and its proof views."""
import argparse,importlib,shutil,sys,tempfile
from pathlib import Path
PROJECT=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path[:0]=[str(PROJECT),str(PROJECT.parent/'volatiles'),str(PROJECT.parent/'works'),str(PROJECT.parent/'lander')]
from shipkit import *
from archive import write_one
from cameras import VIEWS as CAMERAS

ap=argparse.ArgumentParser()
ap.add_argument('--asset',choices=tuple(SIZES),required=True)
mode=ap.add_mutually_exclusive_group()
mode.add_argument('--publish',action='store_true')
mode.add_argument('--proof',action='store_true')
ap.add_argument('--view',nargs='+',default=[])
ap.add_argument('--samples',type=int,default=4)
ap.add_argument('--width',type=int,default=940)
ap.add_argument('--steps',type=int,default=16)
ap.add_argument('--tag',default='proof')
args=ap.parse_args(sys.argv[sys.argv.index('--')+1:])
key=args.asset
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
SCRATCH.mkdir(exist_ok=True,parents=True)
surfaces()
importlib.import_module(key).build()
tri=0
collections={}
assert len(groups)==len({p.name for p in groups})
for p in groups:
    ob=p.finish()
    if p.stage not in collections:
        col=collections[p.stage]=bpy.data.collections.new(p.stage)
        bpy.context.scene.collection.children.link(col)
    collections[p.stage].objects.link(ob)
    bpy.context.scene.collection.objects.unlink(ob)
    tri+=sum(len(f.vertices)-2 for f in ob.data.polygons)
bpy.context.view_layer.update()
lo,hi=primitive_bounds(groups)
print('BUILT',key,len(groups),'bodies',tri,'triangles',lo,hi,flush=True)
from validate import validate
validate(key,groups,args.steps)
model={'parts':groups,'footprint':SIZES[key],'lo':lo,'hi':hi,'tri':tri}
def archive(output):
    output.mkdir(exist_ok=True,parents=True)
    ship=SHIP_NAMES[key]
    source=ship.lower()+'.blend'
    with tempfile.TemporaryDirectory(prefix='lf_orbit_') as tmp:
        glb=Path(tmp)/f'{key}.glb'
        desc=write_one(key,model,glb)
        desc['asset']='assets/tanker/'+glb.name
        desc.update({'craft':ship,'source':'art/tanker/'+source,'generator':'art/tanker/build.py',
            'blender':bpy.app.version_string,
            'provenance':'Original Lunar Frontier spacecraft, materials, mechanisms and insignia. DejaVu lettering.',
            'coordinates':'Godot metres, +Y up, -Z forward, assembly origins and motions are ship local.',
            'cameras':CAMERAS[key],
            'sampled_positions':args.steps+1,
            'stages':{s:[p.name for p in groups if p.stage==s] for s in collections}})
        for node,p in zip(desc['nodes'],groups):
            assert node['name']==p.name
            if p.drive: node['drive']=p.drive
            if hasattr(p,'band'): node['gauge']=p.band
        bpy.ops.object.select_all(action='DESELECT')
        bpy.ops.file.pack_all()
        folder=SOURCE if args.publish else output
        stage=folder/('_'+source)
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(stage),compress=True,relative_remap=True)
        assert stage.stat().st_size<50*1024**2
        desc['source_bytes']=stage.stat().st_size
        stage.replace(folder/source)
        stage=output/(glb.name+'.stage')
        shutil.copyfile(glb,stage)
        stage.replace(output/glb.name)
        (output/f'{key}.json').write_text(json.dumps(desc,indent=2)+'\n')

if args.publish or args.proof: archive(RUNTIME if args.publish else SCRATCH/'proof')
if args.view:
    from gallery import show
    show(key,groups,args)
