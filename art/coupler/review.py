"""Cycles inspection of the authored hardware with the flight masters."""
from link import *
from math import tan, floor


def aim(pos,tar,up):
    axis=(V(tar)-V(pos)).normalized()
    right=axis.cross(V(up)).normalized()
    return Matrix((right,right.cross(axis),-axis)).transposed().to_euler()


def embed(craft,key):
    path=ART.parent/'tanker'/(craft+'.blend')
    with bpy.data.libraries.load(str(path),link=False) as (data,loaded):
        assert key in data.objects
        loaded.objects=[key]
    ring=loaded.objects[0]
    bpy.context.scene.collection.objects.link(ring)
    ring.location=(0,0,0)
    return ring


def panel(index, loc, target, size, color, power):
    lamp=bpy.data.lights.new('Rail '+str(index),'AREA')
    lamp.energy=power
    lamp.color=color
    lamp.shape='DISK'
    lamp.size=size
    ob=bpy.data.objects.new(lamp.name,lamp)
    bpy.context.scene.collection.objects.link(ob)
    ob.location=loc
    ob.rotation_euler=(V(target)-V(loc)).to_track_quat('-Z','Y').to_euler()


def sample(parts,active,gap,stroke,oxygen=16.,hydrogen=9.):
    active.location=-Z*gap
    for p in parts:
        p.obj.location=p.origin-(Z*gap if p.stage==VISITOR else V())
        component=oxygen if p.name.startswith('Oxygen') else hydrogen
        if hasattr(p,'travel'):
            p.obj.location+=p.travel*min(stroke/.78,1.)
            if hasattr(p,'angle'):
                p.obj.rotation_euler=Matrix.Rotation(max(0,(stroke-.78)/.22)*p.angle,3,'Z').to_euler()
        elif hasattr(p,'angle'):
            digit=floor(component/10.) if 'Tens' in p.name else round(component)%10
            p.obj.rotation_euler=Matrix.Rotation(digit*p.angle,3,'X').to_euler()
        elif p.name.endswith('Scale'):
            p.obj.scale.x=max(component/24.,.0001)
            p.obj.hide_render=component<=0.
        elif p.name=='Verified':
            p.obj.hide_render=stroke<1.


def show(parts,args):
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=args.samples
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=4
    scene.render.resolution_percentage=100
    scene.render.resolution_x=args.width
    scene.render.resolution_y=round(args.width*9/16)
    scene.render.image_settings.file_format='PNG'
    scene.view_settings.view_transform='AgX'
    scene.world=bpy.data.worlds.new('Lunar fill')
    scene.world.color=(.143,.152,.172)
    cam=bpy.data.objects.new('Service lens',bpy.data.cameras.new('Macro'))
    scene.collection.objects.link(cam)
    scene.camera=cam
    cam.data.clip_end=14.
    panel(1,(.219,-.47,.018),(.28,0.,.003),.087,(1.,.866,.67),1.97)
    panel(2,(-.219,-.47,.018),(-.28,0.,.003),.087,(.771,.86,1.),1.94)
    panel(3,(-1.,-1.9,.85),(0.,0.,0.),1.1,(1.,.949,.838),79.)
    panel(4,(1.,-.11,-.68),(0.,0.,0.),1.,(.752,.83,1.),51.)
    panel(5,(.106,0.,.011),(0.,0.,-1.),.056,(1.,.884,.746),.338)
    active=embed('harrier',VISITOR)
    fixed=embed('halcyon',HOST)
    for view in args.view:
        key={'moving':'ports','open':'ports','closing':'approach','readout':'ports',
             'uncoupled':'oxygen','register':'ports','hardware':'ports'}.get(view,view)
        v=VIEWS[key]
        pos=pose(v['position_m'])
        end=pose(v['aim_m'])
        up=pose(v['up'])
        angle=v['vertical_fov_deg']
        active.hide_render=fixed.hide_render=view=='hardware'
        if view=='hardware':
            pos=V((.931,-1.908,.812))
            end=V((0.,-.136,0.))
            up=Z
            angle=35.
        elif view=='register':
            pos=V((0.,-.643,.011))
            angle=29.
            end=V((0.,-.15,.005))
        gap=1.279 if view=='approach' else .241 if view=='closing' else 0.
        stroke=.473 if view=='moving' else 0. if view in ('approach','closing','uncoupled','open') else 1.
        sample(parts,active,gap,stroke,16. if stroke==1. else 0.,9. if stroke==1. else 0.)
        cam.location=pos
        cam.rotation_euler=aim(pos,end,up)
        cam.data.clip_start=v['near_m']
        cam.data.lens=18.*9/16/tan(radians(angle*.5))
        scene.render.filepath=str(STAGE/(args.tag+'_'+view+'.png'))
        bpy.ops.render.render(write_still=True)
