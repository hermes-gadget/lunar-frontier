"""Neutral studio for live pose, silhouette and equipment inspections."""
from suitkit import *
from review import add_light

DRAFT=Path('/tmp/lf-art/crew')
def dress(role,inside=False,beam=True,shade=False):
    for n,ob in objects.items():
        off=(n in ('Pressure','Helmet','Rucksack','Beams','Gauntlets','Overshoes')) if inside else n in ('Headset','Coveralls','InnerGloves','DeckShoes')
        if n in ROLES: off=role!=n
        if n.endswith('EVA'): off=inside or n!=role+'EVA'
        if n.endswith('Station'): off=not inside or n!=role+'Station'
        if n=='Beams' and not beam: off=True
        if n.startswith('Face'): off=not inside or n!='Face'+role
        if n=='Shade': off=not inside or not shade
        ob.hide_render=off
        ob.hide_set(off)
    for key in ('RoleCloth','RolePaint'):
        m=materials[key][0]
        m.diffuse_color=rgba(ROLES[role])
        shape=next(n for n in m.node_tree.nodes if n.type=='MIX_RGB')
        shape.inputs[2].default_value=m.diffuse_color

def studio(width,samples):
    DRAFT.mkdir(parents=True,exist_ok=True)
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=samples
    scene.cycles.use_denoising=True
    scene.cycles.max_bounces=4
    scene.render.resolution_x=width
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='AgX'
    scene.view_settings.look='AgX - Medium High Contrast'
    world=bpy.data.worlds.new('Atelier')
    scene.world=world
    world.use_nodes=True
    world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.068,.085,.121,1)
    add_light('AREA',215,(1,.911,.756),(2,1.74,3.05),(0,0,1.32),.91,2.26)
    add_light('AREA',70,(.722,.852,1),(-1.82,2.164,2.21),(0,0,1.22),1.37,1.55)
    add_light('AREA',278,(.692,.824,1),(-1.274,-1.894,2.589),(0,0,1.296),.39,2.1)
    add_light('AREA',78,(1,.587,.413),(1.417,-1.125,1.5),(0,0,1.3),.26,1.577)
    bpy.ops.mesh.primitive_plane_add(size=90,location=(0,0,-.001))
    floor=bpy.context.object
    floor.data.materials.append(mat('Stage','292e37',0,.893))
    cam=bpy.data.objects.new('Inspection',bpy.data.cameras.new('Inspection'))
    scene.collection.objects.link(cam)
    scene.camera=cam
    return cam

def shot(cam,tag,eye,target,focal,aspect):
    scene=bpy.context.scene
    scene.render.resolution_y=round(scene.render.resolution_x*aspect)
    cam.location=eye
    cam.rotation_euler=(V(target)-V(eye)).to_track_quat('-Z','Y').to_euler()
    cam.data.lens=focal
    cam.data.clip_start=.01
    scene.render.filepath=str(DRAFT/(tag+'.png'))
    bpy.ops.render.render(write_still=True)

VIEWS={
    'shell':((.511,1.016,1.786),(0,.014,1.683),62,.88),
    'rear':((-.51,-.971,1.912),(0,0,1.685),62,.88),
    'eyes':((0,.584,1.707),(0,.086,1.696),64,.763),
    'half':((.352,.563,1.756),(0,.048,1.693),68,.961),
    'face':((0,1.123,1.69),(0,.014,1.686),65,.904),
    'portrait':((.84,1.594,1.711),(0,0,1.479),61,1.05),
    'chest':((.168,1.388,1.512),(0,.045,1.30),58,.84),
    'back':((-.69,-1.672,1.694),(0,-.041,1.27),58,1.065),
    'tread':((.418,.982,.351),(0,.027,.129),61,.821),
    'legs':((.961,1.675,.616),(0,.028,.518),57,1.166),
    'glove':((.923,.494,.851),(.345,.07,.823),77,.981),
    'front':((.023,3.88,1.164),(0,0,.938),65,1.71),
    'hero':((1.711,3.647,1.333),(0,.043,.956),66,1.66),
    'away':((-2.164,-3.243,1.323),(0,.003,.956),64,1.652),
    'profile':((3.884,.031,1.078),(0,.027,.936),64,1.573),
    'read':((-.518,.975,1.986),(0,.315,1.34),51,.846),
    'desk':((2.019,1.587,1.513),(0,.183,.712),54,1.01)}


def workstation():
    # The verification geometry is generated only after asset publication.
    b=Batch('WorkstationProbe')
    b.box((0,0,.422),(.481,.43,.09),'Sage',.031,.008)
    b.shaft((0,0,0),(0,0,.401),.08,'Oxide')
    b.box((0,.594,.84),(.87,.508,.079),'Shell',.018,.005)
    b.box((0,.501,.897),(.433,.206,.032),'Oxide',.004,.002)
    for i in range(6):
        for j in range(14):
            b.box(((j-6.5)*.03,.501+.03*(i-2.5),.916),(.026,.026,.01),'Tape',.002,.001)
    b.finish()
