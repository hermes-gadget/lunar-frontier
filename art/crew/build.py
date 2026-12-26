"""Prepare the original Traverse specialist rig, layers and motion library."""
from pathlib import Path
import sys, importlib, argparse
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent/'lander')]
from suitkit import *
from rig import make_armature
from kinematics import CLIPS, present, sample
from look import VIEWS,dress,shot,studio

parts=['helmet','footwear','tailoring','gloves','gear','specialists','faces']
ap=argparse.ArgumentParser()
ap.add_argument('--proof',action='store_true')
ap.add_argument('--publish',action='store_true')
ap.add_argument('--part',nargs='+',choices=parts,default=parts)
ap.add_argument('--sheet',choices=['walk','lope','task','reach'])
ap.add_argument('--pose',choices=list(CLIPS),default=None)
ap.add_argument('--phase',type=float,default=0.)
ap.add_argument('--audit',action='store_true')
ap.add_argument('--blink',action='store_true')
ap.add_argument('--metrics',action='store_true')
ap.add_argument('--view',nargs='+',choices=list(VIEWS),default=[])
ap.add_argument('--width',type=int,default=780)
ap.add_argument('--samples',type=int,default=6)
ap.add_argument('--role',choices=list(ROLES),default='Inez')
ap.add_argument('--shade',action='store_true')
ap.add_argument('--cast',action='store_true')
ap.add_argument('--suit',choices=['eva','inside','both'],default='eva')
ap.add_argument('--tag',default='test')
args=ap.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
bpy.context.scene.render.fps=30
palette()
rig=make_armature()
for key in args.part: importlib.import_module(key).build()
assemble(rig)
if args.audit:
    from probe import preliminary
    preliminary(rig)
if args.blink:
    from fit import blink
    blink(rig)
if args.metrics:
    from probe import metric
    metric(rig,objects)
if args.publish or args.proof:
    assert args.part==parts and not (args.pose or args.view or args.sheet)
    from delivery import publish
    publish(rig,args.proof)
if args.pose: present(rig,args.pose,args.phase)
if args.sheet:
    from sequence import sheet
    sheet(rig,args.sheet,args.suit=='inside',args.role,args.width,args.samples,args.tag)
elif args.view:
    cam=studio(args.width,args.samples)
    if args.pose=='Seated' and 'desk' in args.view:
        from look import workstation
        workstation()
    for variant in (['eva','inside'] if args.suit=='both' else [args.suit]):
        for role in (ROLES if args.cast else [args.role]):
            dress(role,variant=='inside',shade=bool(args.shade or args.pose or args.cast))
            if args.cast and not args.pose: present(rig,'Idle'+role,args.phase)
            for view in args.view:
                tag=args.tag+('_'+role if args.cast else '')
                shot(cam,tag+'_'+variant+'_'+view,*VIEWS[view])
