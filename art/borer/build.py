"""Rebuild the editable G12 and the high, low and distant game drawings."""
from pathlib import Path
import json
import struct
import sys
import tempfile
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from workshop import *
import bridge
import columns
import augers
import skid

DEST = HERE.parents[1]/'assets/borer'
SOCKETS = {'RailLeft':(-2.5,0,1.05), 'RailRight':(2.5,0,1.05),
           'RailStation':(0,0,1.05), 'LoadPad':(0,0,1.35),
           'PowerPort':(-1.5,1.75,5.19), 'OperatorPanel':(1.7,-2.465,1.926)}


def draw(tier):
    prepare(tier)
    frame = Part('Cradle')
    ram = Part('Headstock')
    status = Part('Pilot')
    lights = Part('Work')
    skid.base(frame)
    skid.rail(frame)
    pieces = [frame, ram, skid.gutter(frame)]
    bridge.hopper(frame,status)
    if not frame.far:
        pieces.extend([status, lights])
    for s in BOTH:
        pieces.append(augers.spindle(s))
        augers.ways(frame,s)
        augers.pressure_head(ram,s)
        gauge = columns.front(frame,status,s)
        if gauge:
            pieces.append(gauge)
        bridge.top(frame,s,lights)
        bridge.crossing(frame,s,status)
    for part in pieces:
        part.end()
    if not frame.far:
        for name, position in SOCKETS.items():
            empty = bpy.data.objects.new(name,None)
            empty.empty_display_size = .105
            empty.location = position
            bpy.context.scene.collection.objects.link(empty)
    bpy.context.view_layer.update()


def export(tier):
    draw(tier)
    name = 'borer' if tier=='high' else 'borer_'+tier
    with tempfile.TemporaryDirectory(prefix='lf-g12-') as tmp:
        path = Path(tmp)/(name+'.glb')
        result = bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_apply=True,
                export_materials='EXPORT',export_vertex_color='ACTIVE',export_all_vertex_colors=False,
                export_texcoords=True,export_normals=True,export_tangents=tier=='high',
                export_yup=True,export_animations=False,export_lights=False,export_cameras=False)
        assert 'FINISHED' in result
        payload = path.read_bytes()
    size = struct.unpack_from('<I',payload,12)[0]
    gltf = json.loads(payload[20:20+size])
    assert not gltf.get('images') and not gltf.get('animations')
    count = {}
    surfaces = 0
    positions = {}
    for node in gltf['nodes']:
        positions[node['name']] = [round(x,5) for x in node.get('translation',[0,0,0])]
        if 'mesh' not in node:
            continue
        mesh = gltf['meshes'][node['mesh']]
        n = 0
        for drawcall in mesh['primitives']:
            assert {'POSITION','NORMAL','COLOR_0','TEXCOORD_0'} <= set(drawcall['attributes'])
            n += gltf['accessors'][drawcall['indices']]['count']//3
            surfaces += 1
        count[node['name']] = n
    total = sum(count.values())
    print(name, len(payload),'bytes',total,'triangles',surfaces,'surfaces',count,flush=True)
    (DEST/path.name).write_bytes(payload)
    if tier=='high':
        bpy.context.preferences.filepaths.save_version = 0
        # The same pivoted solid parts remain editable in the Blender drawing.
        for area in bpy.context.screen.areas:
            if area.type=='VIEW_3D':
                space = area.spaces.active
                space.shading.color_type='VERTEX'
                space.region_3d.view_location = (0,0,2.26)
                space.region_3d.view_distance = 9.3
        bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'borer.blend'),compress=True)
    return {'asset':path.name,'triangles':count,'total_triangles':total,
            'surfaces':surfaces,'godot_positions':positions}


if __name__=='__main__':
    DEST.mkdir(parents=True,exist_ok=True)
    report = {'source':'art/borer/borer.blend','generator':'art/borer/build.py',
              'blender':bpy.app.version_string,'units':'metres','rotation_axis_godot':'Y',
              'far':export('far'),'low':export('low'),'high':export('high')}
    (DEST/'manifest.json').write_text(json.dumps(report,indent=2)+'\n')
