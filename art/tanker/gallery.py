"""Studio and orbital proof cameras, never included in the game meshes."""
from shipkit import *
from review import add_light

VIEWS={
 'tanker':{
   'hero':((14.12,23.24,10.74),(0,0,7.15),51,1.124),
   'front':((.27,25.39,4.62),(0,0,7.244),49,1.232),
   'back':((-14.13,-25.04,7.16),(0,0,7.319),53,1.196),
   'top':((8.479,12.764,26.169),(0,0,8.129),43,.924),
   'cargo':((-10.31,3.213,4.511),(-3.93,.018,4.724),50,.896),
   'pipes':((11.058,5.97,7.987),(3.65,.231,7.022),47,1.113),
   'engine':((2.127,7.177,.983),(0,.441,2.076),44,.76),
   'frame':((8.74,12.79,5.9),(0,0,3.185),43,.717),
   'shoe':((5.12,7.934,1.616),(3.445,3.21,1.521),48,.876),
   'dock':((3.918,5.173,17.594),(0,0,13.39),52,.803),
   'gauge':((3.321,8.52,6.439),(.641,1.443,6.383),55,.891),
   'flight':((-9.06,21.14,-5.74),(0,0,6.681),49,.992)},
 'halcyon':{
   'hero':((-69.4,95.6,65.42),(0,0,8.1),42,.711),
   'approach':((44.13,73.6,-42.47),(0,0,6.321),32,.691),
   'front':((3.521,116.1,22.77),(0,0,8.2),46,.542),
   'back':((-63.4,-96.71,38.124),(0,0,8.21),39,.698),
   'top':((1.073,-1.911,117.12),(0,0,8.7),41,1.),
   'engine':((15.39,-59.163,3.08),(0,-36.89,8.471),42,.705),
   'bridge':((-24.643,53.87,16.29),(-.872,26.479,8.646),42,.72),
   'name':((26.811,18.695,14.84),(0,13.817,12.983),43,.728),
   'pair':((45.61,65.18,-34.7),(0,.12,4.18),32,.638),
   'transfer':((-5.48,4.466,-.334),(0,0,.189),49,.716),
   'docked':((9.46,15.729,-9.792),(0,.067,-4.479),38,.88),
   'dock':((4.41,6.89,-4.846),(0,0,1.389),49,.864),
   'detail':((1.778,2.347,-1.058),(.887,.468,.062),56,.774),
   'boom':((14.713,3.281,-1.781),(6.83,-2.224,2.899),43,.823),
   'hub':((-8.571,12.121,-3.476),(0,0,4.672),44,.74)
 }
}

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
    world=bpy.data.worlds.new('Orbital dock')
    scene.world=world
    world.use_nodes=True
    n=world.node_tree.nodes
    ray=n.new('ShaderNodeLightPath')
    mix=n.new('ShaderNodeMixRGB')
    mix.inputs[1].default_value=(.166,.193,.241,1)
    mix.inputs[2].default_value=(.0031,.005,.009,1)
    world.node_tree.links.new(ray.outputs[0],mix.inputs[0])
    world.node_tree.links.new(mix.outputs[0],n.get('Background').inputs['Color'])
    sun=add_light('SUN',4.71,(1,.935,.836),(14,9,8),(0,0,0))
    add_light('AREA',2217,(.66,.79,1),(-8,5,12),(0,0,5),6,15)
    add_light('AREA',2734,(.833,.936,1),(-3,-11,14),(0,0,8),5,11)
    bpy.ops.mesh.primitive_plane_add(size=125,location=(0,0,-.004))
    floor=bpy.context.object
    floor.data.materials.append(mat('ReviewFloor','3b3e46',0,.88))
    cam=bpy.data.objects.new('Inspection',bpy.data.cameras.new('Inspection'))
    scene.collection.objects.link(cam)
    scene.camera=cam
    cam.data.clip_end=500.
    special={'window','boomcam','up','down'}
    combined={'pair','docked','transfer'}|special
    mounted=pair(scene) if combined.intersection(args.view) else []
    for view in args.view:
        for ob in mounted: ob.hide_render=view not in combined
        shot={'open':'cargo','keel':'hero','part':'front','inspect':'engine','capture':'detail'}.get(view,view)
        if view in special:
            (pos,focus,focal,ratio),orientation,near=camera_for(view)
        else:
            pos,focus,focal,ratio=VIEWS[key][shot]
            orientation=(V(focus)-V(pos)).to_track_quat('-Z','Y').to_euler()
            near=.051
        if key=='halcyon':
            sun.location=(14,11,-10 if pos[2]<3.3 else 13)
            sun.rotation_euler=(-sun.location).to_track_quat('-Z','Y').to_euler()
        floor.hide_render=key=='halcyon' or view=='flight'
        for p in parts:
            p.obj.hide_render=(view=='keel' and p.stage!='Keel') or (view=='part' and p.stage not in {'Keel','Engine','OxygenTank'})
            if hasattr(p,'band'): p.obj.hide_render=p.band['index']>{'oxygen':6,'hydrogen':4}[p.band['resource']] or p.obj.hide_render
            if p.name=='CruiseHot': p.obj.hide_render=view not in {'back','engine'}
            if p.name=='EngineHot': p.obj.hide_render=view not in {'flight','inspect'}
            actuate(p,float((view=='open' and p.name=='CargoShutter') or
                   (view in {'flight','inspect'} and p.stage=='Engine') or
                   (view=='dock' and p.stage=='Adapter') or
                   ((view=='capture' or view in combined) and p.stage=='Harbour')))
        cam.location=pos
        cam.rotation_euler=orientation
        cam.data.clip_start=near
        cam.data.lens=focal
        scene.render.resolution_y=round(args.width*ratio)
        scene.render.filepath=str(SCRATCH/(args.tag+'_'+key+'_'+view+'.png'))
        bpy.ops.render.render(write_still=True)

def pair(scene):
    # Use the packed editable Harrier, with the deployed capture plate exactly
    # on the origin of the receiver. No studio objects survive the export.
    path=SOURCE/'harrier.blend'
    if not path.exists(): path=SCRATCH/'proof/harrier.blend'
    with bpy.data.libraries.load(str(path),link=False) as (data,load):
        load.objects=list(data.objects)
    attached=[]
    for ob in load.objects:
        if ob.type!='MESH': continue
        name=ob.name.split('.')[0]
        ob.name='Mounted_'+name
        ob.location.z-=14.6
        if name=='CaptureRing': ob.location.z+=.22
        scene.collection.objects.link(ob)
        if name=='EngineHot': ob.hide_render=True
        else: attached.append(ob)
    return attached

def camera_for(tag):
    from math import tan
    from cameras import VIEWS
    key,view={'boomcam':('halcyon','boom'),'window':('halcyon','window'),
               'down':('halcyon','alignment'),'up':('tanker','alignment')}[tag]
    item=VIEWS[key][view]
    offset=Z*(-14.60 if key=='tanker' else 0.)
    def convert(p): return V((p[0],-p[2],p[1]))
    pos=convert(item['position_m'])+offset
    target=convert(item['aim_m'])+offset
    up=convert(item['up'])
    d=(target-pos).normalized()
    right=d.cross(up).normalized()
    rot=Matrix((right,right.cross(d),-d)).transposed().to_euler()
    ratio=9/16
    return (pos,target,18*ratio/tan(radians(item['vertical_fov_deg'])*.5),ratio),rot,item['near_m']
