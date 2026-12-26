"""Build the Shearwater in a clean Blender process. See README.md for invocation."""
import sys, argparse
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from tooling import *
from pressure import build_pressure
from review import rig, still

args=argparse.ArgumentParser()
args.add_argument('--review',nargs='+',default=[])
args.add_argument('--width',type=int,default=1040)
args.add_argument('--samples',type=int,default=6)
args.add_argument('--cabin',action='store_true')
args.add_argument('--publish',action='store_true')
args.add_argument('--verify',action='store_true')
opts=args.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
surfaces()
build_pressure()
from equipment import furnish
furnish()
if not opts.cabin:
    from vehicle import exterior
    exterior()
total=0
for g in groups:
    ob=g.finish()
    n=sum(len(p.vertices)-2 for p in ob.data.polygons)
    total+=n
    print('PART',g.name,n,flush=True)
print('TOTAL',total,flush=True)
if opts.verify:
    from verify import check
    check()
if opts.publish:
    from publish import export
    export(groups,total)
if opts.review:
    rig()
    for name in opts.review:
        still(name,opts.width,opts.samples)
