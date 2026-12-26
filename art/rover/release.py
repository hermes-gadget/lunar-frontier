"""Release an editable source and verify the exported Kestrel, including every pivot."""
import json
from math import radians, sin, cos, tan
from pathlib import Path
import struct

import bpy
import bmesh
from mathutils import Vector as V
import numpy as np
import finishes

KEYS=('FL','FR','ML','MR','RL','RR')


def godot(p):
    return [round(float(x),6) for x in (p[0],p[2],-p[1])]


def check_asset(glb):
    with glb.open('rb') as f:
        ident, version, _, length, json_tag = struct.unpack('<4sIII4s',f.read(20))
        assert (ident,version,json_tag)==(b'glTF',2,b'JSON')
        doc=json.loads(f.read(length))
    nodes={n['name']:n for n in doc['nodes']}
    pivot={n.name:godot(n.matrix_world.translation) for n in bpy.context.scene.objects
           if n.type=='EMPTY' or n.name.startswith('Wheel_')}
    for name,pos in pivot.items():
        assert name in nodes, 'Dropped pivot '+name
        assert np.allclose(nodes[name].get('translation',(0,0,0)),
                           godot(bpy.data.objects[name].location),atol=1e-5),name
    for side in ('L','R'):
        assert len({nodes['Wheel_'+k+side]['mesh'] for k in 'FMR'})==1
        assert len({nodes['Fender_'+k+side]['mesh'] for k in 'FMR'})==1
    for name in ('Windshield','Port_Pane','Starboard_Pane'):
        for primitive in doc['meshes'][nodes[name]['mesh']]['primitives']:
            assert 'TEXCOORD_1' in primitive['attributes'],name
    materials={m['name']:m for m in doc['materials']}
    glass=materials['K6_Glass']
    assert glass.get('doubleSided') and glass.get('alphaMode')=='BLEND'
    for name in ('Ceramic','Titanium','MLI','Graphite','Amber'):
        material=materials['K6_'+name]
        pbr=material['pbrMetallicRoughness']
        bs=bpy.data.materials['K6_'+name].diffuse_color
        if not (all(k in pbr for k in ('baseColorTexture','metallicRoughnessTexture'))
                  and 'normalTexture' in material and
                  np.allclose(pbr.get('baseColorFactor',[1]*4),list(bs),atol=1e-4)):
            raise RuntimeError('Check colour or PBR conversion for '+str(material))
    triangles=[]
    vertices=[]
    surface_count=[]
    for mesh in doc['meshes']:
        tris=verts=0
        for p in mesh['primitives']:
            attr=p['attributes']
            assert {'TEXCOORD_0','NORMAL','POSITION','TANGENT'}.issubset(attr),mesh
            assert p.get('mode',4)==4
            tri=doc['accessors'][p['indices']]['count']
            assert tri%3==0
            tris+=tri//3
            verts+=doc['accessors'][attr['POSITION']]['count']
        triangles.append(tris)
        vertices.append(verts)
        surface_count.append(len(mesh['primitives']))
    instances=[n['mesh'] for n in nodes.values() if 'mesh' in n]
    assert not any('uri' in im for im in doc['images'])
    assert len(doc['images'])==len(finishes.MAPS),doc['images']
    stats={
      'mesh_instances':len(instances), 'unique_meshes':len(doc['meshes']),
      'unique_triangles':sum(triangles), 'unique_split_vertices':sum(vertices),
      'scene_triangles':sum(triangles[i] for i in instances),
      'scene_split_vertices':sum(vertices[i] for i in instances),
      'scene_surfaces':sum(surface_count[i] for i in instances),
      'materials':sorted(materials),
      'by_instance':{k:triangles[v['mesh']] for k,v in nodes.items() if 'mesh' in v},
    }
    print('K6 GLB verified',len(instances),'instances,',stats['scene_triangles'],
          'triangles,',len(doc['images']),'embedded maps.',flush=True)
    return stats,pivot


def bounds():
    lo=np.full(3,np.inf)
    hi=np.full(3,-np.inf)
    for obj in bpy.context.scene.objects:
        if obj.type!='MESH':
            continue
        v=np.empty(3*len(obj.data.vertices),dtype=np.float32)
        obj.data.vertices.foreach_get('co',v)
        mat=np.asarray(obj.matrix_world)
        v=v.reshape((-1,3))@mat[:3,:3].T+mat[:3,3]
        v=v[:,[0,2,1]]*np.array([1,1,-1])
        lo=np.minimum(lo,v.min(0))
        hi=np.maximum(hi,v.max(0))
    return {k:[round(float(x),5) for x in v] for k,v in
            [('min',lo),('max',hi),('size',hi-lo)]}


