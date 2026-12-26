"""Original lower Traverse pressure suit. Build from the Lunar Frontier root."""
from pathlib import Path
import sys, struct, tempfile
BOOT_DIR=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path[:0]=[str(BOOT_DIR.parent/key) for key in ('hands','crew','lander')]
from handkit import *
from publish import read_glb,write_glb,digest
import tailoring,footwear
OUT=BOOT_DIR.parents[1]/'assets/hands'
LEGS=('Thigh','Shin','Kneecap','Foot','Toe')


def mount():
    bones={'Pelvis'}|{name(s,k) for s in SIDES for k in LEGS}
    for key in tuple(joints):
        if key not in bones: del joints[key]
    arm=anatomy.make_armature()
    arm.name='EVA07'
    arm.data.name='EVA07'
    return arm


def abdomen():
    # Taper the suit above the buckle. The upper return lies behind even
    # the widest downwards view, with no open tube or rim toward the eye.
    b=Piece('Pressure','Pelvis')
    src=[
        (.857,.091,.092,-.011,'Slate'),(.886,.161,.128,-.009,'Slate'),
        (.932,.196,.136,-.008,'Canvas'),(.976,.201,.128,-.009,'Cloud'),
        (1.010,.198,.122,-.012,'Tape'),(1.042,.191,.116,-.017,'Tape'),
        (1.079,.184,.114,-.022,'Canvas'),(1.108,.178,.113,-.023,'Cloud'),
        (1.124,.181,.115,-.027,'Canvas'),(1.146,.182,.113,-.037,'Canvas'),
        (1.152,.181,.11,-.038,'Cloud'),(1.178,.182,.112,-.045,'Cloud'),
        (1.207,.183,.109,-.051,'Canvas'),(1.235,.187,.103,-.058,'Cloud'),
        (1.269,.194,.097,-.071,'Tape'),(1.305,.202,.094,-.084,'Slate'),
        (1.365,.194,.076,-.097,'Slate'),(1.403,.164,.057,-.11,'Tape'),
        (1.463,.137,.044,-.122,'Slate')]
    def warp(i,t,p,c,r,axis):
        crease=(.0046*sin(3*t+1.3*i)+.0035*cos(7*t-i*.7))*max(0.,1.-abs(i-9)*.204)
        return p+r.normalized()*crease
    body=loft(b,[(V((0,y,z)),rx,ry,mat_,.81) for z,rx,ry,y,mat_ in src],
              'Canvas',32,ref=X,axis=Z,warp=warp)
    for i in (4,6,9,14,16):
        seam_loop(b,body,i,.00214,'Tape')
    for side_ in SIDES:
        path=[r[8+side_*3] for r in body[6:16]]
        cord(b,path,.0024,'Tape',6)
        stitches(b,[p+Y*.0022 for p in path],'Dyneema',.00116,.012)
    # Woven tool belt and a mechanical one-hand buckle. All readable
    # marks are reused from the same local mission patch atlas as the cuff.
    ring=loft(b,[(V((0,-.007,z)),rx,ry,mat_,.79) for z,rx,ry,mat_ in [
        (.978,.201,.132,'Gasket'),(.985,.206,.135,'Slate'),(1.003,.207,.135,'Tape'),
        (1.012,.207,.136,'Slate'),(1.032,.204,.132,'Gasket'),(1.037,.201,.129,'Tape')]],
        'Tape',40,axis=Z,caps=False)
    for i in (1,4):
        seam_loop(b,ring,i,.0019,'RoleCloth')
    f=frame(X,Y*.58-Z*.815)
    n=f[2]
    p=V((0,.127,1.01))
    b.box(p,(.143,.064,.025),'Guard',.012,.002,f)
    b.box(p+n*.015,(.126,.049,.014),'Oxide',.011,.0015,f)
    b.box(p+n*.022,(.108,.034,.01),'Well',.006,.0011,f)
    b.tag('mark8',p+n*.0276,.081,.018,f)
    for s in SIDES:
        q=p+X*s*.061+n*.012
        b.bolt(q,n,.0047,'Metal',True)
        b.box(p+X*s*.074,(.009,.047,.027),'RolePaint',.003,.001,f)
        # Loop behind the belt, yellow stitched retention tab and pull.
        q=V((s*.133,.104,1.009))
        f2=frame(X-Y*.476*s,Z*-1)
        b.box(q,(.041,.082,.02),'Canvas',.006,.0014,f2)
        b.box(q+f2[2]*.012,(.029,.054,.01),'Slate',.004,.001,f2)
        b.box(q+f2[2]*.019,(.031,.016,.006),'RoleCloth',.003,.0008,f2)
        b.shaft(q-X*.017+Z*.021+f2[2]*.017,q+X*.017+Z*.021+f2[2]*.017,.0035,'Metal',8)
    # Folds frame a shallow protective plate over the base of the chest.
    # The top return is behind the visible sector at normal eye height.
    f=frame(X,Y*.345-Z)
    q=V((0,.022,1.246))
    n=f[2]
    b.box(q,(.184,.108,.038),'Slate',.024,.0036,f)
    b.box(q+n*.018,(.158,.092,.021),'Guard',.021,.0031,f)
    b.box(q+n*.026,(.136,.077,.016),'Ceramic',.017,.0024,f)
    for i in range(4):
        b.box(q+n*.035+f[1]*(i-1.5)*.013,(.096,.005,.003),'Tape',.0015,.0007,f)


