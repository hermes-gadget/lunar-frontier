"""Cycles study bench for the modular processing cells and T01 carriers."""
from argparse import ArgumentParser
from importlib.util import module_from_spec,spec_from_file_location
from pathlib import Path
from math import pi
import sys,tempfile
import bpy
from mathutils import Matrix,Vector

HERE=Path(__file__).resolve().parent
STUDY=Path(tempfile.gettempdir())/'lf-art'/'metals'
LINE=HERE.parent/'industry'
sys.dont_write_bytecode=True
spec=spec_from_file_location('studio',HERE.parent/'habitat'/'proof.py')
studio=module_from_spec(spec)
spec.loader.exec_module(studio)

PAYLOADS=['silica','ilmenite','titanium','glass','valves','lenses']
VIEWS={
    'line':((2.73,11.716,5.224),(0,0,1.472),32),
    'raw':((2.334,5.312,3.517),(0,0,1.748),31),
    'finished':((1.776,5.567,3.686),(0,0,1.748),32),
    'smelter':((6.851,8.192,5.498),(0,.083,2.104),32),
    'smelter_rear':((-5.618,-7.619,3.714),(.177,-.281,2.411),27),
    'induction':((-.411,5.876,2.473),(-.33,1.233,2.372),32),
    'assembler':((6.719,8.294,4.968),(.144,0,1.952),33),
    'assembler_rear':((-6.81,-7.149,3.417),(.141,-.133,1.982),31),
    'lathe':((-.996,4.686,2.174),(0,1.15,1.899),29),
    'junction':((5.968,7.244,5.561),(0,-.197,1.023),32),
    'dispatch_eye':((3.611,4.731,1.66),(.065,.867,1.361),32),
    'branch':((-4.413,-6.081,4.952),(0,.127,1.081),32),
    'transfer':((1.184,-3.611,4.45),(.076,-.166,1.436),29),
    'junction_eye_branch':((3.721,-3.944,1.66),(0,-.227,1.228),29),
    'layout':((7.23,19.47,10.70),(.143,0,1.947),27),
}


def install(model,x=0,y=0,z=0,yaw=0,operations=None):
    core=model in ('rail','sled')
    if args.distant and (core or model in PAYLOADS):
        model+='_far'
    path=(LINE if core else (STUDY if args.study else HERE))/(model+'.blend')
    with bpy.data.libraries.load(str(path),link=False) as (src,dst):
        dst.objects=src.objects
    pose=Matrix.Translation((x,y,z)) @ Matrix.Rotation(yaw,4,'Z')
    for obj in dst.objects:
        if obj.type!='MESH':
            continue
        bpy.context.scene.collection.objects.link(obj)
        key=obj.name.split('.')[0]
        adjust=(operations or {}).get(key,Matrix.Identity(4))
        if adjust is None:
            obj.hide_render=True
            continue
        obj.matrix_world=pose @ Matrix.Translation(obj.location) @ adjust


def carrier(model,x,y=0,yaw=-pi/2):
    install('sled',x,y,0,yaw)
    if model:
        install(model,x,y,1.35,yaw)


