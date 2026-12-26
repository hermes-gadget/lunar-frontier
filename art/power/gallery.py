"""Fixed Cycles views for the station and mechanical review."""
from powerkit import *
from review import add_light

VIEWS={
 'cell':{
   'hero':((7.49,10.31,5.84),(0,0,2.127),51),
   'front':((.46,10.89,3.43),(0,.15,2.114),48),
   'back':((-6.94,-10.48,5.21),(0,0,2.156),52),
   'top':((-4.91,4.68,10.1),(0,0,2.31),42),
   'side':((10.79,-.22,2.544),(0,0,2.16),48),
   'detail':((1.26,5.32,2.631),(0,1.521,1.986),63),
   'switch':((-.213,3.767,2.023),(-.571,1.701,1.938),66)},
 'pylon':{
   'hero':((7.48,12.1,5.78),(0,0,3.33),45),
   'front':((0,13.7,3.96),(0,0,3.36),42),
   'back':((-8.7,-12.11,8.65),(0,0,3.48),45),
   'top':((5.4,5.37,10.96),(0,0,4.44),49),
   'side':((14.49,1.2,4.152),(0,0,3.38),44),
   'detail':((3.22,5.31,7.04),(0,0,5.876),55),
   'switch':((-1.02,4.97,4.327),(0,.35,4.128),44)},
 'fission':{
   'hero':((10.789,18.81,8.45),(0,0,2.754),51),
   'front':((.2,18.74,4.98),(0,0,2.844),46),
   'back':((-13.9,-16.48,7.96),(0,0,2.684),54),
   'top':((-4.77,7.12,18.1),(0,0,2.31),48),
   'side':((18.89,-2.85,6.86),(0,0,2.727),46),
   'detail':((2.39,9.497,1.692),(0,2.49,2.469),46),
   'switch':((7.432,7.123,3.67),(2.53,1.828,2.446),66)}
}

def show(models,args):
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
    world=bpy.data.worlds.new('Instrument bench')
    scene.world=world
    world.use_nodes=True
    n=world.node_tree.nodes
    ray=n.new('ShaderNodeLightPath')
    mix=n.new('ShaderNodeMixRGB')
    mix.inputs[1].default_value=(.154,.18,.237,1)
    mix.inputs[2].default_value=(.004,.007,.011,1)
    world.node_tree.links.new(ray.outputs[0],mix.inputs[0])
    world.node_tree.links.new(mix.outputs[0],n.get('Background').inputs['Color'])
    add_light('SUN',4.38,(1,.938,.85),(11,9,7),(0,0,0))
    add_light('AREA',427,(.662,.798,1),(-5,2,8),(0,0,2),4,8)
    add_light('AREA',317,(.911,.95,1),(1,-5,6),(0,0,2),2,5)
    bpy.ops.mesh.primitive_plane_add(size=75,location=(0,0,-.004))
    bpy.context.object.data.materials.append(mat('ReviewFloor','3b3e46',0,.88))
    cam=bpy.data.objects.new('Inspection',bpy.data.cameras.new('Inspection'))
    scene.collection.objects.link(cam)
    scene.camera=cam
    for key,model in models.items():
        for name,item in models.items(): item['collection'].hide_render=key!=name
        for view in args.view:
            target_view={'stowed':'hero','closed':'switch'}.get(view,view)
            pos,focus,focal=VIEWS[key][target_view]
            parked=view in ['stowed','closed']
            for p in model['parts']:
                if hasattr(p,'drive'):
                    angle=p.travel if parked else 0.
                    p.obj.rotation_euler=Matrix.Rotation(angle,3,p.axis).to_euler()
                if hasattr(p,'band'):
                    p.obj.hide_render=p.band['index']>{'water':3,'hydrogen':6,'oxygen':5}[p.band['resource']]
                if p.name.endswith('Live') or hasattr(p,'cooling'): p.obj.hide_render=parked
            cam.location=pos
            cam.rotation_euler=(V(focus)-V(pos)).to_track_quat('-Z','Y').to_euler()
            cam.data.lens=focal
            scene.render.resolution_y=round(args.width*(1.294 if key=='pylon' and target_view not in ['detail','switch'] else .713))
            scene.render.filepath=str(SCRATCH/(args.tag+'_'+key+'_'+view+'.png'))
            bpy.ops.render.render(write_still=True)
