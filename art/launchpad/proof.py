"""CPU Cycles inspection of the L01 and G01 assemblies. No scene is saved."""
from argparse import ArgumentParser
from pathlib import Path
from math import pi
import sys,bpy
import json
from mathutils import Matrix,Vector
from importlib.util import spec_from_file_location,module_from_spec
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from site_build import HERE,STUDY,flight

spec=spec_from_file_location('apron',HERE.parent/'freight'/'proof.py')
apron=module_from_spec(spec)
spec.loader.exec_module(apron)
bench=apron.bench
bench.HERE=HERE
bench.STUDY=STUDY

VIEWS={
    'lift':((-13.683,10.784,5.041),(-9.792,0,3.411),26),
    'claw':((-12.536,3.404,5.417),(-10.665,.164,4.961),37),
    'under':((-5.117,-.145,2.761),(-10.137,.104,2.781),25),
    'reach':((-8.836,6.263,5.296),(-6.821,0,4.966),28),
    'approach':((-11.327,-12.522,2.618),(-10.032,0,2.226),32),
    'handoff':((-6.528,1.071,4.97),(-3.617,0,5.042),33),
    'launch':((-23.668,30.344,13.148),(.165,-.492,5.051),28),
    'site':((22.317,30.117,12.922),(.115,0,5.181),28),
    'plan':((-2.417,13.449,45.688),(-.483,.175,1.224),29),
    'couple':((5.729,8.973,8.479),(6.831,0,8.326),31),
    'launch_rear':((15.14,-30.112,10.841),(.397,0,5.93),28),
    'inspect':((-4.083,8.761,2.57),(0,0,6.731),16),
    'desk':((-4.18,10.622,2.518),(-5.85,8.214,1.893),32),
}
GALLERY={
    'gallery':((10.136,13.912,6.032),(-.269,-.119,1.755),28),
    'glazing':((-9.735,-14.061,5.611),(.379,-1.014,1.995),30),
    'gallery_door':((-.697,8.672,2.258),(-.112,3.466,1.923),27),
    'gallery_lock':((-.428,2.979,2.212),(.309,.916,1.824),18),
    'inside':((.138,.257,2.236),(-.079,-3.783,1.886),17),
    'inside_rear':((.176,-3.067,2.24),(.083,.779,1.968),17),
    'gallery_console':((1.162,-1.918,2.193),(-.316,-3.689,1.826),24),
    'gallery_seat':((-.668,-.291,2.159),(-2.867,-3.569,1.763),29),
    'gallery_sight':((-2.735,-3.027,1.91),(-2.735,-28,2.157),23),
    'gallery_relay':((2.735,-3.027,1.91),(2.735,-28,2.157),23),
    'gallery_stores':((1.483,-2.083,2.041),(3.505,.117,1.923),23),
    'gallery_flight':((-2.136,-2.148,2.143),(-3.183,.401,2.067),29),
    'gallery_hold':((-1.309,-1.021,2.134),(-1.679,.332,1.972),23),
    'gallery_lift':((-2.094,-1.019,2.352),(-1.652,.331,1.958),23),
    'gallery_pose':((-1.042,-3.267,1.456),(-2.748,-3.263,1.318),26),
    'gallery_keys':((-1.881,-3.099,1.829),(-2.631,-3.492,1.578),37),
    'scope':((0,-3.177,2.292),(0,-275,7.953),76),
    'gallery_view':((0,-2.793,2.29),(0,-8.917,2.304),27),
}
VIEWS.update(GALLERY)


def cargo(pos,yaw):
    apron.cargo('electronics',pos,yaw)


def install_lift(view):
    """The sled moves as a unit with the turntable until the loader grips."""
    turn=lift=1.
    reach=release=0.
    clear=1.
    if view=='approach':
        lift=turn=0.
    if view in ('claw','lift'):
        clear=0.
    if view in ('launch','site','inspect','plan','under'):
        reach=.368
    if view in ('reach','handoff','couple','launch_rear'):
        reach=1.
    if view=='handoff':
        clear=0.
        release=1.
    connect=1. if args.tanker or view in ('site','couple') else 0.
    offsets,yaw=flight.rig(turn,lift,clear,reach,release,connect,connect)
    ops={k:Matrix.Translation(flight.blender(v)) for k,v in offsets.items()}
    ops['LaunchTable'] @= Matrix.Rotation(yaw,4,'Z')
    ops['LaunchFuelGauge']=Matrix.Diagonal((.42,1.,1.,1.))
    ops['LaunchCargoGauge']=Matrix.Diagonal((.78,1.,1.,1.))
    ops['LaunchHold']=None
    if args.idle:
        ops.update({k:None for k in ('LaunchHold','LaunchStatus','LaunchReady','LaunchFlood')})
    bench.install('launch',operations=ops)
    bench.install('sled',flight.RAIL_X,0,flight.LIFT*lift,yaw)
    if view!='approach':
        cargo(flight.payload(clear,reach),yaw)
    else:
        cargo((flight.RAIL_X,1.35,0.),yaw)
    for k in [-1,1]:
        bench.install('rail',flight.RAIL_X,k*14)


