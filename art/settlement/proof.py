"""Assemble the three-room pressure run and inspect its source art in Cycles."""
from argparse import ArgumentParser
from pathlib import Path
from importlib.util import module_from_spec,spec_from_file_location
from math import pi
import json,sys,tempfile
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
HAB=HERE.parent/'habitat'
TEMP=Path(tempfile.gettempdir())/'lf-art'/'settlement'
sys.dont_write_bytecode=True
spec=spec_from_file_location('studio',HAB/'proof.py')
studio=module_from_spec(spec)
spec.loader.exec_module(studio)

# Camera and look target in the selected module's local Blender coordinates.
VIEWS={
    'crew':('Crew',(.11,4.168,2.47),(0,-1.332,2.043),18.8),
    'crew_return':('Crew',(-.161,-4.041,2.47),(.067,1.889,2.116),19.2),
    'meal':('Crew',(-.119,1.614,2.428),(-2.917,3.389,1.851),26),
    'first':('Crew',(-.119,1.614,2.428),(-2.917,3.389,1.851),26),
    'galley':('Crew',(.044,1.984,2.453),(2.919,3.482,2.007),25),
    'bunks':('Crew',(-.812,2.307,2.47),(2.884,-1.39,2.146),23),
    'berth':('Crew',(.964,-2.862,2.249),(3.103,-3.48,2.079),24),
    'inez':('Crew',(-1.077,.29,2.483),(-3.194,1.139,2.019),25),
    'sam':('Crew',(-1.161,-.333,2.483),(-3.167,-1.158,1.982),26),
    'noor':('Crew',(-1.279,-2.758,2.268),(-3.19,-3.558,2.046),26),
    'join':('Crew',(.252,-2.436,2.47),(0,-6.784,2.154),22),
    'throat':('Hab',(.014,-2.762,2.47),(0,-11.42,2.017),23),
    'lab':('Workshop',(.143,4.082,2.47),(-.199,-2.671,2.157),18.5),
    'lab_return':('Workshop',(-.137,-4.059,2.446),(.237,2.881,2.054),19.7),
    'garden':('Workshop',(.296,-.713,2.468),(-3.071,-2.833,2.281),25),
    'service':('Workshop',(-.458,2.135,2.453),(2.871,3.397,2.141),25),
    'diagnostics':('Workshop',(.37,.673,2.47),(3.183,-1.653,2.053),25),
    'flight':('Workshop',(.277,1.957,2.401),(-3.033,2.352,2.074),23),
    'assembly':('Crew',(28.38,22.952,10.469),(0,6.075,1.391),28),
    'rear':('Workshop',(13.591,-13.153,7.746),(0,3.317,1.901),33),
    'facade':('Crew',(13.338,-.486,3.049),(0,0,2.413),30),
}
ORIGINS={'Lock':6.80,'Hab':0,'Crew':-10,'Workshop':-20}


def locate(p,key):
    x,y,z=p
    return (x,y+ORIGINS[key],z)


def install(scene,args):
    paths=[('Hab',HAB,'habitat'),('Lock',HAB,'airlock')]
    directory=TEMP if args.study else HERE
    paths.extend([('Crew',directory,'crew_wing'),('Workshop',directory,'workshop')])
    for key,path,model in paths:
        with bpy.data.libraries.load(str(path/(model+'.blend')),link=False) as (src,dst):
            dst.objects=src.objects
        for obj in dst.objects:
            scene.collection.objects.link(obj)
            obj.location.y+=ORIGINS[key]
        if key in ('Hab','Lock'):
            continue
        manifest=(TEMP if args.study else HERE.parents[1]/'assets'/'settlement')/(model+'.json')
        data=json.loads(manifest.read_text())
        for name,lamp in data['study_lights'].items():
            x,y,z=lamp['target']
            studio.add_light(name+'_study','AREA',bpy.data.objects[name].location,
                             locate((x,-z,y),key),lamp['rgb'],lamp['watts'],*lamp['span'])
    bpy.context.view_layer.update()


def image(scene,shot):
    key,eye,target,lens=VIEWS[shot]
    for person in ['Sam','Noor']:
        for suffix in ['Meal','Curtain','Photos','Kit']:
            obj=bpy.data.objects.get('Crew'+person+suffix)
            if obj:
                obj.hide_render=shot=='first'
    for prefix in ['CrewRear','HabRear']:
        opened=shot in ('throat','join','assembly','crew_return','lab_return')
        if prefix=='HabRear':
            opened=True
        for side,n in [('L',-1),('R',1)]:
            bpy.data.objects[prefix+side].location.x=n*(1.472 if opened else .472)
    sun=bpy.data.objects['Sun']
    source=(4.41,-2.02,2.643) if shot=='rear' else (4.782,2.492,2.727)
    sun.rotation_euler=(-Vector(source)).to_track_quat('-Z','Y').to_euler()
    camera=scene.camera
    camera.location=locate(eye,key)
    camera.rotation_euler=(Vector(locate(target,key))-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.lens=lens
    scene.render.filepath=str(TEMP/(args.prefix+shot+'.png'))
    bpy.ops.render.render(write_still=True)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--shot',choices=VIEWS,nargs='+',default=['crew'])
    p.add_argument('--width',type=int,default=1280)
    p.add_argument('--samples',type=int,default=8)
    p.add_argument('--prefix',default='')
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    TEMP.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=args.samples
    scene.cycles.max_bounces=4
    scene.cycles.diffuse_bounces=3
    scene.cycles.glossy_bounces=2
    scene.cycles.use_denoising=True
    scene.render.resolution_x=args.width
    scene.render.resolution_y=round(args.width*.5625)
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='PNG'
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    install(scene,args)
    studio.setup(scene)
    floor=bpy.data.objects['Study_dust']
    floor.location.y=-6
    floor.scale=(1.29,1.984,1)
    for shot in args.shot:
        image(scene,shot)
