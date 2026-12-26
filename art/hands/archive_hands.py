"""Write editable first-person actions and pack one skinned GLB."""
from handkit import *
from gestures import sample,channels,present
from tracks import encode
from publish import read_glb,write_glb,digest
import shutil,tempfile

def actions(rig):
    scene=bpy.context.scene
    scene.frame_start=1
    scene.frame_end=max(FRAMES.values())+1
    rig.animation_data_create()
    for key,count in FRAMES.items():
        act=bpy.data.actions.new(key)
        act.use_fake_user=True
        previous={}
        tracks=defaultdict(list)
        for frame in range(count+1):
            p=sample(key,frame/count)
            assert max(p.reach.values())<1.,(key,frame,p.reach)
            for bone,loc,rot in channels(rig,p):
                if bone=='Pelvis': tracks[bone,'location'].append(loc)
                if bone in previous and previous[bone].dot(rot)<0: rot.negate()
                tracks[bone,'rotation_quaternion'].append(rot)
                previous[bone]=rot
        for (bone,channel),values in tracks.items():
            path=f'pose.bones["{bone}"].{channel}'
            for j in range(len(values[0])):
                curve=act.fcurves.new(data_path=path,index=j,action_group=bone)
                curve.keyframe_points.add(len(values))
                curve.keyframe_points.foreach_set('co',[v for i,q in enumerate(values) for v in (float(i+1),q[j])])
                for pt in curve.keyframe_points: pt.interpolation='LINEAR'
                curve.update()
        act.use_frame_range=True
        act.frame_start=1
        act.frame_end=count+1
        print('BAKED',key,count,len(act.fcurves),flush=True)