def ship(path,offset=(0,0,0),open_hatch=True):
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path),import_pack_images=True)
    transform=Matrix.Translation(Vector(flight.blender(flight.L01['TankerRoot']))+Vector(offset))
    for obj in set(bpy.data.objects)-before:
        if obj.parent is None:
            obj.matrix_world=transform @ obj.matrix_world
        if open_hatch and obj.name.split('.')[0]=='CargoShutter':
            obj.location.z+=1.60


def operator(base,angle=0.,clip='IdleInez',frame=23):
    """Stage the actual authored crew action in memory for a fit proof."""
    path=HERE.parent/'crew'/'traverse.blend'
    indoor=clip=='Seated'
    layers=({'InnerGloves','Headset','Coveralls','DeckShoes','FaceInez','InezStation'} if indoor
            else {'Pressure','Helmet','Gauntlets','Overshoes','Rucksack','Beams','InezEVA'})
    with bpy.data.libraries.load(str(path),link=False) as (src,dst):
        dst.objects=src.objects
        dst.actions=[clip]
    root=Matrix.Translation(base) @ Matrix.Rotation(angle,4,'Z')
    scene=bpy.context.scene
    for obj in dst.objects:
        scene.collection.objects.link(obj)
        if obj.type=='ARMATURE':
            obj.animation_data_create().action=dst.actions[0]
        elif obj.type=='MESH':
            obj.hide_render=obj.name.split('.')[0] not in layers
        if obj.parent is None:
            obj.matrix_world=root @ obj.matrix_world
    scene.frame_set(frame)
    bpy.context.view_layer.update()


def gallery(view):
    actions={}
    if view=='gallery_lift':
        actions['CutoffGuard']=Matrix.Rotation(-1.72,4,'X')
        actions['CutoffButton']=Matrix.Translation((0,.033,0))
    else:
        actions['CutoffLight']=None
    for key in ('GalleryOuter','GalleryInner'):
        opening=(view=='gallery_door' and key=='GalleryOuter') or (
            view in ('gallery_lock','inside_rear') and key=='GalleryInner')
        if opening:
            for suffix,s in [('Left',-1),('Right',1)]:
                actions[key+suffix]=Matrix.Translation((s*flight.G_SHIFT,0,0))
        else:
            actions[key+'Signal']=None
    bench.install('gallery',operations=actions)
    if view in ('gallery_pose','gallery_keys'):
        operator((-2.735,-3.027,.64),pi,'Seated',31)
    doc=(STUDY if args.study else HERE.parents[1]/'assets'/'launchpad')/'gallery.json'
    for name,info in json.loads(doc.read_text())['lights'].items():
        color=tuple(apron.materials.linear(info['colour_srgb'].removeprefix('#')))
        width=1.64 if name.startswith('Cabin') else .921
        mult=79 if name.startswith('Cabin') else 46
        bench.studio.add_light(name,'AREA',flight.blender(info['position']),
            flight.blender(info['target']),color,info['energy']*mult,width,width*.901)
    if view in ('scope','gallery_view','inside','gallery_console','gallery_seat','gallery_sight','gallery_relay'):
        bpy.data.objects['Study_dust'].scale=(5,6.322,1)
        bench.install('launch',y=-275,operations={'LaunchReady':None,'OxygenFlow':None,'HydrogenFlow':None})
        if args.tanker:
            ship(args.tanker,(0,-275,0),open_hatch=False)


def stage(view):
    if view in GALLERY:
        gallery(view)
        return
    install_lift(view)
    if args.tanker:
        ship(args.tanker)


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--study',action='store_true')
    parser.add_argument('--tanker',type=Path)
    parser.add_argument('--idle',action='store_true')
    parser.add_argument('--shot',nargs='+',choices=VIEWS,default=['launch'])
    parser.add_argument('--prefix',default='')
    parser.add_argument('--width',type=int,default=1280)
    parser.add_argument('--samples',type=int,default=7)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    args.distant=False
    bench.args=args
    bench.VIEWS=VIEWS
    bench.stage=stage
    STUDY.mkdir(parents=True,exist_ok=True)
    for view in args.shot:
        bench.shot(view)
