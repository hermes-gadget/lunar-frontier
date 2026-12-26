"""Publish and inspect the field engineer's pressure gauntlets and Echo S14."""
from pathlib import Path
import sys, argparse
HERE=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'crew'),str(HERE.parent/'lander')]
from handkit import *
from gestures import sample,present
import reader,overglove,restraint

ap=argparse.ArgumentParser()
mode=ap.add_mutually_exclusive_group()
mode.add_argument('--proof',action='store_true')
mode.add_argument('--publish',action='store_true')
ap.add_argument('--metrics',action='store_true')
ap.add_argument('--view',nargs='+',choices=['eye','thumb','grip','screen','right','side','wide','fingers','wheel','pads','seated','lap','reverse'],default=[])
ap.add_argument('--pose',nargs='+',default=['Survey:0.5'])
ap.add_argument('--width',type=int,default=1040)
ap.add_argument('--samples',type=int,default=5)
ap.add_argument('--tag',default='view')
args=ap.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
bpy.context.scene.render.fps=30
DRAFT.mkdir(exist_ok=True,parents=True)
paint()
rig=armature()
fixtures()
overglove.build()
reader.build()
restraint.build()
assemble(rig)
if args.metrics:
    from audit import audit
    audit(rig)
if args.publish or args.proof:
    assert not args.view
    from archive_hands import publish
    publish(rig,args.proof)
if args.view:
    from contact import show
    show(rig,args)
