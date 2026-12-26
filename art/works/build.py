"""Procedural field utilities. See README.md for publication and turntable views."""
from pathlib import Path
import sys, argparse, importlib
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent/'lander')]
from fieldkit import *

NAMES=['solar','battery','mast','depot']
parser=argparse.ArgumentParser()
parser.add_argument('--asset',nargs='+',choices=NAMES,default=NAMES)
parser.add_argument('--publish',action='store_true')
parser.add_argument('--view',nargs='+',default=[],choices=['hero','rear','close','stowed','half','side'])
parser.add_argument('--width',type=int,default=880)
parser.add_argument('--samples',type=int,default=4)
parser.add_argument('--verify',action='store_true')
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
if args.publish and args.asset!=NAMES:
    parser.error('Use a full assembly build when publishing.')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
coatings()
catalog={}
for key in args.asset:
    start=len(groups)
    limit=importlib.import_module(key).build()
    parts=groups[start:]
    col=bpy.data.collections.new(key.title())
    bpy.context.scene.collection.children.link(col)
    tri=0
    for g in parts:
        ob=g.finish()
        col.objects.link(ob)
        bpy.context.scene.collection.objects.unlink(ob)
        tri+=sum(len(p.vertices)-2 for p in ob.data.polygons)
    bpy.context.view_layer.update()
    points=[p.obj.matrix_world@v.co for p in parts for v in p.obj.data.vertices]
    lo=[round(min(p[j] for p in points),5) for j in range(3)]
    hi=[round(max(p[j] for p in points),5) for j in range(3)]
    print('ASSEMBLY',key,tri,lo,hi,flush=True)
    assert all(lo[j]>=-.5*limit[j]-.001 and hi[j]<=.5*limit[j]+.001 for j in (0,1)) and abs(lo[2])<.001
    catalog[key]={'parts':parts,'footprint':limit,'tri':tri,'lo':lo,'hi':hi,'collection':col}
if args.verify:
    from sweep import verify
    verify(catalog)
if args.publish:
    from archive import release
    release(catalog)
if args.view:
    from showcase import stage
    stage(catalog,args)
