"""A separate Cycles review rig. Never exported or stored in the game asset."""
from tooling import *

def add_light(kind,power,color,pos,target,width=1,height=1):
    data=bpy.data.lights.new('Photometric review',kind)
    obj=bpy.data.objects.new('Photometric review',data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location=pos
    obj.rotation_euler=(V(target)-V(pos)).to_track_quat('-Z','Y').to_euler()
    data.energy=power
    data.color=color
    if kind=='AREA':
        data.shape='RECTANGLE'
        data.size=width
        data.size_y=height
    if kind=='SUN':
        data.angle=.013
    return obj

def rig():
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=4
    scene.cycles.diffuse_bounces=2
    scene.cycles.glossy_bounces=2
    scene.cycles.transparent_max_bounces=7
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='PNG'
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    world=bpy.data.worlds.new('Review studio')
    scene.world=world
    world.use_nodes=True
    tree=world.node_tree
    back=tree.nodes.get('Background')
    mix=tree.nodes.new('ShaderNodeMixRGB')
    mix.inputs[1].default_value=(.108,.132,.18,1)
    mix.inputs[2].default_value=(.001,.0011,.002,1)
    ray=tree.nodes.new('ShaderNodeLightPath')
    tree.links.new(ray.outputs[0],mix.inputs[0])
    tree.links.new(mix.outputs[0],back.inputs['Color'])
    add_light('SUN',5.65,(1,.966,.906),(17,9,8.3),(0,0,0))
    add_light('AREA',710,(.69,.8,1),(-8,0,12),(0,0,3),8,15)
    for y in (-2.3,-.45,1.46,3.48):
        for s in (-1,1):
            color=(.81,.919,1) if y<0 or y>3 else (1,.865,.717)
            add_light('AREA',14,color,(1.61*s,y,4.831),(.12*s,y,3.16),.28,1.26)
    add_light('AREA',13,(1,.905,.795),(0,2.36,4.94),(0,3.84,3.32),1,.386)
    add_light('AREA',10,(.714,.9,1),(0,-1.4,4.94),(0,-.24,2.35),1,.34)
    bpy.ops.mesh.primitive_plane_add(size=290,location=(0,0,-.022))
    ground=bpy.context.object
    rock=mat('ReviewFloor','68635f',0,.88)
    ground.data.materials.append(rock)
    camdata=bpy.data.cameras.new('Review')
    cam=bpy.data.objects.new('Review',camdata)
    scene.collection.objects.link(cam)
    scene.camera=cam

def still(name,width,samples):
    scene=bpy.context.scene
    cam=scene.camera
    from verify import pose, JIB_REACH
    pose()
    if name=='lift': pose(yaw=1.1, line=1.382, transfer='CargoA', lift=.52)
    if name=='delivery': pose(yaw=pi*.5, arm=JIB_REACH, line=4.438, transfer='CargoB', lift=3.183713-4.438, a_down=True)
    is_open=not name.startswith('closed')
    for s,leaf in [(-1,'HatchL'),(1,'HatchR')]:
        bpy.data.objects[leaf].location.x=s*(.59+1.28*is_open)
    views={
        'entry': ((0,1.25,4.02),(0,5.4,3.67),18),
        'closed': ((-.098,1.16,4.03),(.01,5,3.64),18),
        'interior': ((-1.01,-1.92,3.948),(.26,3.51,3.66),18),
        'aft': ((.44,3.61,3.967),(-.27,-2.,3.54),17),
        'desk': ((-.16,2.02,3.95),(1.74,3.206,3.724),24),
        'seat': ((.13,2.92,3.78),(-1.82,1.408,3.58),23),
        'hero': ((14.88,19.76,5.89),(.20,1.05,2.84),32),
        'reverse': ((-14.5,-19.5,5.5),(0,-1.5,2.9),37),
        'approach': ((-4.98,17.62,1.66),(-.24,3.52,3.16),28),
        'gear': ((6.4,9.13,1.42),(4.676,4.963,1.88),25),
        'overlook': ((12.8,-13.5,13.8),(0,-1.8,3.46),33),
        'low': ((15.26,11.91,1.61),(0,.6,2.897),29),
        'delivery': ((15.72,11.221,4.712),(2.37,.92,3.482),31),
        'lift': ((10.3,-11.82,8.82),(3.88,-2.02,4.01),33),
        'surface': ((8.03,5.147,4.843),(4.04,2.475,4.137),35),
        'front': ((0,22,3.0),(0,2,3.),36),
    }
    p,t,l=views[name]
    cam.location=p
    cam.rotation_euler=(V(t)-V(p)).to_track_quat('-Z','Y').to_euler()
    cam.data.lens=l
    scene.render.resolution_x=width
    scene.render.resolution_y=round(width*9/16)
    scene.cycles.samples=samples
    filepath=Path('/tmp/lf-art/lander')/(name+'.png')
    filepath.parent.mkdir(exist_ok=True,parents=True)
    scene.render.filepath=str(filepath)
    bpy.ops.render.render(write_still=True)
