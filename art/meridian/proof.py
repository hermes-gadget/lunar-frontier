"""CPU Cycles fit studies. Read the published rig, pose in memory and discard."""
from argparse import ArgumentParser
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
from math import radians
import bpy,sys
from mathutils import Matrix

sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from build import HERE,STUDY,OUT,plan

spec=spec_from_file_location('bench',HERE.parent/'metals'/'proof.py')
bench=module_from_spec(spec)
spec.loader.exec_module(bench)
bench.HERE=HERE
bench.STUDY=STUDY
VIEWS={
    'hero':((8.264,12.286,7.462),(0,.016,3.467),32),
    'front':((.126,12.169,4.703),(0.,0.,3.422),28),
    'eye':((-5.164,9.816,1.687),(-.023,.143,3.332),24),
    'console':((.724,4.678,1.716),(.042,2.54,1.046),25),
    'panel':((-.153,3.734,1.644),(0.,2.719,1.152),22),
    'connector':((-1.913,3.64,1.351),(-1.073,2.582,1.05),30),
    'yoke':((6.214,1.752,4.317),(2.419,.03,3.792),28),
    'rear':((-6.22,-11.826,5.514),(0.,0.,3.266),32),
    'thermal_rear':((2.861,-7.946,3.534),(.018,-.033,4.659),29),
    'vertical':((-5.142,8.366,13.758),(.053,.02,3.848),28),
    'optic':((-2.412,3.736,8.728),(-1.218,-.061,5.872),37),
    'cells':((1.042,8.517,8.969),(.013,.234,4.862),37),
    'dark':((5.443,12.661,2.137),(.067,.245,3.427),32),
    'walk':((-.607,4.551,1.712),(-.052,2.621,1.179),22),
    'orbit':((19.451,38.919,13.112),(.09,.0,.0),25),
    'scope':((-4.039,49.432,2.187),(.039,.01,.26),31),
    'bus':((5.048,8.764,4.148),(.041,.221,.092),29),
    'orbital_rear':((-19.527,-38.05,-11.15),(.01,.012,0),25),
}


def load(stem):
    if args.master:
        path=(STUDY if args.study else HERE)/(stem+'.blend')
        with bpy.data.libraries.load(str(path),link=False) as (src,dst):
            dst.objects=src.objects
        for obj in dst.objects:
            bpy.context.scene.collection.objects.link(obj)
    else:
        path=(STUDY if args.study else OUT)/(stem+'.glb')
        bpy.ops.import_scene.gltf(filepath=str(path),import_pack_images=True)
    return bpy.data.objects


def ground(view):
    objects=load('receiver')
    def axis(name,angle,ax):
        node=objects[name]
        node.matrix_local=Matrix.Translation(node.location) @ Matrix.Rotation(radians(angle),4,ax)
    elev=90 if view=='vertical' else 15 if view in ('front','eye') else plan.PARK
    yaw=-13 if view=='hero' else 25 if view in ('dark','vertical') else 0
    axis('Azimuth',yaw if args.yaw is None else args.yaw,'Z')
    axis('Elevation',elev if args.elevation is None else args.elevation,'X')
    dark=view in ('dark','walk') or args.dark
    for node,label,_ in plan.STATES:
        objects[node].hide_render=label!=args.state
    for key in ('FaceMarks','DarkMarks','YokeMarks'):
        objects[key].hide_render=not dark
    if dark:
        scene=bpy.context.scene
        objects['Sun'].hide_render=True
        scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.069
        for key,target,energy in [('FieldLight',(0.,2.702,.642),9.5),
                                  ('ServiceLight',(.32,-2.137,.376),12.8)]:
            bench.studio.add_light(key+'Pool','AREA',objects[key].location,target,
                                   (1.,.746,.525),energy,.858,.122)
        if not args.no_suit:
            bench.studio.add_light('Visor','AREA',VIEWS[view][0],VIEWS[view][1],
                                   (.635,.758,1.),26 if view=='walk' else 193,.21,.062)


def orbit():
    objects=load('relay')
    objects['Study_dust'].hide_render=True
    for key in ('PortWing','StarboardWing'):
        obj=objects[key]
        obj.matrix_local=Matrix.Translation(obj.location) @ Matrix.Rotation(radians(args.sun),4,'X')
    g=objects['Steering']
    g.matrix_local=(Matrix.Translation(g.location) @ Matrix.Rotation(radians(args.yaw or 0.),4,'Z')
                    @ Matrix.Rotation(radians(args.elevation or 0.),4,'X'))


def stage(view):
    if view in ('orbit','scope','bus','orbital_rear'):
        orbit()
    else:
        ground(view)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--master',action='store_true')
    p.add_argument('--dark',action='store_true')
    p.add_argument('--no-suit',action='store_true')
    p.add_argument('--yaw',type=float)
    p.add_argument('--sun',type=float,default=24.)
    p.add_argument('--elevation',type=float)
    p.add_argument('--state',choices=['WAIT','SEEK','LINK'],default='LINK')
    p.add_argument('--width',type=int,default=1200)
    p.add_argument('--samples',type=int,default=7)
    p.add_argument('--shot',nargs='+',choices=VIEWS,default=['hero'])
    p.add_argument('--prefix',default='')
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    STUDY.mkdir(parents=True,exist_ok=True)
    bench.stage=stage
    bench.args=args
    bench.VIEWS=VIEWS
    for view in args.shot:
        bench.shot(view)
