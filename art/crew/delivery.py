"""Bake rig actions, inspect skinning channels, archive and export."""
import shutil, tempfile
from suitkit import *
from kinematics import CLIPS, channels, sample, WALKS, RATE
from publish import digest,read_glb,write_glb
from look import DRAFT,dress

def library(rig):
    scene=bpy.context.scene
    scene.frame_start=1
    scene.frame_end=max(CLIPS.values())+1
    anim=rig.animation_data_create()
    bpy.context.view_layer.objects.active=rig
    for name_,frames in CLIPS.items():
        action=bpy.data.actions.new(name_)
        action.use_fake_user=True
        tracks=defaultdict(list)
        current={}
        for i in range(frames+1):
            pose=sample(name_,i/frames)
            assert max(pose.reach.values())<1.0,(name_,i,pose.reach)
            for key,loc,rot in channels(rig,pose):
                if key=='Pelvis': tracks[(key,'location')].append(loc)
                if key in current and current[key].dot(rot)<0: rot.negate()
                tracks[(key,'rotation_quaternion')].append(rot)
                current[key]=rot
        for (key,prop),values in tracks.items():
            path=f'pose.bones["{key}"].{prop}'
            for j in range(len(values[0])):
                curve=action.fcurves.new(data_path=path,index=j,action_group=key)
                data=[c for i,v in enumerate(values) for c in (float(i+1),float(v[j]))]
                curve.keyframe_points.add(len(values))
                curve.keyframe_points.foreach_set('co',data)
                for kp in curve.keyframe_points: kp.interpolation='LINEAR'
                curve.update()
        action.use_frame_range=True
        action.frame_start=1
        action.frame_end=frames+1
        print('ACTION',name_,frames,len(action.fcurves),flush=True)
    anim.action=bpy.data.actions['IdleInez']
    scene.frame_set(1)
    bpy.context.view_layer.update()
    pose=sample('IdleInez',0)
    for k in joints:
        assert (rig.pose.bones[k].head-pose.points[k]).length<.00011,k