def visibility():
    """Reject covered display sockets. Measure armour-limited pitch through the glass."""
    bpy.context.view_layer.update()
    scene=bpy.context.scene
    deps=bpy.context.evaluated_depsgraph_get()
    driver=scene.objects['DriverEye'].matrix_world.translation
    def blocker(direction,distance):
        origin=driver.copy()
        direction=direction.normalized()
        for _ in range(5):
            if distance<=0:
                return
            hit,p,_,face,obj,_=scene.ray_cast(deps,origin,direction,distance=distance)
            if not hit:
                return
            if obj.name not in ('Windshield','Port_Pane','Starboard_Pane'):
                return obj.name
            distance-=(p-origin).length+.001
            origin=p+direction*.001
        raise ValueError('Too many transparent surfaces ahead')
    # Use points across the live number area. A change to a hood, seat or desk
    # can hide the overlay without moving its marker.
    marker=scene.objects['PilotDisplay'].matrix_world
    for x in (-.08,0,.08):
        for y in (-.024,0,.024):
            # The panel spans local X/Z in Blender and X/Y in Godot.
            d=marker@V((x,0,y))-driver
            obstacle=blocker(d,d.length-.0008)
            if obstacle:
                raise ValueError(f'PilotDisplay {x,y} obscured by {obstacle}')
    limit={}
    for sign,key in ((-1,'down_degrees'),(1,'up_degrees')):
        for step in range(460):
            pitch=radians(step*.1)*sign
            obstacle=blocker(V((0,cos(pitch),sin(pitch))),4.0)
            if obstacle:
                limit[key]=round((step-1)*.1,1)
                limit[key+'_edge']=obstacle
                break
    assert limit['down_degrees']>=20 and limit['up_degrees']>=10,limit
    limit['level_ground_from_eye_m']=round(driver.z/tan(radians(limit['down_degrees'])),2)
    print('K6 validated clear display and centre sightline',limit,flush=True)
    return limit


def save(here,out,rev,root):
    out.mkdir(parents=True,exist_ok=True)
    sc=bpy.context.scene
    sc.unit_settings.system='METRIC'
    sc.render.engine='CYCLES'
    sc.cycles.device='CPU'
    sc.name='Kestrel S6'
    root.select_set(True)
    bpy.context.view_layer.objects.active=root
    bpy.context.view_layer.update()
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type!='VIEW_3D':
                continue
            sp=area.spaces.active
            sp.shading.color_type='MATERIAL'
            sp.shading.show_cavity=True
            sp.shading.cavity_type='WORLD'
            sp.overlay.show_extras=False
            sp.region_3d.view_distance=9
            sp.region_3d.view_location=(0,0,1.62)
            sp.region_3d.view_rotation=V((7,-10,-4)).to_track_quat('-Z','Y')
    glb=out/'kestrel_s6.glb'
    blend=here/'kestrel_s6.blend'
    # Tangent generation requires tris/quads. Keep the editable cap ngons in
    # the source and triangulate only the shared runtime copies, once per mesh.
    originals={}
    variants={}
    for obj in sc.objects:
        if obj.type!='MESH':
            continue
        src=obj.data
        if src not in variants:
            dest=src.copy()
            dest.name='Runtime_'+src.name
            bm=bmesh.new()
            bm.from_mesh(dest)
            ngons=[f for f in bm.faces if len(f.verts)>4]
            if ngons:
                bmesh.ops.triangulate(bm,faces=ngons,ngon_method='BEAUTY')
            bm.to_mesh(dest)
            bm.free()
            dest.update()
            variants[src]=dest
        originals[obj]=src
        obj.data=variants[src]
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(
        filepath=str(glb),export_format='GLB',export_yup=True,export_apply=False,
        export_texcoords=True,export_normals=True,export_tangents=True,
        export_materials='EXPORT',export_animations=False,export_cameras=False,
        export_lights=False,export_extras=False,export_image_format='AUTO',
        export_keep_originals=False)
    stats,pivot=check_asset(glb)
    limits=visibility()
    for obj,src in originals.items():
        obj.data=src
    for dest in variants.values():
        bpy.data.meshes.remove(dest)
    bpy.context.view_layer.update()
    images={}
    for key,im in finishes.MAPS.items():
        rel='assets/rover/textures/'+Path(im.filepath).name
        images[rel]={'pixels':list(im.size),'space':im.colorspace_settings.name,
                     'seed':finishes.SEED}
        im.filepath='//../../'+rel
    bpy.ops.wm.save_as_mainfile(filepath=str(blend),compress=True,relative_remap=False)
    assert all(Path(bpy.path.abspath(im.filepath)).is_file() for im in finishes.MAPS.values())
    manifest={
        'name':'Kestrel S6 survey rover', 'revision':rev,
        'provenance':'Original procedural modelling, lettering, livery, UVs and PBR textures for Lunar Frontier. No third-party geometry, fonts or images.',
        'blender':bpy.app.version_string, 'generator':'art/rover/kestrel.py',
        'source':'art/rover/'+blend.name,'runtime':'assets/rover/'+glb.name,
        'source_bytes':blend.stat().st_size,'runtime_bytes':glb.stat().st_size,
        'geometry':stats,
        'uv0':'Signed major-axis projected in metres. Repeating tiles. No lightmap atlas.',
        'uv1':'Glass panes only. Unit quad per pressure pane. Runtime UV2.y=0 along head seal.',
        'maps':images,
        'lod':'Full source geometry as LOD0. No authored coarse meshes. Additional levels are an engine import decision.',
        'collision':'External chassis and six wheel queries. No collision mesh in GLB.',
        'coordinates':'Godot root-local metres, +X right, +Y up, -Z forward, neutral unladen stance.',
        'aabb':bounds(), 'driver_visibility':limits,
        'anchors':dict(sorted(pivot.items())),
        'wheel_order':KEYS, 'nominal_wheel_radius':.625,
        'motion':{
            'Suspension_*':'Local Y translation, positive upwards.',
            'Steer_*':'Local Y yaw, positive left.',
            'Wheel_*':'Local X spin. Subtract forward distance / radius.',
            'Wishbone_*':'Local Z. Rotate towards axle height.',
            'GullWing_L':'Local Z, closed 0 to open -102 degrees.',
            'SensorMast':'Local Y azimuth.',
        },
    }
    (out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf8')
    print('K6 release',glb,glb.stat().st_size,'bytes,',blend,blend.stat().st_size,
          'bytes',flush=True)
