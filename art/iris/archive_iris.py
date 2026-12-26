"""Publish the editable rig, close model, distance model and measured interface."""
from copy import copy
import shutil
import tempfile
from pathlib import Path
from concentrator import *
from archive import write_one
from distant_iris import build_profile,paint,export


def collision():
    # Front and back of the service plinth remain accessible. A conservative
    # elevated guard is narrow at walking height and widens above the head.
    boxes=[
        ('Cabinet',(0.,.928,-4.203),(2.366,1.856,1.254)),
        ('Carrier',(0.,.434,.0),(4.196,.868,3.989)),
        ('Conduit',(0.,.055,-2.878),(.833,.11,1.901))]
    columns=[
        ('Kingpin',(0.,1.016,0.),1.06,.666),
        ('Sleeve',(0.,2.489,.0),.855,2.451),
        ('Travel',(0.,5.173,.0),1.27,3.259),
        ('Rim',(0.,2.843,.0),3.564,1.236),
        ('Sweep',(0.,7.577,.0),4.926,8.42)]
    for s,side in [(-1,'Port'),(1,'Starboard')]:
        boxes.extend([
            (side+'Bank',(s*3.303,.913,.406),(1.159,1.826,4.222)),
            (side+'Feed',(s*2.422,.832,.123),(1.034,1.522,3.564)),
            (side+'Duct',(s*1.359,1.016,0.),(1.338,.768,3.235))])
    return [{'id':name,'center_m':p,'size_m':extent} for name,p,extent in boxes]+[
        {'id':name,'center_m':p,'radius_m':r,'height_m':h} for name,p,r,h in columns]


def export_close(model,path):
    # Join duplicates of stationary pieces and optics by pivot. Preserve
    # individual gauges and keep each editable component in the master.
    source={p.name:p for p in model['parts']}
    batches=[('Footplate',['OperatorPanel','PowerPort']),('Azimuth',[]),
             ('Elevation',['Petals','Receiver']),('FocusLens',[]),
             ('ParkLamp',[]),('TrackLamp',[]),('ShadowLamp',[]),
             ('HeatBar',[]),('PowerBar',[])]
    child_of={'Elevation':'Azimuth','FocusLens':'Elevation'}
    copies,meshes={},[]
    for name,include in batches:
        bpy.ops.object.select_all(action='DESELECT')
        primary=copy(source[name])
        for key in [name]+include:
            original=source[key].obj
            cloned=original.copy()
            cloned.data=original.data.copy()
            meshes.append(cloned.data)
            bpy.context.scene.collection.objects.link(cloned)
            cloned.parent=None
            cloned.matrix_world=original.matrix_world.copy()
            cloned.select_set(True)
            if key==name:
                primary.obj=cloned
                bpy.context.view_layer.objects.active=cloned
        bpy.context.view_layer.update()
        if include:
            assert 'FINISHED' in bpy.ops.object.join()
        parent=child_of.get(name)
        primary.parent=copies.get(parent)
        if primary.parent:
            primary.obj.parent=primary.parent.obj
            primary.obj.location=primary.origin-primary.parent.origin
        copies[name]=primary
    bpy.context.view_layer.update()
    desc=write_one('iris',dict(model,parts=list(copies.values())),path)
    desc['consolidated']={name:list(items) for name,items in batches if items}
    for part in reversed(list(copies.values())):
        bpy.data.objects.remove(part.obj,do_unlink=True)
    for mesh in meshes:
        if mesh.users==0:
            bpy.data.meshes.remove(mesh)
    return desc


def master_pose(parts):
    # Open on an operating installation. The exporter runs before this
    # inspection pose, so runtime rest remains a level, unrotated nose.
    for part in parts:
        obj=part.obj
        if part.motion:
            obj['lf_actuation']=part.motion
        if part.name=='Elevation':
            obj.rotation_euler.x=radians(8.4)
        if part.name in ('ParkLamp','ShadowLamp'):
            obj.hide_set(True)
            obj.hide_render=True
        if part.name in ('PowerBar','HeatBar'):
            obj.scale.x=.65625 if part.name=='PowerBar' else .62
    for area in bpy.context.screen.areas:
        if area.type!='VIEW_3D': continue
        space=area.spaces.active
        region=space.region_3d
        region.view_location=(0.,.425,5.825)
        region.view_rotation=V((-.467,-.846,-.078)).to_track_quat('-Z','Y')
        region.view_distance=23.8
        region.view_perspective='PERSP'
        space.shading.color_type='MATERIAL'
        space.shading.show_cavity=True
        space.shading.cavity_type='WORLD'
        space.overlay.show_floor=False
    bpy.context.view_layer.update()


def package(model,finish,args):
    parts=build_profile()
    profile=finish('Iris   •   Long range',parts)
    assert profile['tri']<8500
    for part in parts:
        paint(part)
    if not (args.publish or args.proof): return
    target=DELIVERY if args.publish else STAGE/'proof'
    source=ART if args.publish else target
    target.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(prefix='lf_c16_') as temp:
        glb=Path(temp)/'iris.glb'
        distant=Path(temp)/'iris_far.glb'
        desc=export_close(model,glb)
        far=export(distant,profile)
        desc.update({
            'asset':'assets/iris/iris.glb','profile':far,
            'name':'Iris','designation':'C16','nominal_kw':16.,'hot_reserve_kwh':1.4,
            'generator':'art/iris/build.py','source':'art/iris/iris.blend',
            'blender':bpy.app.version_string,
            'provenance':'Original Lunar Frontier solar dynamic exterior and segmented optics. LF Transit and DejaVu Sans lettering.',
            'coordinates':'Ground origin. Godot metres +Y up, power port toward -Z. Aperture rests at local -Z, trunnion tilts about +X.',
            'aperture':{'diameter_m':RADIUS*2,'sag_m':round(sag(RADIUS)-VERTEX,6),'vertex_from_pivot_m':VERTEX,
                        'focal_m':FOCAL,'facets':2*SECTORS*(len(BANDS)-1),'ribs':SECTORS,
                        'axis':'-Z','focus_from_pivot_m':[0.,0.,-round(VERTEX+FOCAL,5)]},
            'anchors':ANCHORS,'feet_m':PADS,'collision':collision(),'sweep':model['sweep'],
            'profile_pairs':{'Footplate':'FootprintRange','Azimuth':'AzimuthRange','Elevation':'ElevationRange'},
            'sequence':'Park aperture at zenith, lower Azimuth by 1.65 m. Raise fully before slewing toward the local Sun.',
            'gauges':{'heat':'HeatBar','output':'PowerBar','park':'ParkLamp','lit':'TrackLamp',
                      'shadow':'ShadowLamp','receiver':'FocusLens','span_m':.772}
        })
        for part in parts:
            part.obj.hide_set(True)
            part.obj.hide_render=True
        bpy.ops.object.select_all(action='DESELECT')
        master_pose(model['parts'])
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.file.pack_all()
        stage=source/'_iris.blend'
        bpy.ops.wm.save_as_mainfile(filepath=str(stage),compress=True,relative_remap=True)
        desc['source_bytes']=stage.stat().st_size
        assert desc['source_bytes']<50*1024**2
        stage.replace(source/'iris.blend')
        for file in [glb,distant]:
            stage=target/(file.name+'.stage')
            shutil.copyfile(file,stage)
            stage.replace(target/file.name)
        (target/'iris.json').write_text(json.dumps(desc,indent=2)+'\n')
        print('Published',desc['surfaces'],'draw surfaces, profile',far['triangles'],'triangles',flush=True)
