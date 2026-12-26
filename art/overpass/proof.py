"""S13 Cycles scale studies. All posing and cargo movement is in memory."""
from argparse import ArgumentParser
from importlib.util import spec_from_file_location,module_from_spec
from math import pi
from pathlib import Path
import sys,bpy
from mathutils import Vector,Matrix
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build import HERE,OUT,STUDY,SECTIONS,route
spec=spec_from_file_location('launch_studio',HERE.parent/'launchpad'/'proof.py')
studio=module_from_spec(spec)
spec.loader.exec_module(studio)
bench=studio.bench
bench.HERE=HERE
bench.STUDY=STUDY
library=studio.apron.library

VIEWS={
    'crossing':((12.705,38.453,14.791),(1.324,-.08,3.21),26),
    'profile':((2.117,-42.471,8.735),(.019,0,3.637),29),
    'arch':((-1.193,16.804,3.884),(.027,0,3.528),29),
    'approach':((-26.571,7.925,3.916),(-20.651,.813,1.812),31),
    'control':((-21.349,3.816,1.733),(-22.326,1.529,1.217),26),
    'under':((4.951,4.128,1.688),(1.725,-1.703,2.736),22),
    'walk':((4.92,6.371,1.661),(4.976,-.84,2.894),19),
    'rack':((-16.381,3.656,5.839),(-15.338,.041,4.042),33),
    'roller':((-20.816,3.549,1.712),(-20.147,1.241,1.549),43),
    'crosshead':((5.149,5.448,8.357),(1.429,-.785,5.793),26),
    'rail':((-24.418,1.882,2.832),(-23.047,-.329,1.062),27),
    'tern':((-10.426,14.059,5.661),(.037,.314,3.014),33),
    'rover':((9.341,-13.177,4.742),(-.243,.273,2.852),28),
    'over':((2.046,31.281,28.405),(-1.891,-.021,2.342),25),
}


def vehicle(x,y,yaw,rover):
    parts=library('rover' if rover else 'hauler','kestrel_s6' if rover else 'tern_h8')
    transform=Matrix.Translation((x,y,0)) @ Matrix.Rotation(yaw,4,'Z')
    for key,obj in parts.items():
        if key.startswith('SampleCase_'):
            obj.hide_render=True
        if obj.parent is None:
            obj.matrix_world=transform @ obj.matrix_world


def carrier(x,cargo='electronics'):
    pos,angle,roll=route.pose(x)
    g=Matrix.Translation(route.blender(pos)) @ Matrix.Rotation(-angle,4,'Y') @ Matrix.Rotation(-pi/2,4,'Z')
    for key,o in library('industry','sled').items():
        o.matrix_world=g @ Matrix.Translation(o.location)
        if key.startswith('Sled') and key.endswith('Roller'):
            o.matrix_world @= Matrix.Rotation(roll,4,'X')
    if cargo:
        root=g @ Matrix.Translation((0,0,1.35))
        for o in library('cargo',cargo).values():
            o.matrix_world=root @ Matrix.Translation(o.location)


def stage(view):
    bpy.data.objects['Study_dust'].scale=(4.431,2.816,1)
    controls={k+'Drum':Matrix.Rotation(.619,4,'Y') for k in ('Inbound','Outbound')}
    if args.idle:
        for key in ('InboundSignal','OutboundSignal','SpanSignal','SpanRoadLight','SpanGuide',
                    'InboundPortalLight','OutboundPortalLight','OverpassStatus'):
            controls[key]=None
    if args.glb:
        path=(STUDY if args.study else OUT)/'overpass.glb'
        bpy.ops.import_scene.gltf(filepath=str(path))
        for name,delta in controls.items():
            obj=bpy.data.objects[name]
            if delta is None:
                obj.hide_render=True
            else:
                obj.matrix_local @= delta
    elif args.kit:
        for seg,(offset,_) in SECTIONS.items():
            bench.install(seg,x=offset,operations=controls)
    else:
        bench.install('overpass',operations=controls)
    if view in ('crossing','profile','approach','rail','over','control'):
        for k in (-1,1):
            bench.install('rail',25*k,yaw=-pi/2)
    if view in ('approach','rail','roller','control'):
        carrier(-21.062 if view!='rail' else -23.464,'dewar')
    elif view in ('crossing','profile','over','rack'):
        carrier(-15.286,'electronics')
        if view!='rack':
            carrier(-1.895,'cable')
            carrier(16.241,'dewar')
    else:
        carrier(-1.137,'dewar')
    if view in ('tern','rover','arch','crossing','walk','under','over'):
        vehicle(route.LANES[0],.734,0.,False)
        vehicle(route.LANES[1],-.981,pi,view in ('rover','under'))
    if view in ('tern','rover','arch','crossing','over'):
        studio.operator((route.PATH,1.162,0.),.28,'Walk',15)
    if not args.idle:
        for i,x in enumerate([*route.LANES,route.PATH]):
            bench.studio.add_light('Underlight'+str(i),'AREA',(x,0,4.777),(x,0,.241),
                                   (1.,.776,.614),101.,1.104,.372)


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--study',action='store_true')
    source=parser.add_mutually_exclusive_group()
    source.add_argument('--kit',action='store_true')
    source.add_argument('--glb',action='store_true')
    parser.add_argument('--idle',action='store_true')
    parser.add_argument('--prefix',default='')
    parser.add_argument('--shot',nargs='+',choices=VIEWS,default=['crossing'])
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