def trousers(s):
    tailoring.trousers(s,False)
    foot=Piece('Pressure',blend(name(s,'Foot'),name(s,'Toe'),head(s,'Toe'),Y,.04))
    footwear.sole(foot,s,False)
    footwear.upper(foot,s,False)
    footwear.gaiter('Pressure',s,False)
    # Angled thigh grab handle and a restrained tool clip.
    u=Piece('Pressure',name(s,'Thigh'))
    p=V((s*.181,.097,.789))
    f=frame(X-Y*.746*s,Y*.154-Z)
    n=f[2]
    u.box(p,(.069,.141,.018),'Slate',.013,.002,f)
    u.box(p+n*.008,(.056,.129,.011),'Canvas',.011,.0018,f)
    for k in SIDES:
        q=p+n*.016+f[1]*k*.042
        u.box(q,(.043,.027,.009),'Guard',.004,.001,f)
        u.bolt(q+n*.006,n,.0038,'Metal')
    p+=n*.021
    path=[p+f[1]*.045,p+n*.009+f[1]*.024,p+n*.009-f[1]*.024,p-f[1]*.045]
    for j in (-1,0,1):
        cord(u,[q+f[0]*j*.006 for q in path],.0034,'RoleCloth',7)
    # Knotted ankle pull and a pair of shaped flash tabs on the instep.
    m=Piece('Pressure',name(s,'Foot'))
    for i in SIDES:
        q=V((s*.133+i*.033,.128,.131))
        m.box(q,(.013,.019,.003),'RolePaint',.003,.0007)


    # A forward-facing knee plate needs an upper return to read from above.
    # Profile it over the transverse flexion seam so the eye sees the same
    # ink and joint hardware from overhead and oblique viewing angles.
    k=Piece('Pressure',name(s,'Kneecap'))
    f=frame(X,Y*.65-Z*.76)
    p=head(s,'Shin')+Y*.076+Z*.066
    n=f[2]
    oval(k,p-Y*.005,.067,.058,.022,'Guard',f,20,10,.77)
    oval(k,p+n*.009,.058,.052,.018,'Ceramic',f,20,10,.79)
    for j in range(2):
        q=p+n*.027+f[1]*(-.011+.023*j)
        k.box(q,(.084,.008,.003),'Tape',.003,.00075,f)
    for sign in SIDES:
        q=p+n*.018+X*sign*.048
        k.bolt(q,n,.004,'Metal',True)
    k.box(p+n*.021-f[1]*.032,(.056,.012,.004),'RolePaint',.0018,.0007,f)


def facing():
    # Bend the upper return back into the wearer's blind spot. Keep the
    # buckle low, letting the articulated knees and tread carry the view.
    # The soft rear seam stays inside the capsule near walls and portals.
    body=objects['Pressure'].data
    for v in body.vertices:
        x,y,z=v.co
        if z<.635: continue
        amount=.073*easing(z,.741,1.012)+.036*easing(z,1.041,1.231)
        y-=amount*easing(y,-.165,.037)
        radial=sqrt(x*x+(.178-y)**2)
        if radial>.303:
            fit=.303+.024*(1.-exp((.303-radial)/.024))
            ratio=1.-easing(z,.635,.826)*(1.-fit/radial)
            x*=ratio
            y=.178+ratio*(y-.178)
        v.co=V((x,y,z))
    body.update()


