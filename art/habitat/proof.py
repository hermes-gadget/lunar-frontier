"""Inspect the two independent Blender modules installed together. No source edits.

The procedural ground, lamps and camera in this file are only a proof setup.
They are absent from the meshes, which carry named attachment points for light.
"""
from pathlib import Path
from argparse import ArgumentParser
from math import sin, cos, pi, sqrt, radians
import sys, tempfile
import bpy
from mathutils import Vector, noise

HERE=Path(__file__).resolve().parent
TEMP=Path(tempfile.gettempdir())/'lf-art'/'habitat'

# Z up. Eye shots are 1.57 m above walking height.
VIEWS={
  'exterior':((13.85,17.55,6.69),(0,4.12,1.79),31.5),
  'dusk':((-10.45,17.35,4.25),(0,2.18,1.86),37),
  'airlock':((2.96,14.91,2.12),(0,8.64,2.02),31),
  'side':((12.0,1.5,2.7),(0,.71,2.27),33),
  'roof':((-10.75,-9.15,12.0),(0,1.83,1.97),30),
  'entry':((0,8.29,2.47),(0,-3.1,2),23),
  'lock':((-.09,5.51,2.47),(.24,8.46,2.15),18),
  'interior':((.14,3.93,2.47),(-.057,-2.6,2.15),19.5),
  'interior_b':((-.23,-3.87,2.47),(.23,2.8,2.21),19.5),
  'work':((.08,.24,2.52),(2.31,-1.412,1.94),27),
  'desk':((.98,-1.441,2.432),(2.264,-1.23,2.021),34),
  'berth':((-.25,-2.474,2.229),(2.15,-3.461,2.041),24),
  'galley':((.115,-2.11,2.513),(-2.61,.484,2.115),25),
  'stowage':((.083,-2.43,2.354),(-2.61,-3.254,2.182),25),
  'service':((-.03,2.067,2.41),(2.61,3.334,2.08),27),
  'locker':((-.04,2.07,2.421),(-2.61,3.557,2.18),27),
  'port':((1.31,1.23,2.47),(4.1,1.18,2.26),31),
}


def install(directory):
    for prefix,dy in [('habitat',0),('airlock',6.80)]:
        with bpy.data.libraries.load(str(directory/(prefix+'.blend')),link=False) as (src,dst):
            dst.objects=[name for name in src.objects if not name.startswith('Proof')]
        for item in dst.objects:
            bpy.context.scene.collection.objects.link(item)
            item.location.y+=dy
    bpy.context.view_layer.update()


def slide(fraction):
    for prefix in ('HabFront','LockOuter'):
        for side,dx in (('L',-1),('R',1)):
            obj=bpy.data.objects[prefix+side]
            obj.location.x=dx*(.472+fraction)
    bpy.context.view_layer.update()


def ground_plane():
    count=114
    def ground(i,j):
        a=(2*i/count-1)
        b=(2*j/count-1)
        x=12*a+52*a*abs(a)
        y=16*b+52*b*abs(b)
        terrain=noise.fractal(Vector((x*.045,y*.052,.7)),.84,2.27,6)
        distance=max(abs(x)-5,abs(y-2)-11,0)
        height=-.002+min(distance*.12,3)*(terrain+.23)
        return (x,y,height)
    pts=[ground(i,j) for i in range(count+1) for j in range(count+1)]
    n=count+1
    quads=[(k,k+n,k+n+1,k+1) for i in range(count) for j in range(count) for k in [n*i+j]]
    data=bpy.data.meshes.new('Study_dust')
    data.from_pydata(pts,[],quads)
    data.update()
    for p in data.polygons:
        p.use_smooth=True
    obj=bpy.data.objects.new('Study_dust',data)
    bpy.context.scene.collection.objects.link(obj)
    mat=bpy.data.materials.new('Basalt test ground')
    data.materials.append(mat)
    mat.use_nodes=True
    nodes=mat.node_tree.nodes
    link=mat.node_tree.links.new
    bs=nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=.94
    tex=nodes.new('ShaderNodeTexNoise')
    uv=nodes.new('ShaderNodeTexCoord')
    link(uv.outputs['Object'],tex.inputs['Vector'])
    tex.inputs['Scale'].default_value=2.8
    tex.inputs['Detail'].default_value=7
    tex.inputs['Roughness'].default_value=.72
    mix=nodes.new('ShaderNodeValToRGB')
    mix.color_ramp.elements[0].color=(.046,.043,.043,1)
    mix.color_ramp.elements[0].position=.275
    mix.color_ramp.elements[1].color=(.296,.261,.239,1)
    mix.color_ramp.elements[1].position=.73
    link(tex.outputs['Fac'],mix.inputs['Fac'])
    link(mix.outputs['Color'],bs.inputs['Base Color'])
    bump=nodes.new('ShaderNodeBump')
    bump.inputs['Distance'].default_value=.023
    bump.inputs['Strength'].default_value=.73
    link(tex.outputs['Fac'],bump.inputs['Height'])
    link(bump.outputs['Normal'],bs.inputs['Normal'])