def output(rig,path):
    rig.animation_data.action=None
    for bone in rig.pose.bones: bone.matrix_basis=Matrix.Identity(4)
    bpy.context.view_layer.update()
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_materials='EXPORT',
        export_image_format='AUTO',export_texcoords=True,export_normals=True,export_tangents=True,
        export_yup=True,export_apply=True,export_skins=True,export_animations=False,export_cameras=False,export_lights=False)
    assert 'FINISHED' in result
    h,payload=read_glb(path)
    from tracks import encode
    payload=encode(h,payload,bpy.data.actions)
    rig.animation_data.action=bpy.data.actions['IdleInez']
    bpy.context.scene.frame_set(1)
    print('EXPORTED',path.stat().st_size,'bytes',len(h.get('skins',[])),'skins',
          [(a['name'],len(a['channels'])) for a in h.get('animations',[])],flush=True)
    assert set(a['name'] for a in h['animations'])==set(CLIPS)
    assert len(h['skins'])==1
    assert len(h['skins'][0]['joints'])==len(joints)
    assert set(h['nodes'][i]['name'] for i in h['skins'][0]['joints'])==set(joints)
    animations={}
    for anim in h['animations']:
        key=anim['name']
        poses={h['nodes'][c['target']['node']]['name'] for c in anim['channels']}
        assert {'Pelvis','Head','LeftFoot','RightFoot','LeftHand','RightHand'}<=poses,(key,poses)
        duration=max(h['accessors'][s['input']]['max'][0] for s in anim['samplers'])
        assert abs(duration-CLIPS[key]/RATE)<.001,(key,duration)
        animations[key]={'frames':CLIPS[key],'duration_s':round(duration,6),'loop':True}
        if key in WALKS:
            speed,frames,stance=WALKS[key]
            animations[key].update(nominal_speed_mps=speed,per_step_m=round(speed*frames/(RATE*2),6),contact_frames=stance)
    details={}
    for n in h['nodes']:
        if 'mesh' not in n: continue
        key=n['name']
        assert key in objects and 'skin' in n,key
        mesh=h['meshes'][n['mesh']]
        mesh['name']=key
        primitives=mesh['primitives']
        for part in primitives:
            attrs=set(part['attributes'])
            assert {'TANGENT','NORMAL','TEXCOORD_0','JOINTS_0','WEIGHTS_0'}<=attrs,(key,attrs)
        tri=sum(h['accessors'][p['indices']]['count']//3 for p in primitives)
        source=sum(len(p.vertices)-2 for p in objects[key].data.polygons)
        assert source==tri,(key,source,tri)
        details[key]={'triangles':tri,'surfaces':len(primitives)}
    assert set(details)==set(objects)
    assert all('bufferView' in img and 'uri' not in img for img in h['images'])
    assert not h['buffers'][0].get('uri')
    textures=[]
    indices={}
    for i,t in enumerate(h['textures']):
        if t not in textures: textures.append(t)
        indices[i]=textures.index(t)
    h['textures']=textures
    for m in h['materials']:
        base=m['pbrMetallicRoughness']
        source=bpy.data.materials[m['name']]
        if m['name']=='LF_Suit_stencil':
            m['alphaMode']='MASK'
            m['alphaCutoff']=.48
        if 'baseColorTexture' in base: base['baseColorFactor']=[round(x,7) for x in source.diffuse_color]
        base['metallicFactor']=round(source.metallic,6)
        if 'metallicRoughnessTexture' in base: base['roughnessFactor']=1.
        for info in (m,base):
            for label,value in info.items():
                if label.endswith('Texture'): value['index']=indices[value['index']]
    write_glb(path,h,payload)
    assert path.stat().st_size<50*1024**2
    print('PASSED',len(joints),'bones',len(details),'layers',path.stat().st_size,'bytes',flush=True)
    return {'asset':'assets/crew/traverse.glb','sha256':digest(path),'bytes':path.stat().st_size,
        'source':'art/crew/traverse.blend','generator':'art/crew/build.py',
        'provenance':'Original Lunar Frontier anatomical rig, skinned equipment, motion, textile maps and graphics. DejaVu fonts on mission patches.',
        'blender':bpy.app.version_string,'coordinates':'Godot, metres, origin between soles, +Y up, −Z forward.',
        'lod':'Detailed source meshes and optional generated engine mesh LOD. One rig with interchangeable clothing layers.',
        'layers':details,'bones':list(joints),'shared_materials':len(h['materials']),
        'maps':{i['name']:list(bpy.data.images[i['name']+'.png'].size) for i in h['images']},
        'frames_per_second':RATE,'clips':animations,
        'controller':'scripts/crew/crew_art.gd',
        'profiles':{role:{'srgb':'#'+colour,'eva':role+'EVA','indoor':role+'Station',
                    'portrait':'Face'+role,'idle':'Idle'+role,'operate':'Operate'+role}
                    for role,colour in ROLES.items()},
        'attachments':{
            'LeftHand':'wrist, rig-space rest [−0.347, 0.889, −0.054]',
            'RightHand':'wrist, rig-space rest [0.347, 0.889, −0.054]',
            'Head':'LampBar tracks this joint in both suits',
            'FaceShield':'hinge [0, 1.691, −0.011], local X sweep 0 to 1.233 radians',
            'RightEye':'coordinated gaze with LeftEye, RightLid and LeftLid'},
        'habitat':{'origin':'floor for all actions','seat_top_m':0.467,'desktop_m':0.88,
                    'desktop_edge_z_m':-0.34,'keycaps_m':[0.0,0.921,-0.501],
                    'facing':'godot_anchors.facing in settlement JSON, marker node supplies translation only'}}

def publish(rig,proof=False):
    library(rig)
    tmp=DRAFT/'rig-study'
    tmp.mkdir(exist_ok=True,parents=True)
    path=tmp/'traverse.glb'
    desc=output(rig,path)
    dress('Inez',False)
    scene=bpy.context.scene
    scene.frame_end=CLIPS['IdleInez']+1
    bpy.ops.file.pack_all()
    stage=tmp/'traverse.blend' if proof else ROOT/'_traverse.blend'
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(stage),compress=True,relative_remap=True)
    desc['source_bytes']=stage.stat().st_size
    assert stage.stat().st_size<50*1024**2
    if not proof:
        stage.replace(ROOT/'traverse.blend')
        OUT.mkdir(exist_ok=True,parents=True)
        stage=OUT/'traverse.stage'
        shutil.copyfile(path,stage)
        stage.replace(OUT/'traverse.glb')
    ((tmp if proof else OUT)/'manifest.json').write_text(json.dumps(desc,indent=2)+'\n')