def share_maps(header,data):
    # Reuse the original project's existing Echo texture resources rather
    # than create duplicate PNGs, UIDs, imports and VRAM allocations.
    remap={}
    pages=[]
    packed=bytearray()
    used={}
    images={k['bufferView']:k for k in header['images']}
    for i,view in enumerate(header['bufferViews']):
        assert view['buffer']==0
        start=view.get('byteOffset',0)+8
        raw=data[start:start+view['byteLength']]
        if i in images:
            image=images[i]
            path=OUT/('echo_'+image['name']+'.png')
            assert path.read_bytes()==raw,path
            image.pop('bufferView')
            image['uri']=path.name
            used[path.name]=digest(path)
        else:
            packed.extend(bytes((-len(packed))%4))
            view['byteOffset']=len(packed)
            remap[i]=len(pages)
            pages.append(view)
            packed.extend(raw)
    header['bufferViews']=pages
    for a in header['accessors']:
        assert 'sparse' not in a
        a['bufferView']=remap[a['bufferView']]
    header['buffers'][0]['byteLength']=len(packed)
    packed.extend(bytes((-len(packed))%4))
    return struct.pack('<I4s',len(packed),b'BIN\0')+packed,used


def publish(rig):
    with tempfile.TemporaryDirectory(prefix='lf_boot_') as stage:
        path=Path(stage)/'boots.glb'
        ok=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',
            export_materials='EXPORT',export_image_format='AUTO',export_texcoords=True,
            export_normals=True,export_tangents=True,export_yup=True,export_apply=True,
            export_skins=True,export_animations=False,export_cameras=False,export_lights=False)
        assert 'FINISHED' in ok
        header,data=read_glb(path)
        assert len(header['skins'])==1 and len(header['meshes'])==1
        assert set(header['nodes'][i]['name'] for i in header['skins'][0]['joints'])==set(joints)
        prim=header['meshes'][0]['primitives']
        for item in prim:
            assert {'POSITION','NORMAL','TEXCOORD_0','TANGENT','JOINTS_0','WEIGHTS_0'}<=set(item['attributes'])
        triangles=sum(header['accessors'][p['indices']]['count']//3 for p in prim)
        assert triangles==sum(len(p.vertices)-2 for p in objects['Pressure'].data.polygons)
        for m in header['materials']:
            source=bpy.data.materials[m['name']]
            pbr=m['pbrMetallicRoughness']
            if 'baseColorTexture' in pbr: pbr['baseColorFactor']=[round(c,7) for c in source.diffuse_color]
            pbr['metallicFactor']=round(source.metallic,6)
            if 'metallicRoughnessTexture' in pbr: pbr['roughnessFactor']=1.
            if m['name']=='LF_Suit_stencil':
                m.update(alphaMode='MASK',alphaCutoff=.48)
        data,maps=share_maps(header,data)
        runtime=OUT/'boots.glb'
        write_glb(path,header,data)
        assert path.stat().st_size<8*1024**2
        if not runtime.exists() or digest(path)!=digest(runtime):
            tmp=OUT/'boots.stage'
            tmp.write_bytes(path.read_bytes())
            tmp.replace(runtime)
        pack=BOOT_DIR/'boots.blend'
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.file.pack_all()
        assert all(img.packed_file for img in bpy.data.images if img.source=='FILE')
        stage=pack.with_name('_boots.blend')
        bpy.ops.wm.save_as_mainfile(filepath=str(stage),compress=True,relative_remap=True)
        stage.replace(pack)
        assert 0<pack.stat().st_size<50*1024**2
        meta={'asset':'assets/hands/boots.glb','source':'art/boots/boots.blend',
            'generator':'art/boots/build.py','controller':'scripts/crew/field_lower.gd',
            'provenance':'Original Lunar Frontier pressure trousers, footwear and first-person waist. Shared local Traverse materials.',
            'blender':bpy.app.version_string,'sha256':digest(runtime),'bytes':runtime.stat().st_size,
            'source_bytes':pack.stat().st_size,'bones':list(joints),'triangles':triangles,
            'surfaces':len(prim),'sibling_png_sha256':maps,
            'rest':'Godot metres from ground, +Y up, −Z forward. The armature is in ankle-neutral stance.',
            'footprint':'±0.126 m across the actor centre, 0.065 m forward on each step.',
            'sole_relative_to_ankle_m':[0.,-.124,-.066],'sole_length_m':.321}
        (OUT/'boots.json').write_text(json.dumps(meta,indent=2)+'\n')
        print('LOWER',triangles,'triangles,',len(prim),'surfaces,',meta['bytes'],'bytes,',len(maps),'shared maps')


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
paint()
rig=mount()
abdomen()
for side_ in SIDES: trousers(side_)
assemble(rig)
facing()
publish(rig)
