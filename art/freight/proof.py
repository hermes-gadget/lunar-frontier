"""CPU Cycles turnaround. Vehicle rigs are posed in memory and never saved."""
from argparse import ArgumentParser
from importlib.util import spec_from_file_location,module_from_spec
from pathlib import Path
from math import pi
import bpy,sys
from mathutils import Matrix,Vector
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from works import HERE,STUDY,rig,materials

spec=spec_from_file_location('bench',HERE.parent/'metals'/'proof.py')
bench=module_from_spec(spec)
spec.loader.exec_module(bench)
bench.STUDY=STUDY
bench.HERE=HERE
VIEWS={
    'cold':((6.83,8.076,5.16),(.102,.19,2.461),29),
    'cold_rear':((-5.621,-7.613,3.891),(-.06,-.141,2.536),27),
    'intake':((-.234,5.836,2.59),(.01,1.244,2.255),30),
    'cold_side':((7.11,2.771,3.39),(.091,0,2.68),24),
    'dispatch':((13.816,-15.633,9.273),(.062,0,2.311),30),
    'entry':((-4.514,-15.711,3.074),(-.35,0,3.119),29),
    'truck':((11.672,12.394,6.283),(-.08,.133,2.487),28),
    'rover':((-13.841,10.474,5.288),(-.214,-.513,2.901),28),
    'rover_arm':((3.524,-4.823,3.378),(-1.11,-1.576,2.095),36),
    'pickup':((11.686,5.489,3.319),(.621,.156,3.176),27),
    'spreader':((6.036,2.361,4.424),(2.546,-.337,2.948),33),
    'bay':((5.872,-2.878,4.621),(2.368,-.146,2.857),29),
    'station':((6.997,3.176,2.756),(3.461,4.468,1.892),32),
    'booth':((-6.661,-5.524,2.103),(-3.731,-3.617,1.364),31),
}


def library(family,stem):
    path=HERE.parent/family/(stem+'.blend')
    with bpy.data.libraries.load(str(path),link=False) as (src,dst):
        dst.objects=src.objects
    for obj in dst.objects:
        bpy.context.scene.collection.objects.link(obj)
    return {o.name.split('.')[0]:o for o in dst.objects}


def cargo(name,base,yaw=0.,tint=None):
    parts=library('cargo',name)
    if tint:
        mat=parts['ColorBand'].data.materials[0]
        rgba=(*materials.linear(tint),1)
        mat.diffuse_color=rgba
        mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=rgba
    transform=Matrix.Translation(rig.blender(base)) @ Matrix.Rotation(yaw,4,'Z')
    for o in parts.values():
        o.matrix_world=transform @ Matrix.Translation(o.location)


def volatile(name,x):
    path=HERE.parents[1]/'assets'/'volatiles'/(name+'.glb')
    existing=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path),import_pack_images=True)
    for obj in set(bpy.data.objects)-existing:
        if obj.parent is None:
            obj.matrix_world=Matrix.Translation((x,0,1.35)) @ Matrix.Rotation(-pi/2,4,'Z') @ obj.matrix_world


def cold(view):
    switch={'ColdOxygen' if args.gas=='hydrogen' else 'ColdHydrogen':None}
    if args.idle:
        switch={n:None for n in ('ColdOxygen','ColdHydrogen','ColdPulse','ColdStatus')}
    bench.install('cold',operations=switch)
    for k in [-1,1]:
        bench.install('rail',3.5*k,yaw=-pi/2)
        bench.carrier(None,3.453*k)
    cargo('dewar',(3.453,1.35,0),-pi/2,'269376' if args.gas=='oxygen' else '8450B9')
    if (HERE.parents[1]/'assets'/'volatiles'/(args.gas+'.glb')).is_file():
        volatile(args.gas,-3.453)


def vehicle(rover,active_bay,missing):
    if rover:
        nodes=library('rover','kestrel_s6')
        for key in ('SampleCase_0','SampleCase_1'):
            nodes[key].hide_render=True
    else:
        nodes=library('hauler','tern_h8')
        if active_bay:
            suffix=str(active_bay)
            for key in ('StageA_','StageB_'):
                nodes[key+suffix].location.x=rig.SLIDE*.5
            for sign,side in [(-1,'L'),(1,'R')]:
                for i,tag in [(-1,'A'),(1,'F')]:
                    nodes['Lock_'+suffix+side+tag].rotation_euler.x=i*pi*.5
                for end in ('F','R'):
                    key=end+side
                    nodes['Outrigger_'+key].location.x=sign*2.779
                    nodes['Ram1_'+key].location.z=-.578
                    nodes['Ram2_'+key].location.z=-.912
                    nodes['Shoe_'+key].location.z=-1.435
        for prefix in ('Pod_','Manifest_'):
            for n in missing:
                nodes[prefix+'%02d'%n].hide_render=True
    for obj in nodes.values():
        if obj.parent is None:
            obj.location.x+=rig.LANE_X


def exchange(view):
    rover=view in ('rover','rover_arm')
    board=view in ('dispatch','bay','spreader','truck','pickup')
    target=rig.ROVER if rover else rig.TRUCK_SLOTS[4] if board else rig.RAIL
    if view in ('dispatch','truck','rover'):
        target=(target[0],3.623 if board else 2.199,target[2])
    if view=='pickup':
        target=(3.276,rig.TRAVEL_Y,-2.478)
    if view=='entry' or view=='booth':
        target=rig.HOME
    offsets,scale=rig.pose(target,1. if target!=rig.HOME else 0.)
    ops={key:Matrix.Translation(rig.blender(value)) for key,value in offsets.items()}
    ops['DispatchLines'] @= Matrix.Diagonal((1,1,scale,1))
    if args.idle:
        ops.update({key:None for key in ('DispatchStatus','DispatchGuide','DispatchActive')})
    else:
        ops['DispatchActive' if target==rig.HOME else 'DispatchGuide']=None
    bench.install('dispatch',operations=ops)
    for k in [-1,1]:
        bench.install('rail',rig.RAIL_X,k*7)
    bench.carrier(None,rig.RAIL_X,-rig.STATION_Z,0)
    if view not in ('booth','entry'):
        vehicle(rover,2 if board else 0,[5])
    if target!=rig.HOME:
        cargo('electronics' if rover else 'dewar',target)


def stage(view):
    if view in ('cold','cold_rear','cold_side','intake'):
        cold(view)
    else:
        exchange(view)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--idle',action='store_true')
    p.add_argument('--gas',choices=('oxygen','hydrogen'),default='hydrogen')
    p.add_argument('--shot',nargs='+',choices=VIEWS,default=['cold'])
    p.add_argument('--prefix',default='')
    p.add_argument('--width',type=int,default=1280)
    p.add_argument('--samples',type=int,default=8)
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    args.distant=False
    bench.args=args
    bench.stage=stage
    bench.VIEWS=VIEWS
    STUDY.mkdir(parents=True,exist_ok=True)
    for shot in args.shot:
        bench.shot(shot)
