"""Ship and validate the H8. No editor, cameras or proof stage in the release."""
import json
from math import radians, cos, sin
from pathlib import Path
import struct

import bmesh
import bpy
from mathutils import Vector as V
import numpy as np

import hullpaint
import freight
from release import godot,bounds
from running import R,TRACK,AXLES

MAX_YAW=.167
MAX_BUMP=.069
MAX_EXTENSION=.160
SUPPORT_X=2.779
SUPPORT_Y=1.74


def vertices(obj):
    out=np.empty(3*len(obj.data.vertices),np.float32)
    obj.data.vertices.foreach_get("co",out)
    return out.reshape(-1,3).astype(np.float64)


def world(obj):
    mat=np.asarray(obj.matrix_world)
    return vertices(obj)@mat[:3,:3].T + mat[:3,3]


def interval(obj):
    v=world(obj)
    return v.min(0),v.max(0)


def clearance():
    """Mechanical envelope checks. Distances are clearances between actual surfaces."""
    objects=bpy.data.objects
    # Max fore/aft extent across a full roll and all steering settings.
    x,y,z=vertices(objects['Wheel_1R']).T
    radius=np.hypot(y,z)
    theta=np.minimum(MAX_YAW,np.arctan2(abs(x),radius))
    wheel_extent=(radius*np.cos(theta)+abs(x)*np.sin(theta)).max()
    deploy_width=0
    for part in ('JackHousing_FL','Actuator1_FL','Actuator2_FL','Pad_FL'):
        deploy_width=max(deploy_width,np.abs(world(objects[part])[:,1]-SUPPORT_Y).max())
    jack_gap=.87-deploy_width-wheel_extent
    roof_gap=1.477-(R+MAX_BUMP+radius.max())
    # Open locks and check the nearest corner of every passing extension.
    moved=[]
    for o in objects:
        if o.name.startswith('Lock_'):
            o.rotation_euler.x=radians(90 if o.name.endswith('F') else -90)
            moved.append(o)
    bpy.context.view_layer.update()
    max_lock=max(interval(o)[1][2] for o in objects if o.name.startswith('LockJaw_'))
    min_slide=min(interval(o)[0][2] for o in objects
                  if o.name.startswith(('Extension_','DriveScrew_','Transfer_','Cradle_')))
    slide_gap=min_slide-max_lock
    for o in moved:
        o.rotation_euler.x=0
    bpy.context.view_layer.update()
    stowed=interval(objects['Pad_FL'])[0][2]
    deploy=float(stowed-.865)
    pod0,pod1=interval(objects['Pod_01'])
    width=float(pod1[0]-pod0[0])
    depth=float(pod1[1]-pod0[1])
    # Conservative nominal static tip test on a level dispatch apron. Place all
    # cargo on the outermost extended table and assume empty remaining bays.
    deck_reach=freight.EXTEND*2
    moving=2200.0   # 2000 kg gross payload plus the moving table
    fixed=4200.0
    cg_x=deck_reach*moving/(fixed+moving)
    cg_y=max(map(abs,freight.STATIONS))*moving/(fixed+moving)
    report={
        'min_jack_to_spinning_wheel_m':round(float(jack_gap),5),
        'tire_to_outer_rail_at_bump_m':round(float(roof_gap),5),
        'folded_lock_to_slide_m':round(float(slide_gap),5),
        'pad_bottom_deployed_m':round(deploy,5),
        'pod_x_gap_m':round(.873-width,5),
        'pod_z_gap_m':round(1.399-depth,5),
        'pad_centre_spacing_m':[2*SUPPORT_X,2*SUPPORT_Y],
        'outbound_pallet_centre_m':round(deck_reach,5),
        'maximum_side_reach_m':round(float(deck_reach+interval(objects['Cradle_1'])[1][0]),5),
        'level_apron_example':{
            'fixed_mass_kg':fixed,'moving_mass_kg':moving,
            'lateral_margin_m':round(SUPPORT_X-cg_x,5),
            'longitudinal_margin_m':round(SUPPORT_Y-cg_y,5),
            'assumptions':'Single extended loaded table. Empty other bays, zero acceleration, level apron and centred dry chassis. No dynamic stability model.'
        },
    }
    print('H8 mechanism check',report,flush=True)
    assert min(slide_gap,jack_gap,roof_gap)>.001
    assert abs(deploy)<.002 and width<.8 and depth<1.10
    assert cg_x<SUPPORT_X and cg_y<SUPPORT_Y
    return report


