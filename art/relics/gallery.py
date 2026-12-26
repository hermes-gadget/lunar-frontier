"""Cycles review. None of this camera and light setup is in the exports."""
from legacy import *
from review import add_light
VIEWS={
    'hopper':{
        'hero':((5.108,8.687,3.655),(-.132,0,1.461),54,.72),
        'front':((.123,9.63,1.732),(-.062,0,1.431),54,.743),
        'drill':((-4.82,4.22,2.089),(-1.549,.029,1.2),51,.922),
        'rear':((-6.735,-8.11,3.789),(-.156,0,1.372),54,.739),
        'top':((3.551,5.67,8.899),(0,0,1.017),55,.793)},
    'crawler':{
        'hero':((-4.622,7.214,3.011),(0,0,1.045),53,.697),
        'front':((.31,8.157,1.63),(0,0,1.061),53,.677),
        'rear':((5.113,-6.284,2.857),(0,0,1.037),53,.67),
        'top':((2.421,-5.117,6.437),(0,0,1.078),49,.799),
        'track':((5.064,1.718,.982),(1.212,.087,.623),44,.593),
        'fork':((-3.35,4.254,1.405),(-.933,1.201,1.157),47,.968)},
    'array':{
        'hero':((-6.239,14.76,4.629),(0.,-.42,2.418),54,.737),
        'front':((.31,15.444,1.67),(0.,-.525,2.706),53,.683),
        'rear':((7.137,-14.054,6.431),(0.,-.377,2.354),48,.737),
        'cart':((2.941,5.207,1.773),(.359,1.312,.933),54,.767),
        'dish':((-5.8,4.064,5.781),(-2.864,-.847,4.523),50,.777),
        'top':((6.591,8.776,12.024),(0,0,2.136),49,.724)}}

def show(key,parts,args):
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
    world=bpy.data.worlds.new('Survey rest')
    scene.world=world
    world.use_nodes=True
    n=world.node_tree.nodes
    ray=n.new('ShaderNodeLightPath')
    mix=n.new('ShaderNodeMixRGB')
    mix.inputs[1].default_value=(.163,.181,.226,1)
    mix.inputs[2].default_value=(.0031,.005,.009,1)
    world.node_tree.links.new(ray.outputs[0],mix.inputs[0])
    world.node_tree.links.new(mix.outputs[0],n.get('Background').inputs['Color'])
    sun=add_light('SUN',4.61,(1,.936,.844),(8,12,7),(0,0,0))
    add_light('AREA',641,(.66,.79,1),(-5,5,7),(0,0,2),5,9)
    add_light('AREA',986,(.833,.936,1),(-4,-7,8),(0,0,2),5,7)
    bpy.ops.mesh.primitive_plane_add(size=125,location=(0,0,-.004))
    floor=bpy.context.object
    floor.data.materials.append(mat('ReviewFloor','4a4950',0,.88))
    cam=bpy.data.objects.new('Inspection',bpy.data.cameras.new('Inspection'))
    scene.collection.objects.link(cam)
    scene.camera=cam
    for view in args.view:
        if view in ('bay','open','recover','empty'):
            focus=BAY['center']
            pos=focus+V((-.281,1.633,.437))
            focal=43
            ratio=.8
        else:
            pos,focus,focal,ratio=VIEWS[key]['front' if view in ('low','far') else view]
        sun.location=(9,7,1.105) if view=='low' else (8,12,7)
        sun.rotation_euler=(-sun.location).to_track_quat('-Z','Y').to_euler()
        for p in groups:
            p.obj.hide_render=(p in parts)==(view=='far') and p.name!='Indicator'
            if p.name=='SampleCassette' and view=='empty': p.obj.hide_render=True
            if p.name=='ServiceHatch': drive(p,float(view in ('open','recover','empty')))
            elif p.name=='SampleCassette': drive(p,float(view=='recover'))
            elif hasattr(p,'angle'): drive(p,float(view=='low'))
        cam.location=pos
        cam.rotation_euler=(V(focus)-V(pos)).to_track_quat('-Z','Y').to_euler()
        cam.data.lens=focal
        cam.data.clip_start=.041
        scene.render.resolution_y=round(args.width*ratio)
        scene.render.filepath=str(SCRATCH/f'{args.tag}_{key}_{view}.png')
        bpy.ops.render.render(write_still=True)
