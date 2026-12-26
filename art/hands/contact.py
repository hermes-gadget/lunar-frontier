"""Cycles plate camera and contact cameras for the hands."""
from handkit import *
from gestures import present
from review import add_light

def show(rig,args):
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=args.samples
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=4
    scene.render.resolution_x=args.width
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    world=bpy.data.worlds.new('Glove box')
    scene.world=world
    world.use_nodes=True
    world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.063,.083,.101,1.)
    add_light('AREA',83,(1,.93,.86),(.891,-.99,1.392),(0,.31,-.175),.79,1.41)
    add_light('AREA',52,(.764,.861,1),(-1.662,1.037,.661),(0,.4,-.23),.49,1.043)
    add_light('AREA',36,(1,.679,.48),(1.163,.947,-.133),(0,.4,-.234),.39,1.221)
    cam=bpy.data.objects.new('Review',bpy.data.cameras.new('Review'))
    scene.collection.objects.link(cam)
    scene.camera=cam
    import pilot_grip, cockpit
    study=None
    for take in args.pose:
        clip,phase=take.split(':')
        driver=clip in pilot_grip.DRIVING
        if driver and not study:
            study=cockpit.mock()
            cockpit.inspect(study)
        if study:
            study.hide_render=not driver
            study.matrix_world=cockpit.transform(clip,float(phase))
        objects['Reader'].hide_render=objects['Needle'].hide_render=driver
        objects['SeatHarness'].hide_render=not driver
        p=present(rig,clip,float(phase))
        lh=p.transform('LeftHand',grip((.044,.083,0)))
        rh=p.transform('RightHand',head(1,'Hand').lerp(end(1,'Hand'),.83))
        scope=p.points['Sweep']
        print(take,'R:',tuple(round(x,4) for x in rh),'L:',tuple(round(x,4) for x in lh),
              'screen:',tuple(round(x,4) for x in scope),p.reach,flush=True)
        views={
          'wheel':((0,0,0),pilot_grip.ZERO,43,.72),
          'seated':((0,0,0),pilot_grip.ZERO,13.5,.64),
          'lap':((0,0,0),(0,.391,-.921),9.,.5625),
          'reverse':((0,0,0),(-.335,-.201,-.921),9.,.5625),
          'pads':(rh+V((-.146,.294,-.069)),rh,53,.79),
          'eye':((0,0,0),(0,1,0),36/(2*tan(radians(VFOV/2))*FRAME_WIDTH),1/FRAME_WIDTH),
          'thumb':(lh+V((.39,-.27,.095)),lh+Z*.021,61,.84),
          'grip':(lh+V((.308,.366,-.138)),lh,68,.835),
          'screen':((0,0,0),scope-Z*.021,64,.891),
          'right':((0,0,0),rh,62,.81),
          'fingers':(rh+V((-.371,.194,-.084)),rh,56,.851),
          'side':((1.272,.78,.087),(0,.166,-.254),59,.648),
          'wide':((.005,.983,.521),(0,.212,-.265),31,.658)}
        for view in args.view:
            pos,target,lens,aspect=views[view]
            cam.location=pos
            cam.rotation_euler=(V(target)-V(pos)).to_track_quat('-Z','Y').to_euler()
            cam.data.lens=lens
            cam.data.sensor_width=36
            cam.data.sensor_fit='HORIZONTAL'
            cam.data.clip_start=.043/.31 if view=='eye' else .01
            scene.render.resolution_y=round(args.width*aspect)
            filename=f'{args.tag}_{clip}_{int(round(float(phase)*100)):03d}_{view}'
            scene.render.filepath=str(DRAFT/(filename+'.png'))
            bpy.ops.render.render(write_still=True)
