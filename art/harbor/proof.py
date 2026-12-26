"""D01 side handler on the published depot and H8. Read-only Cycles poses."""
from argparse import ArgumentParser
from importlib.util import spec_from_file_location,module_from_spec
from pathlib import Path
from math import pi
import bpy,sys
from mathutils import Matrix,Vector

sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build import HERE,STUDY,OUT,movement as rig

spec=spec_from_file_location('bench',HERE.parent/'metals'/'proof.py')
bench=module_from_spec(spec)
spec.loader.exec_module(bench)
bench.HERE=HERE
bench.STUDY=STUDY

VIEWS={
    'standby':((6.89,10.479,4.674),(.03,.284,3.446),26),
    'eye':((-.409,4.082,1.648),(.151,1.921,1.864),26),
    'wide':((10.716,13.628,7.268),(0,3.134,2.677),27),
    'port':((-10.216,10.96,6.113),(-.627,3.226,2.862),24),
    'lift':((-5.36,4.841,4.714),(-1.505,3.696,2.914),31),
    'reach':((-6.256,9.22,7.452),(-.516,3.424,3.718),29),
    'drawer':((-2.436,3.241,2.116),(.554,2.376,1.825),28),
    'receipt':((2.339,3.649,2.15),(.924,2.181,1.787),27),
    'rear':((-6.316,-11.623,7.657),(.213,.43,3.348),29),
}

TIMES={'standby':0.,'eye':0.,'wide':.421,'port':.409,'lift':.35,
       'reach':.436,'drawer':.755,'receipt':.887,'rear':0.}


def load(path):
    existing=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path),import_pack_images=True)
    return {obj.name.split('.')[0]:obj for obj in set(bpy.data.objects)-existing}


def place(objects,base,heading):
    transform=Matrix.Translation(rig.blender(base)) @ Matrix.Rotation(-heading*pi*.5,4,'Z')
    for obj in objects.values():
        if obj.parent is None:
            obj.matrix_world=transform @ obj.matrix_world


def carrier(bay,heading,amount,missing):
    nodes=load(OUT.parent/'hauler'/'tern_h8.glb')
    if amount>0.:
        suffix=str(bay)
        slide=rig.ease(amount,.43,.84)
        lift=rig.ease(amount,.30,.43)-rig.ease(amount,.84,1.)
        for key in ('StageA_','StageB_'):
            nodes[key+suffix].location.x+=heading*rig.STROKE*.5*slide
        nodes['Lift_'+suffix].location.z+=.268*lift
        for side in ('L','R'):
            for i,tag in [(-1,'A'),(1,'F')]:
                lock=nodes['Lock_'+suffix+side+tag]
                lock.rotation_mode='XYZ'
                lock.rotation_euler.x=i*pi*.5
            for end in ('F','R'):
                key=end+side
                nodes['Outrigger_'+key].location.x=2.779 if side=='R' else -2.779
                nodes['Ram1_'+key].location.z=-.578
                nodes['Ram2_'+key].location.z=-.912
                nodes['Shoe_'+key].location.z=-1.435
    for prefix in ('Pod_','Manifest_'):
        nodes[prefix+'%02d'%(missing+1)].hide_render=True
    bpy.context.view_layer.update()
    place(nodes,(0,0,rig.DOCK_Z),heading)


def stage(view):
    depot=load(OUT.parent/'works'/'depot.glb')
    depot['StockFrontRight'].hide_render=True
    heading=args.heading if args.heading is not None else (-1 if view=='port' else 1)
    slot=args.slot
    time=TIMES[view] if args.time is None else args.time
    pose=rig.pose(slot,heading,time)
    nodes=load((STUDY if args.study else OUT)/'handler.glb')
    for key,delta in rig.offsets(pose).items():
        nodes[key].location+=Vector(rig.blender(delta))
    nodes['Lines'].scale.z=pose['rope']
    nodes['TransferLive'].hide_render=not pose['active']
    for i in range(rig.SLATS):
        pos,angle=rig.slat(i,pose['door'])
        obj=nodes['Shutter%02d'%i]
        obj.location=rig.blender(pos)
        obj.rotation_mode='XYZ'
        obj.rotation_euler.x=angle
    if view in ('standby','eye','rear'):
        return
    carrier(1+slot//3,heading,pose['table'],slot)
    if pose['visible'] or pose['truck']:
        p=pose['payload']
        if pose['truck']:
            x,y,z=rig.truck(slot,heading)
            amount=pose['table']
            slide=rig.ease(amount,.43,.84)
            lift=rig.ease(amount,.30,.43)-rig.ease(amount,.84,1.)
            p=(x,y+.268*lift,z-rig.STROKE*(1.-slide))
        place(load(OUT.parent/'cargo'/(args.load+'.glb')),p,heading)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--shot',nargs='+',choices=VIEWS,default=['wide'])
    p.add_argument('--slot',type=int,choices=range(9),default=7)
    p.add_argument('--heading',type=int,choices=(-1,1))
    p.add_argument('--time',type=float)
    p.add_argument('--load',default='dewar')
    p.add_argument('--prefix',default='')
    p.add_argument('--width',type=int,default=1280)
    p.add_argument('--samples',type=int,default=8)
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    bench.args=args
    bench.stage=stage
    bench.VIEWS=VIEWS
    STUDY.mkdir(parents=True,exist_ok=True)
    for shot in args.shot:
        bench.shot(shot)