def stage(view):
    if view in ('raw','finished','line'):
        samples=PAYLOADS[:3] if view=='raw' else PAYLOADS[3:] if view=='finished' else PAYLOADS
        for i,m in enumerate(samples):
            x=2*(i-(len(samples)-1)*.5)
            install('rail',x,yaw=-pi/2)
            carrier(m,x)
        return
    if view in ('junction','dispatch_eye','branch','transfer','junction_eye_branch'):
        a={'junction':0,'dispatch_eye':0,'branch':-pi/2,
           'transfer':-pi/4,'junction_eye_branch':-pi/4}[view]
        install('junction',operations={'Turntable':Matrix.Rotation(a,4,'Z'),
                 'BranchIn':None,'BranchOut':Matrix.Identity(4),
                 'RouteLeft':None,
                 'RouteThrough':None if a else Matrix.Identity(4),
                 'RouteBranch':Matrix.Identity(4) if a else None})
        carrier('valves',0,0,a-pi/2)
        install('rail',0,-3.5,0,pi)
        for k in (-1,1):
            install('rail',k*3.5,yaw=-pi/2)
        if view=='junction':
            carrier('silica',-3.31)
            carrier('lenses',0,-3.613,pi)
        return
    if view=='layout':
        install('smelter',-7)
        install('assembler',7)
        install('junction',operations={'BranchIn':None,'RouteBranch':None,'RouteLeft':None})
        for k in (-1,1):
            for x in (3.5,10.5):
                install('rail',k*x,yaw=-pi/2)
        install('rail',0,-3.5,yaw=pi)
        for x,m in [(-10.41,'ilmenite'),(-3.43,'titanium'),(3.32,'glass'),(10.5,'valves')]:
            carrier(m,x)
        return
    model='smelter' if view.startswith('smelter') or view=='induction' else 'assembler'
    rig={}
    if args.cold:
        for n in ('SmelterHeat','SmelterStatus','ToolLight','AssemblerStatus','AssemblerBlank'):
            rig[n]=None
    install(model,operations=rig)
    for k in [-1,1]:
        install('rail',k*3.5,yaw=-pi/2)
    carrier('ilmenite' if model=='smelter' else 'glass',-3.657)
    carrier('titanium' if model=='smelter' else 'valves',3.377)


def shot(view):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=args.samples
    scene.cycles.max_bounces=5
    scene.cycles.diffuse_bounces=2
    scene.cycles.glossy_bounces=3
    scene.cycles.use_denoising=True
    scene.render.resolution_x=args.width
    scene.render.resolution_y=round(args.width*.5625)
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='PNG'
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    scene.world=bpy.data.worlds.new('Study vacuum')
    scene.world.use_nodes=True
    nodes=scene.world.node_tree.nodes
    link=scene.world.node_tree.links.new
    ambient=nodes.get('Background')
    ambient.inputs['Color'].default_value=(.687,.806,1,1)
    ambient.inputs['Strength'].default_value=.294
    space=nodes.new('ShaderNodeBackground')
    space.inputs['Color'].default_value=(.0001,.0002,.0004,1)
    light_path=nodes.new('ShaderNodeLightPath')
    mix=nodes.new('ShaderNodeMixShader')
    link(light_path.outputs['Is Camera Ray'],mix.inputs[0])
    link(ambient.outputs[0],mix.inputs[1])
    link(space.outputs[0],mix.inputs[2])
    link(mix.outputs[0],nodes.get('World Output').inputs[0])
    studio.ground_plane()
    floor=bpy.data.objects['Study_dust']
    floor.scale=(2,1.33,1)
    sun=(-4.72,-.816,2.878) if 'rear' in view or view in ('branch','transfer','junction_eye_branch') else (5.837,3.829,4.123)
    studio.add_light('Sun','SUN',sun,(0,0,0),(1,.921,.865),6.131)
    stage(view)
    eye,target,lens=VIEWS[view]
    cam=bpy.data.objects.new('Inspection',bpy.data.cameras.new('Study optic'))
    scene.collection.objects.link(cam)
    cam.location=eye
    cam.rotation_euler=(Vector(target)-Vector(eye)).to_track_quat('-Z','Y').to_euler()
    cam.data.lens=lens
    scene.camera=cam
    scene.render.filepath=str(STUDY/(args.prefix+view+'.png'))
    bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--distant',action='store_true')
    p.add_argument('--cold',action='store_true')
    p.add_argument('--shot',choices=VIEWS,nargs='+',default=['line'])
    p.add_argument('--width',type=int,default=1280)
    p.add_argument('--samples',type=int,default=8)
    p.add_argument('--prefix',default='')
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    STUDY.mkdir(parents=True,exist_ok=True)
    for view in args.shot:
        shot(view)
