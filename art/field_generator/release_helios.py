"""Build the one-draw distance profile and publish both meshes together."""
import json
from copy import copy
import shutil
import tempfile
from pathlib import Path
from helios import *
from archive import write_one
from publish_site import single, export_far


def profile():
    b = Module('HeliosRange')
    b.box((0., 0., .35), (1.89,1.77,.187),'ash',.164)
    b.box((0., 0., .416), (1.91,1.796,.104),'worn',.164)
    for s in SIDES:
        for t in SIDES:
            b.turn((s*.721,t*.686,0.), Z, [(0.,.149,'loam'),(.06,.19,'steel'),
                   (.092,.089,'worn'),(.225,.108,'orange'),(.309,.142,'ash')], 'ash', 8, False)
        p = datum(s)
        b.turn(p,Z,[(.439,.295,'steel'),(.549,.263,'bake'),(.596,.217,'night'),
                    (1.388,.216,'edge'),(1.497,.176,'worn'),(1.553,.142,'ash')], 'ash',12)
        for i in range(10):
            u = rad(i,10)
            lift = .089*(.62*u.x*s-.82*u.y)
            f = frame(u,Z)
            b.prism(p,[(.19,.587),(.28,.587),(.348,.654),(.348,1.285+lift),(.249,1.437+lift),(.188,1.444)],
                    .04,'ash',f)
        guard = p + s*X*.387
        for t in SIDES:
            b.beam(guard+Y*.224*t+Z*.524,guard+Y*.204*t+Z*1.318,.051,.044,'orange',0.)
        b.box(guard+Z*1.315,(.44,.12,.054),'orange',.04,0.,side(s))
        b.box(guard+Z*1.147,(.466,.132,.062),'worn',.024,0.,side(s))
        b.box((s*.706,-.688,.914),(.119,.261,.867),'worn',.018)
        b.box((s*.666,.745,.811),(.051,.052,.491),'orange')
        for t in SIDES:
            b.box((s*.588,.734,.811+t*.224),(.174,.066,.057),'orange')
        b.box((s*.636,.901,.383),(.338,.108,.043),'edge',.01,0.,FRONT)
        for k in range(3):
            q = V((s*.636+(k-1)*.081,.925,.383))
            b.beam(q-(Z+X*s*.52)*.034,q+(Z+X*s*.52)*.034,.033,.01,'sand',0.,up=Y)
    b.box((0.,-.053,.97),(.346,1.021,1.109),'edge',.064)
    b.box((0.,-.073,1.521),(.304,.815,.037),'brass',.044)
    b.box((0.,-.649,.937),(1.331,.187,.827),'brass',.073)
    b.box((0.,-.764,.926),(.761,.095,.22),'ash',.041)
    b.box((0.,.537,.9),(1.043,.92,.509),'worn',.086,0.,FRONT)
    b.box((0.,.807,.801),(.967,.621,.066),'ash',.044,0.,FRONT)
    b.box((.235,.836,.818),(.344,.436,.038),'armor',.052,0.,FRONT)
    b.box((-.197,.838,.811),(.421,.541,.047),'edge',.036,0.,FRONT)
    b.shaft((-.197,.85,.903),(-.197,.879,.903),.143,'night',12)
    b.shaft(SOCKET-Y*.092,SOCKET,.115,'orange',12)
    b.shaft(SOCKET,SOCKET+Y*.001,.085,'ash',12)
    for i, width in [(-.227,.374),(.147,.227),(.38,.105)]:
        b.box((i,.798,1.206),(width,.075,.016),'ash',.01,0.,FRONT)
    b.box((-.201,.866,.685),(.334,.062,.018),'night',.009,0.,FRONT)
    b.box((0.,.483,1.34),(.94,.404,.057),'worn',.081)
    b.box((.0,.471,1.377),(.775,.161,.025),'edge',.025)
    b.turn(BEACON,Z,[(-.254,.109,'ash'),(-.135,.105,'steel'),(-.112,.078,'orange'),
                   (-.091,.078,'ash'),(-.061,.089,'ash'),(-.054,.066,'bake'),
                   (.047,.066,'ash'),(.054,.093,'worn'),(.078,.085,'edge')],'ash',12)
    return b


