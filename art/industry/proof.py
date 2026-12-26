"""Construct a temporary industrial line from source models for Cycles review."""
from argparse import ArgumentParser
from pathlib import Path
from importlib.util import module_from_spec,spec_from_file_location
from math import pi
import sys,tempfile
import bpy
from mathutils import Vector,Matrix

HERE=Path(__file__).resolve().parent
TEMP=Path(tempfile.gettempdir())/'lf-art'/'industry'
sys.dont_write_bytecode=True
spec=spec_from_file_location('lighting',HERE.parent/'habitat'/'proof.py')
lighting=module_from_spec(spec)
spec.loader.exec_module(lighting)

VIEWS={
    'variants':((5.155,17.461,9.832),(.786,.213,1.861),31),
    'grade':((.096,5.637,.83),(-.172,1.379,1.062),32),
    'line':((6.436,3.631,4.925),(0,.35,1.311),30),
    'traffic':((2.46,6.13,2.137),(0,.912,1.484),30),
    'shuttle':((2.216,-.061,2.041),(0,-1.012,1.421),39),
    'track':((2.56,-3.143,1.37),(0,-3.828,.69),41),
    'digger':((6.584,8.627,4.893),(.162,.264,1.971),31),
    'cutter':((1.635,6.124,2.459),(-.068,1.329,1.61),30),
    'feed':((-4.778,6.16,6.577),(-.073,.219,2.372),36),
    'digger_rear':((-6.702,-7.544,2.442),(0,.236,2.212),35),
    'press':((6.538,8.221,4.461),(.18,.243,2.013),30),
    'die':((-1.134,4.323,1.983),(-.142,1.145,1.913),29),
    'press_rear':((-6.314,-7.537,3.213),(0,.046,2.184),31),
    'rig':((7.352,13.34,6.824),(0,.296,1.982),30)
}


def install(model,x=0,y=0,z=0,yaw=0):
    if args.distant and model in ('rail','sled','ore','ice','cassette'):
        model+='_far'
    path=directory/(model+'.blend')
    with bpy.data.libraries.load(str(path),link=False) as (src,dst):
        dst.objects=src.objects
    matrix=Matrix.Translation((x,y,z)) @ Matrix.Rotation(yaw,4,'Z')
    for obj in dst.objects:
        bpy.context.scene.collection.objects.link(obj)
        if obj.type!='MESH':
            continue
        obj.matrix_world=matrix @ Matrix.Translation(obj.location)


def setup(view):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=args.samples
    scene.cycles.max_bounces=4
    scene.cycles.diffuse_bounces=2
    scene.cycles.glossy_bounces=2
    scene.cycles.use_denoising=True
    scene.render.resolution_x=args.width
    scene.render.resolution_y=round(args.width*.5625)
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='PNG'
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    world=bpy.data.worlds.new('Indirect ground')
    scene.world=world
    world.use_nodes=True
    nodes=world.node_tree.nodes
    link=world.node_tree.links.new
    ambient=nodes.get('Background')
    ambient.inputs['Color'].default_value=(.669,.791,1,1)
    ambient.inputs['Strength'].default_value=.291
    vacuum=nodes.new('ShaderNodeBackground')
    vacuum.inputs['Color'].default_value=(.0001,.0002,.0004,1)
    path=nodes.new('ShaderNodeLightPath')
    mix=nodes.new('ShaderNodeMixShader')
    link(path.outputs['Is Camera Ray'],mix.inputs[0])
    link(ambient.outputs[0],mix.inputs[1])
    link(vacuum.outputs[0],mix.inputs[2])
    link(mix.outputs[0],nodes.get('World Output').inputs[0])
    lighting.ground_plane()
    sun=(5.912,3.739,4.064) if 'rear' not in view else (-3.738,1.092,2.521)
    lighting.add_light('Sun','SUN',sun,(0,0,0),(1,.921,.856),6.328)
    if view in ('line','traffic','shuttle','track'):
        for i,model in enumerate(('ore',None,'cassette','ice')):
            y=(i-1.5)*2
            install('rail',0,y)
            install('sled',0,y)
            if model:
                install(model,0,y,1.35)
    elif view=='variants':
        for i,resource in enumerate(['ice','silica','ilmenite']):
            x=5.82*(i-1)
            install('digger',x)
            install('digger_'+resource,x)
    elif view=='rig':
        install('digger',-3.5)
        install('digger_ilmenite',-3.5)
        install('press',3.5)
        install('rail',yaw=-pi/2)
        install('sled',yaw=-pi/2)
        install('ore',z=1.35,yaw=-pi/2)
    else:
        model='press' if view in ('press','die','press_rear') else 'digger'
        install(model)
        if model=='digger' and args.kit:
            install('digger_'+args.kit)
        for s in [-1,1]:
            install('rail',s*3.5,yaw=-pi/2)
        install('sled',3.462,yaw=-pi/2)
        install('ore' if model=='digger' else 'cassette',3.462,0,1.35,-pi/2)
    eye,look,lens=VIEWS[view]
    camera=bpy.data.cameras.new('Study')
    camera.clip_start=.021
    camera.lens=lens
    scene.camera=bpy.data.objects.new('Study',camera)
    scene.collection.objects.link(scene.camera)
    scene.camera.location=eye
    scene.camera.rotation_euler=(Vector(look)-Vector(eye)).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(TEMP/(args.prefix+view+'.png'))
    bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--shot',nargs='+',choices=VIEWS,default=['line'])
    p.add_argument('--prefix',default='')
    p.add_argument('--distant',action='store_true',help='Review the dedicated low-cost transport meshes')
    p.add_argument('--kit',choices=['ice','silica','ilmenite'])
    p.add_argument('--samples',type=int,default=8)
    p.add_argument('--width',type=int,default=1280)
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    TEMP.mkdir(exist_ok=True,parents=True)
    directory=TEMP if args.study else HERE
    for view in args.shot:
        setup(view)
