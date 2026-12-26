"""Build one site, validate access and optionally publish or render proofs."""
import argparse,importlib,shutil,sys,tempfile
from pathlib import Path
HERE=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'volatiles'),str(HERE.parent/'works'),str(HERE.parent/'lander')]
from legacy import *
from sites import SITES
from archive import write_one

ap=argparse.ArgumentParser()
ap.add_argument('--asset',choices=tuple(SIZES),required=True)
mode=ap.add_mutually_exclusive_group()
mode.add_argument('--publish',action='store_true')
mode.add_argument('--proof',action='store_true')
ap.add_argument('--view',nargs='+',default=[])
ap.add_argument('--samples',type=int,default=4)
ap.add_argument('--width',type=int,default=940)
ap.add_argument('--steps',type=int,default=24)
ap.add_argument('--tag',default='proof')
args=ap.parse_args(sys.argv[sys.argv.index('--')+1:])
key=args.asset
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
SCRATCH.mkdir(exist_ok=True,parents=True)
surfaces()
assembly=importlib.import_module('kite' if key=='array' else key)
assembly.build()
tri=0
assert len(groups)==len({p.name for p in groups})
def collection(label,parts):
    count=0
    col=bpy.data.collections.new(label)
    bpy.context.scene.collection.children.link(col)
    for p in parts:
        ob=p.finish()
        col.objects.link(ob)
        bpy.context.scene.collection.objects.unlink(ob)
        count+=sum(len(f.vertices)-2 for f in ob.data.polygons)
    bpy.context.view_layer.update()
    return count

def bounds(parts):
    vertices=[p.obj.matrix_world@v.co for p in parts for v in p.obj.data.vertices]
    return tuple(tuple(round(op(x[j] for x in vertices),5) for j in range(3)) for op in (min,max))

parts=groups[:]
tri=collection(NAMES[key][0].title()+' • Visit',parts)
lo,hi=bounds(parts)
print('BUILT',key,len(parts),'bodies',tri,'triangles',lo,hi,flush=True)
if args.publish or args.proof or 'far' in args.view:
    from publish_site import publish
    publish(key,assembly,parts,args,{'parts':parts,'footprint':SIZES[key],'lo':lo,
                 'hi':hi,'tri':tri},collection,bounds)
if args.view:
    from gallery import show
    show(key,parts,args)
