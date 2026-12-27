"""Rebuild Mole High, Mole Low and the editable deployed assembly."""
from pathlib import Path
import sys
import json
import struct
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parent))
from atelier import *
import carrier
import cradle
import cutter

SPANS = 12  # Must match Machine.SPANS when estimating deployed cost.


def duplicate(ob,label):
    copy = ob.copy()
    copy.data = ob.data
    bpy.context.scene.collection.objects.link(copy)
    copy.name = label
    return copy


def arrange(objects):
    """Lay out an editable deployed copy with linked arc shoes and reels."""
    r, axle = carrier.RADIUS, carrier.AXLE
    for i in range(carrier.LINKS):
        link = objects['Shoes'] if not i else duplicate(objects['Shoes'], 'Cleat%02d'%i)
        s = i*carrier.SPACING
        if s<=2*axle:
            turn, y = 0., -axle+s
        elif s<=2*axle+pi*r:
            turn = (s-2*axle)/r
            y = axle+r*sin(turn)
        elif s<=4*axle+pi*r:
            turn, y = pi, 3*axle+pi*r-s
        else:
            turn = pi+(s-4*axle-pi*r)/r
            y = -axle+r*sin(turn)
        link.rotation_euler.x = -turn
        link.location = carrier.ROOT+Y*y+Z*(carrier.CENTRE+r*cos(turn))
    duplicate(objects['Hubs'],'Idlers').location -= Y*(2*axle)
    root = carrier.ROOT + carrier.HINGE
    end = cutter.CENTRE-Y*.67
    delta = end-root
    factor = max(1.,delta.length/1.032)
    for name,d in [('Boom',0.),('Rams',delta.length-factor*.61)]:
        arm=objects[name]
        arm.location=root+delta.normalized()*d
        arm.rotation_mode='QUATERNION'
        arm.rotation_quaternion=Y.rotation_difference(delta)
        arm.scale.y=factor
    for name,s in [('Feed',-1),('Scavenge',1)]:
        a=cradle.OUTLET+X*.12*s
        b=carrier.ROOT+V((s*.12,-.899,1.16))
        cable=objects[name]
        cable.location=(a+b)*.5
        cable.rotation_mode='QUATERNION'
        cable.rotation_quaternion=Z.rotation_difference(b-a)
        cable.scale.z=(b-a).length
    bpy.context.view_layer.update()


def publish(low):
    reset(low)
    name = 'mole_low' if low else 'mole'
    parts = [*cradle.build(), *carrier.build(), *cutter.build()]
    objects = {p.name:p.end() for p in parts}
    print('Modelled',name,len(objects),'articulated parts',flush=True)
    bpy.context.view_layer.update()
    with tempfile.TemporaryDirectory(prefix='lf_mole_') as folder:
        path=Path(folder)/(name+'.glb')
        result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_apply=True,
            export_materials='EXPORT',export_vertex_color='ACTIVE',export_all_vertex_colors=False,
            export_texcoords=True,export_normals=True,export_tangents=not low,
            export_yup=True,export_animations=False,export_lights=False,export_cameras=False)
        assert 'FINISHED' in result
        glb=path.read_bytes()
    size=struct.unpack_from('<I',glb,12)[0]
    data=json.loads(glb[20:20+size])
    assert not data.get('images') and not data.get('animations')
    counts={}
    for node in data['nodes']:
        mesh=data['meshes'][node['mesh']]
        n=0
        for draw in mesh['primitives']:
            assert {'POSITION','NORMAL','COLOR_0','TEXCOORD_0'}<=set(draw['attributes'])
            n+=data['accessors'][draw['indices']]['count']//3
        counts[node['name']]=n
    assert set(objects)==set(counts)
    (DEST/path.name).write_bytes(glb)
    assembled=sum(counts.values())+counts['Shoes']*(carrier.LINKS-1)+counts['Hubs']
    assembled+=(counts['Feed']+counts['Scavenge'])*(SPANS-1)
    print(name,len(glb),'bytes',assembled,'triangles',counts,flush=True)
    if not low:
        arrange(objects)
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'mole.blend'),compress=True)
    return {'asset':path.name,'triangles':counts,'assembly_triangles':assembled}


if __name__=='__main__':
    DEST.mkdir(parents=True,exist_ok=True)
    report={'source':'art/mole/mole.blend','generator':'art/mole/build.py','blender':bpy.app.version_string,
            'units':'metres','travel_axis_godot':'-Z','wheel_axis_godot':'X','track_links':carrier.LINKS,
            'umbilical_sections':SPANS,
            'low':publish(True),'high':publish(False)}
    (DEST/'manifest.json').write_text(json.dumps(report,indent=2)+'\n')
