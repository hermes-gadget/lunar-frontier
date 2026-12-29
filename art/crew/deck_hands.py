"""Fit a continuous, budgeted Traverse hand pair from the anatomical daywear master.

Open art/daywear/daywear.blend. Preserve nail crescents, articulated webbing
and four-weight knuckles. The result is a bind-space donor mesh, not a second
runtime skeleton. No operator-specific pigmentation is baked in.
"""
from pathlib import Path
import json
import struct
import tempfile
import bpy
import bmesh

OUT = Path(__file__).resolve().parents[2]/'assets/crew'
# Linear relative tints. The individual operator's complexion multiplies them.
TINT = dict(Skin=(.99,.98,.97), Blush=(1.,.89,.84), Fold=(.77,.64,.60),
            Nail=(1.27,1.35,1.49), Lunula=(1.55,1.65,1.69))
source = bpy.data.objects['WorkHands']
arm = source.find_armature()
assert arm is not None
names = [m.name.removeprefix('SW07_') for m in source.data.materials]
assert set(TINT) <= set(names), names
bpy.ops.object.select_all(action='DESELECT')
source.select_set(True)
bpy.context.view_layer.objects.active = source
bm = bmesh.new()
bm.from_mesh(source.data)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if names[f.material_index] not in TINT], context='FACES')
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
bm.to_mesh(source.data)
bm.free()
# Protect the small detached nail beds. The voxel union has generous
# edge density on the palm and the interior of the cuff.
guard = source.vertex_groups.new(name='Protect')
for face in source.data.polygons:
    if names[face.material_index] in ('Nail','Lunula'):
        guard.add(list(face.vertices), 1., 'REPLACE')
mod = source.modifiers.new('Deck scale', 'DECIMATE')
mod.ratio = .105
mod.vertex_group = guard.name
mod.invert_vertex_group = True
mod.vertex_group_factor = 18.
mod.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier=mod.name)
source.vertex_groups.remove(source.vertex_groups['Protect'])
bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL',limit=4)
bpy.ops.object.vertex_group_normalize_all(lock_active=False)
bpy.ops.object.mode_set(mode='OBJECT')
mesh = source.data
for v in mesh.vertices:
    assert 1 <= len(v.groups) <= 4
    assert abs(sum(w.weight for w in v.groups)-1.) < .002
    assert all(source.vertex_groups[w.group].name in arm.data.bones for w in v.groups)
tints = mesh.color_attributes.new('Tissue','FLOAT_COLOR','CORNER')
uv = mesh.uv_layers.active
counts = {k:0 for k in TINT}
for face in mesh.polygons:
    key = names[face.material_index]
    face.material_index = 0
    counts[key] += 1
    for i in face.loop_indices:
        v = mesh.vertices[mesh.loops[i].vertex_index]
        x,y,z = v.co
        # 74 mm repeat with a diagonal offset along the sides of the fingers.
        uv.data[i].uv = ((y+.54*x)/.074, (z-.27*x)/.074)
        tone = TINT[key]
        warmth = max(0., min(1., (abs(x)-.332)/.039))
        tints.data[i].color = (tone[0],tone[1]*(1.-.074*warmth),tone[2]*(1.-.086*warmth),1.)
assert min(counts.values()) > 0, counts
mesh.materials.clear()
source.name = 'DeckHands'
arm.select_set(True)
with tempfile.TemporaryDirectory(dir=OUT) as folder:
    path = Path(folder)/'deck_hands.glb'
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,
        export_materials='NONE', export_vertex_color='ACTIVE', export_all_vertex_colors=True,
        export_texcoords=True, export_normals=True, export_tangents=True,
        export_skins=True, export_animations=False, export_cameras=False, export_lights=False)
    data = path.read_bytes()
    header = json.loads(data[20:20+struct.unpack_from('<I',data,12)[0]])
    assert len(header['meshes']) == len(header['skins']) == 1
    primitives = header['meshes'][0]['primitives']
    assert len(primitives) == 1
    attrs = primitives[0]['attributes']
    assert {'COLOR_0','JOINTS_0','WEIGHTS_0','POSITION','TEXCOORD_0','NORMAL','TANGENT'} <= set(attrs),attrs
    triangles = header['accessors'][primitives[0]['indices']]['count']//3
    assert 8500 < triangles < 21000, triangles
    print('Deck hands',counts,triangles,'triangles',len(data),'bytes')
    path.replace(OUT/path.name)
