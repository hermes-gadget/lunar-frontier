"""Separate Cycles lighting rig for inspection, with no runtime dependencies."""
from fieldkit import *
from review import add_light
from math import radians

def pose(parts,amount):
    for part in parts:
        m=part.motion
        if not isinstance(m,dict): continue
        progress=amount
        if m.get('stage')=='early': progress=min(1,amount*2)
        if m.get('stage')=='late': progress=max(0,amount*2-1)
        if part.name.startswith('Outer'): progress=min(1,amount*2)
        if part.name.startswith('Inner'): progress=max(0,amount*2-1)
        idx={'X':0,'Y':2,'Z':1}[m['axis']]
        if 'stowed_deg' in m:
            part.obj.rotation_euler[idx]=radians(m['deployed_deg']*(1-progress)+m['stowed_deg']*progress)
        if 'stowed_offset_m' in m:
            part.obj.location[idx]=(part.origin-(part.parent.origin if part.parent else V((0,0,0))))[idx]+(-1 if m['axis']=='Z' else 1)*m['stowed_offset_m']*progress
    bpy.context.view_layer.update()

def stage(catalog,args):
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=4
    scene.cycles.diffuse_bounces=2
    scene.cycles.glossy_bounces=2
    scene.cycles.samples=args.samples
    scene.render.resolution_x=args.width
    scene.render.resolution_y=round(args.width*.672)
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='PNG'
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    world=bpy.data.worlds.new('Inspection studio')
    scene.world=world
    world.use_nodes=True
    nodes=world.node_tree.nodes
    back=nodes.get('Background')
    mix=nodes.new('ShaderNodeMixRGB')
    mix.inputs[1].default_value=(.143,.165,.234,1)
    mix.inputs[2].default_value=(.007,.012,.019,1)
    ray=nodes.new('ShaderNodeLightPath')
    world.node_tree.links.new(ray.outputs[0],mix.inputs[0])
    world.node_tree.links.new(mix.outputs[0],back.inputs[0])
    add_light('SUN',4.65,(1,.95,.884),(12,7,6),(0,0,0))
    add_light('AREA',363,(.683,.784,1),(-5,0,8),(0,0,2),4,8)
    add_light('AREA',157,(.88,.957,1),(1,-5,6),(0,0,1.15),2,5)
    bpy.ops.mesh.primitive_plane_add(size=32,location=(0,0,-.004))
    bpy.context.object.data.materials.append(mat('StudyFloor','48484c',0,.87))
    cam=bpy.data.objects.new('Artwork',bpy.data.cameras.new('Artwork'))
    scene.collection.objects.link(cam)
    scene.camera=cam
    folder=Path('/tmp/lf-art/works')
    folder.mkdir(exist_ok=True,parents=True)
    for key,model in catalog.items():
        for k,data in catalog.items(): data['collection'].hide_render=k!=key
        d=(1.31 if key=='depot' else 1.17)*max(*model['footprint'],model['hi'][2]*1.467)
        height=model['hi'][2]
        for view in args.view:
            pose(model['parts'],1. if view=='stowed' else (.5 if view=='half' else 0))
            camera=V((.72,1.165,.647))
            focus=V((0,0,height*.457))
            if view=='rear': camera=V((-.875,-1.09,.611))
            if view=='side': camera=V((-1.15,.39,.424))
            if view=='close':
                p={'mast':(1.706,2.388,1.724),'solar':(1.395,3.896,1.763),
                   'depot':(4.729,2.443,2.147),'battery':(.947,2.801,1.523)}
                aim={'mast':(.0,.736,.872),'solar':(0,1.087,.893),
                     'depot':(1.963,.347,1.359),'battery':(.137,.546,1.035)}
                camera=V(p[key])/d
                focus=V(aim[key])
            cam.location=camera*d
            cam.rotation_euler=(focus-cam.location).to_track_quat('-Z','Y').to_euler()
            cam.data.lens=35 if view=='close' else 40
            scene.render.filepath=str(folder/f'{key}_{view}.png')
            bpy.ops.render.render(write_still=True)
        pose(model['parts'],0.)
