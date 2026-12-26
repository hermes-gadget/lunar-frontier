"""Pose contact sheets at a shared scale with low-cost linked geometry."""
from suitkit import *
from kinematics import present
from look import DRAFT,dress,studio
from review import add_light

SHEETS={
    'walk':[('Walk',u) for u in (0.,.125,.28,.42,.545)],
    'lope':[('Lope',u) for u in (0.,.13,.244,.349,.46)],
    'task':[('IdleInez',.376),('OperateInez',.125),('Inspect',.311),('Crouch',.533),('Seated',.128)],
    'reach':[('OperateSam',.48),('Inspect',.71),('OperateNoor',.08),('Crouch',.14),('Seated',.697)]}

def sheet(rig,key,inside,role,width,samples,tag):
    entries=SHEETS[key]
    cam=studio(width,samples)
    dress(role,inside,shade=True)
    scene=bpy.context.scene
    for ob in list(scene.objects):
        if ob.type=='LIGHT': ob.hide_render=True
    add_light('SUN',4.1,(1,.89,.745),(5,5,6),(0,0,0))
    add_light('SUN',1.7,(.651,.818,1),(-3,-4,4),(0,0,0))
    add_light('AREA',425,(.852,.937,1),(-1.44,3.89,3.56),(0,0,1.),4.,8.)
    count=len(entries)
    spread=1.232 if key in ('reach','task') else 1.39
    for i,(action,u) in enumerate(entries):
        if i==count-1:
            arm=rig
        else:
            arm=rig.copy()
            scene.collection.objects.link(arm)
            for ob in objects.values():
                if ob.hide_render: continue
                n=ob.copy()
                n.parent=arm
                n.modifiers['Pressure suit skeleton'].object=arm
                scene.collection.objects.link(n)
        angle=-1.47 if key in ('walk','lope') else [-.34,-.94,.41,-.81,-1.31][i]
        arm.rotation_euler.z=angle
        arm.location.x=(i-(count-1)*.5)*spread
        present(arm,action,u)
    cam.data.type='ORTHO'
    cam.data.ortho_scale=count*spread+.489
    cam.location=(0,8,1.74)
    cam.rotation_euler=(V((0,0,.966))-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.resolution_y=round(width*2.261/cam.data.ortho_scale)
    scene.render.filepath=str(DRAFT/(tag+'_'+key+'.png'))
    bpy.ops.render.render(write_still=True)