def export(rig,path):
    for bone in rig.pose.bones: bone.matrix_basis=Matrix.Identity(4)
    bpy.context.view_layer.update()
    ok=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_materials='EXPORT',
        export_image_format='AUTO',export_texcoords=True,export_normals=True,export_tangents=True,
        export_yup=True,export_apply=True,export_skins=True,export_animations=False,export_cameras=False,export_lights=False)
    assert 'FINISHED' in ok
    h,data=read_glb(path)
    data=encode(h,data,bpy.data.actions)
    assert len(h['skins'])==1
    assert set(h['nodes'][k]['name'] for k in h['skins'][0]['joints'])==set(joints)
    assert set(a['name'] for a in h['animations'])==set(FRAMES)
    motions={}
    for a in h['animations']:
        k=a['name']
        t=max(h['accessors'][s['input']]['max'][0] for s in a['samplers'])
        assert abs(t-FRAMES[k]/motion.RATE)<1.e-5
        tracked={h['nodes'][ch['target']['node']]['name'] for ch in a['channels']}
        assert tracked==set(joints)
        motions[k]={'frames':FRAMES[k],'duration_s':round(t,6),'loop':k in LOOPS}
    layers={}
    for item in h['nodes']:
        if 'mesh' not in item: continue
        key=item['name']
        assert 'skin' in item and key in objects
        mesh=h['meshes'][item['mesh']]
        mesh['name']=key
        primitives=mesh['primitives']
        for part in primitives:
            assert {'POSITION','NORMAL','TEXCOORD_0','TANGENT','JOINTS_0','WEIGHTS_0'}<=set(part['attributes'])
        count=sum(h['accessors'][s['indices']]['count']//3 for s in primitives)
        assert count==sum(len(p.vertices)-2 for p in objects[key].data.polygons)
        layers[key]={'triangles':count,'surfaces':len(primitives)}
    assert set(layers)==set(objects)
    assert all('bufferView' in im and 'uri' not in im for im in h['images'])
    assert not h['buffers'][0].get('uri')
    unique=[]
    remap={}
    for i,tex in enumerate(h['textures']):
        if tex not in unique: unique.append(tex)
        remap[i]=unique.index(tex)
    h['textures']=unique
    for m in h['materials']:
        master=bpy.data.materials[m['name']]
        props=m['pbrMetallicRoughness']
        if m['name']=='LF_Suit_stencil':
            m.update(alphaMode='MASK',alphaCutoff=.48)
        if 'baseColorTexture' in props:
            props['baseColorFactor']=[round(q,7) for q in master.diffuse_color]
        props['metallicFactor']=round(master.metallic,6)
        if 'metallicRoughnessTexture' in props: props['roughnessFactor']=1.
        for src in (m,props):
            for label,value in src.items():
                if label.endswith('Texture'): value['index']=remap[value['index']]
    write_glb(path,h,data)
    assert path.stat().st_size<50*1024**2
    print('PACKED',path.stat().st_size,'bytes',len(joints),'joints',layers,flush=True)
    return {'asset':'assets/hands/echo.glb','source':'art/hands/echo.blend',
            'generator':'art/hands/build.py','controller':'scripts/crew/field_hands.gd',
            'provenance':'Original Lunar Frontier Traverse suit skin, authored hand poses, Echo S14 instrument, textile and dial maps. DejaVu lettering.',
            'blender':bpy.app.version_string,'sha256':digest(path),'bytes':path.stat().st_size,
            'camera':'First-person Godot camera-local metres, up +Y, forward −Z. Rotation and offset are baked from the anatomical rig.',
            'reference_vertical_fov_deg':VFOV,'layers':layers,'bones':list(joints),'materials':len(h['materials']),
            'maps':{i['name']:list(bpy.data.images[i['name']+'.png'].size) for i in h['images']},
            'frames_per_second':motion.RATE,'clips':motions,
            'reader':{'mount':'LeftHand','swivel':'Turntable','fold':'Hinge','needle':'Sweep','thumb_key':'Key'},
            'vehicle':{'reference':'DriverEye','controller':'scripts/crew/driver_hands.gd',
                       'shaft_xyz_m':[-.38,1.536,-1.21],'axis_xyz':[0,.49,.87],
                       'hand_spacing_m':.412,'max_turn_deg':13,'active_meshes':['Pressure','Gauntlets','SeatHarness'],
                       'mount':'Kestrel S6 HandController, parented in local coordinates at DriverEye',
                       'trim':'Quilted collar, compression suit, pilot harness, knee plates and seated boot covers',
                       'sample':'Steer −1 left to +1 right, brake 0 to 1, reverse and enabled flags, dt in seconds',
                       'visibility':'Layer 20 on the cockpit camera only. Restore controls on disable or teardown.',
                       'thumbs':{'left':'brake','right':'reverse','press_s':.133333},
                       'cabin_idle':'Cabin is a relaxed on-foot pose for pressurised interiors.',
                       'Yoke':'Continuous parameter. Left 0, centre 0.5, right 1.',
                       'Rockers':'Independent thumb poses. Normalised pressures 0 to 1.'},
            'contact':{'action':'Reach','bone':'RightIndex3','phase':.5,'tip_xyz_m':[.149,-.073,-.584]}}

def publish(rig,proof):
    actions(rig)
    target=DRAFT/'proof' if proof else DELIVERY
    folder=target if proof else HERE
    target.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(prefix='lf_hand_') as staging:
        glb=Path(staging)/'echo.glb'
        meta=export(rig,glb)
        rig.animation_data.action=bpy.data.actions['Survey']
        scene=bpy.context.scene
        scene.frame_end=FRAMES['Survey']+1
        scene.frame_set(1+FRAMES['Survey']//2)
        bpy.context.view_layer.update()
        check=sample('Survey',.5)
        assert all((rig.pose.bones[k].head-check.points[k]).length<.0001 for k in joints)
        # Save the default reader edit with the alternate seat layer muted.
        objects['SeatHarness'].hide_set(True)
        objects['SeatHarness'].hide_render=True
        bpy.ops.file.pack_all()
        bpy.context.preferences.filepaths.save_version=0
        temp=folder/'_echo.blend'
        bpy.ops.wm.save_as_mainfile(filepath=str(temp),compress=True,relative_remap=True)
        meta['source_bytes']=temp.stat().st_size
        assert 0<meta['source_bytes']<50*1024**2
        temp.replace(folder/'echo.blend')
        tmp=target/'echo.stage'
        shutil.copyfile(glb,tmp)
        tmp.replace(target/'echo.glb')
        (target/'manifest.json').write_text(json.dumps(meta,indent=2)+'\n')