def verify(path):
    with path.open('rb') as f:
        tag,version,total,length,chunk=struct.unpack('<4sIII4s',f.read(20))
        assert tag==b'glTF' and version==2 and chunk==b'JSON'
        doc=json.loads(f.read(length))
    nodes={n['name']:n for n in doc['nodes']}
    assert len(nodes)==len(bpy.context.scene.objects)
    assert len(doc['images'])==len(hullpaint.MAPS)
    assert all('uri' not in im for im in doc['images'])
    for side in ('L','R'):
        assert len({nodes[f'Wheel_{i}{side}']['mesh'] for i in range(1,5)})==1
    assert len({nodes['Pod_%02d'%i]['mesh'] for i in range(1,10)})==1
    markers={}
    for obj in bpy.context.scene.objects:
        if obj.type!='EMPTY' and not obj.name.startswith(('Wheel_','Tether')):
            continue
        pos=godot(obj.location)
        assert np.allclose(pos,nodes[obj.name].get('translation',[0]*3),atol=1e-6)
        markers[obj.name]=godot(obj.matrix_world.translation)
    materials={m['name']:m for m in doc['materials']}
    for name in ('H8_Ochre','H8_Gunmetal','H8_Bone','H8_MLI','H8_Dust','H8_Carbon'):
        mat=materials[name]
        pbr=mat['pbrMetallicRoughness']
        assert 'normalTexture' in mat and 'metallicRoughnessTexture' in pbr
        assert 'baseColorTexture' in pbr
        assert np.allclose(pbr['baseColorFactor'],list(bpy.data.materials[name].diffuse_color),atol=1e-5)
    counts=[]
    for obj in doc['meshes']:
        tris=verts=0
        for p in obj['primitives']:
            a=p['attributes']
            assert p.get('mode',4)==4 and {'TANGENT','NORMAL','POSITION','TEXCOORD_0'}.issubset(a)
            tris+=doc['accessors'][p['indices']]['count']//3
            verts+=doc['accessors'][a['POSITION']]['count']
        counts.append((tris,verts,len(obj['primitives'])))
    instances={name:counts[n['mesh']] for name,n in nodes.items() if 'mesh' in n}
    stats={
        'unique_meshes':len(counts),'mesh_instances':len(instances),
        'unique_triangles':sum(x[0] for x in counts),
        'unique_split_vertices':sum(x[1] for x in counts),
        'scene_triangles':sum(x[0] for x in instances.values()),
        'scene_split_vertices':sum(x[1] for x in instances.values()),
        'scene_surfaces':sum(x[2] for x in instances.values()),
        'by_instance':{k:x[0] for k,x in instances.items()},
        'material_names':sorted(materials),
    }
    return stats,dict(sorted(markers.items()))


def export_geometry(path):
    copies={}
    original={}
    for obj in bpy.context.scene.objects:
        if obj.type!='MESH':
            continue
        source=obj.data
        if source not in copies:
            mesh=source.copy()
            mesh.name='Runtime_'+source.name
            bm=bmesh.new()
            bm.from_mesh(mesh)
            big=[f for f in bm.faces if len(f.verts)>4]
            if big:
                bmesh.ops.triangulate(bm,faces=big,ngon_method='BEAUTY')
            bm.to_mesh(mesh)
            bm.free()
            mesh.update()
            copies[source]=mesh
        original[obj]=source
        obj.data=copies[source]
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(
        filepath=str(path),export_format='GLB',export_yup=True,export_apply=False,
        export_texcoords=True,export_normals=True,export_tangents=True,
        export_materials='EXPORT',export_animations=False,export_cameras=False,
        export_lights=False,export_extras=False,export_image_format='AUTO',
        export_keep_originals=False)
    stats,markers=verify(path)
    for obj,mesh in original.items():
        obj.data=mesh
    for mesh in copies.values():
        bpy.data.meshes.remove(mesh)
    bpy.context.view_layer.update()
    return stats,markers


def save(here,out,rev,root):
    assert rev>=3
    sc=bpy.context.scene
    sc.name='Tern H8'
    sc.unit_settings.system='METRIC'
    sc.render.engine='CYCLES'
    sc.cycles.device='CPU'
    bpy.context.view_layer.objects.active=root
    root.select_set(True)
    bpy.context.view_layer.update()
    shape=bounds()
    print('H8 bounds',shape,flush=True)
    report=clearance()
    assert shape['size'][0]<=4.30 and shape['size'][2]<=7.50,shape
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type!='VIEW_3D':
                continue
            sp=area.spaces.active
            sp.shading.color_type='MATERIAL'
            sp.shading.show_cavity=True
            sp.shading.cavity_type='WORLD'
            sp.overlay.show_extras=False
            sp.region_3d.view_distance=10.8
            sp.region_3d.view_location=(0,0,1.61)
            sp.region_3d.view_rotation=V((8,-11,-4)).to_track_quat('-Z','Y')
    glb=out/'tern_h8.glb'
    source=here/'tern_h8.blend'
    stats,markers=export_geometry(glb)
    maps={}
    for im in hullpaint.MAPS.values():
        rel='assets/hauler/textures/'+Path(im.filepath).name
        maps[rel]={'pixels':list(im.size),'space':im.colorspace_settings.name}
        im.filepath='//../../'+rel
    bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True,relative_remap=False)
    assert all(Path(bpy.path.abspath(im.filepath)).is_file() for im in hullpaint.MAPS.values())
    result={
        'name':'Tern H8 autonomous freight carrier',
        'revision':rev,'blender':bpy.app.version_string,
        'generator':'art/hauler/tern.py','source':'art/hauler/tern_h8.blend',
        'runtime':'assets/hauler/tern_h8.glb',
        'provenance':'Original modelling, stencils, rig, parametric UVs and seeded PBR materials made for Lunar Frontier. Shares procedural tools with Kestrel S6. No third-party art.',
        'source_bytes':source.stat().st_size,'runtime_bytes':glb.stat().st_size,
        'geometry':stats,
        'lod':'Author mesh resolution at LOD0. Additional LODs and shadow meshes are an engine import decision.',
        'collision':'Art rig only. External path simulation, collision and terrain queries.',
        'uv0':'Signed dominant-axis projection, repeating metre-scale tiles.',
        'texture_seed':hullpaint.SEED,'textures':maps,
        'coordinates':'Godot +X right, +Y up, -Z forward. Root centred at grade. Units are metres.',
        'aabb':shape,'markers':markers,
        'wheel_radius':R,'axles_z':[-a for a in AXLES],'wheel_x':[-TRACK,TRACK],
        'visual_suspension_delta':[-MAX_EXTENSION,MAX_BUMP],
        'visual_steering_limit_rad':MAX_YAW,
        'transfer':report,
    }
    (out/'manifest.json').write_text(json.dumps(result,indent=2)+'\n',encoding='utf8')
    print('H8 release',stats['scene_triangles'],'triangles',result['runtime_bytes'],
          'GLB bytes',result['source_bytes'],'source bytes',flush=True)
