"""Cycles proofs. Temporary plate lettering demonstrates the live text area."""
from argparse import ArgumentParser
from importlib.util import spec_from_file_location,module_from_spec
from pathlib import Path
from math import pi
import bpy,sys
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from pack import HERE,STUDY,ORDERS,materials,fab

spec=spec_from_file_location('bench',HERE.parent/'metals'/'proof.py')
bench=module_from_spec(spec)
spec.loader.exec_module(bench)
bench.STUDY=STUDY
bench.HERE=HERE
bench.PAYLOADS=list(ORDERS)
GROUPS={'line':list(ORDERS),'dry':['cast','electronics','cable'],
        'cold':['refractory','reservoir','dewar'],'boxes':['cast','electronics'],
        'loops':['cable','refractory'],'fluids':['reservoir','dewar']}
SAMPLES={'cast':'HSG 04','electronics':'CPU 8','cable':'BUS 12',
         'refractory':'INS 07','reservoir':'COOL 5','dewar':'LH2'}


def stage(view):
    group=GROUPS[view]
    materials.finish({})
    fab.part('RuntimePlates')
    for i,name in enumerate(group):
        x=(i-(len(group)-1)*.5)*2
        bench.install('rail',x,yaw=-pi/2)
        bench.carrier(name,x)
        # This front code is for scale checks only. The GLB plate is blank.
        if args.letter and not args.distant:
            f=fab.wall('y',1,.369,-x,1.73)
            f.label(SAMPLES[name],0,0,0,.078,'white',gap=.22,weight=.147)
    if args.letter and not args.distant:
        fab.finish(bpy.context.scene.collection)
    fab.BATCHES.clear()


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--distant',action='store_true')
    p.add_argument('--letter',action='store_true')
    p.add_argument('--shot',nargs='+',choices=GROUPS,default=['line'])
    p.add_argument('--prefix',default='')
    p.add_argument('--width',type=int,default=1200)
    p.add_argument('--samples',type=int,default=7)
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    bench.args=args
    bench.stage=stage
    STUDY.mkdir(parents=True,exist_ok=True)
    for shot in args.shot:
        count=len(GROUPS[shot])
        bench.VIEWS[shot]={
            6:((1.23,11.796,5.467),(0,0,1.526),34),
            3:((1.928,5.291,3.497),(0,0,1.713),33),
            2:((1.238,3.823,3.126),(0,0,1.787),37),
        }[count]
        bench.shot(shot)