def add_light(name,kind,position,target,color,energy,width=1,length=1):
    lamp=bpy.data.lights.new(name,kind)
    obj=bpy.data.objects.new(name,lamp)
    bpy.context.scene.collection.objects.link(obj)
    obj.location=position
    obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
    lamp.color=color
    lamp.energy=energy
    if kind=='AREA':
        lamp.shape='RECTANGLE'
        lamp.size=width
        lamp.size_y=length
    if kind=='SUN':
        lamp.angle=radians(.525)
    return obj


def setup(scene):
    world=bpy.data.worlds.new('Bounced light')
    scene.world=world
    world.use_nodes=True
    table=world.node_tree.nodes
    link=world.node_tree.links.new
    surface=table.get('Background')
    surface.inputs['Color'].default_value=(.67,.776,1,1)
    surface.inputs['Strength'].default_value=.238
    night=table.new('ShaderNodeBackground')
    night.inputs['Color'].default_value=(.00076,.0012,.00297,1)
    path=table.new('ShaderNodeLightPath')
    select=table.new('ShaderNodeMixShader')
    link(path.outputs['Is Camera Ray'],select.inputs[0])
    link(surface.outputs[0],select.inputs[1])
    link(night.outputs[0],select.inputs[2])
    link(select.outputs[0],table.get('World Output').inputs[0])
    add_light('Sun','SUN',(5.74,2.34,3.93),(0,0,0),(1,.956,.846),6.37)
    for label in ('HabLightA','HabLightB','HabLightC','HabLightD','LockLightA','LockLightB'):
        p=bpy.data.objects[label].location[:]
        lock=label.startswith('Lock')
        add_light(label+'_proof','AREA',p,(p[0],p[1],.9),(1,.88,.75) if lock else (1,.785,.583),
                  68 if lock else 147,1.64,1.125 if lock else 1.74)
    add_light('Entry','AREA',(0,8.92,3.32),(0,9.31,1.37),(1,.87,.79),32,1.3,.38)
    add_light('Bench','AREA',(2.135,-1.23,3.037),(2.227,-1.23,1.79),(.805,.95,1),23,.387,1.443)
    add_light('Berth','AREA',(1.945,-3.44,2.834),(2.301,-3.51,1.45),(1,.492,.256),23,.535,1.2)
    add_light('Galley','AREA',(-2.115,-1.196,3.076),(-2.215,-1.15,1.79),(1,.705,.46),23,.347,1.52)
    ground_plane()
    camera=bpy.data.cameras.new('Proof')
    camera.clip_start=.024
    camera.clip_end=500
    scene.camera=bpy.data.objects.new('Proof',camera)
    scene.collection.objects.link(scene.camera)


def proof(scene,args,view):
    cam=scene.camera
    eye,look,lens=VIEWS[view]
    cam.location=eye
    cam.rotation_euler=(Vector(look)-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.lens=lens
    slide(1 if view in ('entry','interior_b') else 0)
    sun=bpy.data.objects['Sun']
    source=(-1.7,-4.5,1.14) if view=='dusk' else (5.74,2.34,3.93)
    sun.rotation_euler=(-Vector(source)).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(TEMP/(args.prefix+view+'.png'))
    bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true',help='Read the temporary draft modules')
    p.add_argument('--shot',choices=VIEWS.keys(),nargs='+',default=['exterior'])
    p.add_argument('--width',type=int,default=1280)
    p.add_argument('--prefix',default='')
    p.add_argument('--samples',type=int,default=8)
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    TEMP.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=args.samples
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=4
    scene.cycles.diffuse_bounces=3
    scene.cycles.glossy_bounces=2
    scene.cycles.transparent_max_bounces=6
    scene.render.resolution_x=args.width
    scene.render.resolution_y=round(args.width*.5625)
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='PNG'
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    install(TEMP if args.study else HERE)
    setup(scene)
    for view in args.shot:
        proof(scene,args,view)