def collision():
    # Coarse, static envelopes leave no pin-sized collision ridges at the feet.
    boxes = [
        ('Carrier',(0.,.2425,0.),(1.922,.485,1.88)),
        ('Fins',(0.,1.034,.103),(1.986,1.148,.829)),
        ('Cabinet',(0.,.913,-.595),(1.385,.967,.658)),
        ('Shroud',(0.,.923,.65),(1.55,.995,.509)),
    ]
    return [{'id':name,'center_m':p,'size_m':size} for name,p,size in boxes] + [
        {'id':'Column','center_m':[0.,1.621,-.13],'radius_m':.143,'height_m':.426}]


def write_close(model, path):
    # Consolidate repeated paint passes across the three stationary bodies for
    # runtime only. Keep the actual control datum and all editable source parts.
    fixed = {'Carrier','ThermalShell','OperatorPanel'}
    bpy.ops.object.select_all(action='DESELECT')
    copies = []
    editable = []
    for p in model['parts']:
        if p.name not in fixed:
            continue
        ob = p.obj.copy()
        ob.data = p.obj.data.copy()
        bpy.context.scene.collection.objects.link(ob)
        ob.select_set(True)
        copies.append(ob.data)
        if p.name == 'OperatorPanel':
            joined = copy(p)
            joined.obj = ob
            bpy.context.view_layer.objects.active = ob
        editable.append(p.name)
    assert len(copies) == 3
    result = bpy.ops.object.join()
    assert 'FINISHED' in result
    merged = [joined] + [p for p in model['parts'] if p.name not in fixed]
    bpy.context.view_layer.update()
    desc = write_one('helios',dict(model,parts=merged),path)
    desc['fixed_source_parts'] = editable
    bpy.data.objects.remove(joined.obj,do_unlink=True)
    for mesh in copies:
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)
    print('Draw surfaces',desc['surfaces'],flush=True)
    return desc


def package(model, finish, args):
    far = profile()
    stat = finish('Helios   •   Range', [far])
    single(far.obj.data)
    assert stat['tri'] < 3600
    if not (args.publish or args.proof):
        return
    target = DELIVERY if args.publish else STAGE / 'proof'
    source = ART if args.publish else target
    target.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(prefix='lf_helios_') as tmp:
        main = Path(tmp)/'helios.glb'
        distant = Path(tmp)/'helios_far.glb'
        desc = write_close(model, main)
        prof = export_far(distant, far, stat['tri'])
        prof['asset'] = 'assets/field_generator/'+distant.name
        desc.update({
            'asset':'assets/field_generator/'+main.name,
            'name':'Helios', 'designation':'R04', 'profile':prof, 'nominal_kw':.35,
            'source':'art/field_generator/helios.blend',
            'generator':'art/field_generator/build.py', 'blender':bpy.app.version_string,
            'provenance':'Original fictional survey exterior, thermal fabrics and mission crest. LF Transit and DejaVu Sans raster lettering.',
            'coordinates':'Ground origin. Godot metres, +Y up. Cabinet, power connector and approach face local -Z.',
            'anchors':ANCHORS,'feet_m':PADS, 'collision':collision(),
            'gauge':{'bands':GAUGES,'step_kw':.05,'witness':'Continuity','beacon':'StatusLamp'}
        })
        # Keep the hand-built profile selectable in the compressed master.
        bpy.ops.object.select_all(action='DESELECT')
        far.obj.hide_set(True)
        far.obj.hide_render=True
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.file.pack_all()
        stage = source/'_helios.blend'
        bpy.ops.wm.save_as_mainfile(filepath=str(stage), compress=True, relative_remap=True)
        desc['source_bytes'] = stage.stat().st_size
        assert desc['source_bytes'] < 50*1024**2
        stage.replace(source/'helios.blend')
        for file in [main,distant]:
            stage = target/(file.name+'.stage')
            shutil.copyfile(file,stage)
            stage.replace(target/file.name)
        (target/'helios.json').write_text(json.dumps(desc,indent=2)+'\n')
