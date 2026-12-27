"""Hearth watch uniform. Reuses the Traverse anatomical bind pose and Echo's fabrics."""
import struct, sys, tempfile
from pathlib import Path
HERE=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE.parent/f) for f in ('hands','crew','lander')]
from handkit import *
HERE=Path(__file__).resolve().parent
from publish import read_glb,write_glb,digest
OUT=HERE.parents[1]/'assets'/'hands'
HANDS='WorkHands'
LOWER='DayShift'
DARK='Slate'
LINER='Sage'
SEAM='Charcoal'
PIPING='RoleCloth'

def fingertip(s,j):
    prefix=name(s,DIGITS[j])
    a,b,c=(joints[prefix+str(i)] for i in (1,2,3))
    def weights(p):
        x=easing((p-a.head).dot(a.axis),-.011,.013)
        y=easing((p-b.head).dot(b.axis),-.01,.011)
        z=easing((p-c.head).dot(c.axis),-.008,.01)
        return [(name(s,'Hand'),1-x),(prefix+'1',x-y),(prefix+'2',y-z),(prefix+'3',z)]
    draw=Piece('Dermis',weights)
    r=(.0105,.01065,.0100,.0086,.0137)[j]
    dorsal=a.axis.cross(Y).normalized()
    if dorsal.x*s<0:dorsal.negate()
    if j==4:dorsal=(X*s*.36+Y*.68+Z*.37).normalized()
    stations=[
        (a,-.33,1.18,'Skin'),(a,-.06,1.10,'Skin'),(a,.14,1.03,'Skin'),
        (a,.42,.984,'Skin'),(a,.71,.895,'Skin'),(a,.87,.956,'Blush'),
        (a,.94,1.,'Blush'),(a,.99,.948,'Fold'),(b,.013,.969,'Blush'),
        (b,.082,.97,'Blush'),(b,.213,.926,'Skin'),(b,.53,.818,'Skin'),
        (b,.78,.798,'Blush'),(b,.93,.816,'Fold'),(c,.022,.834,'Blush'),
        (c,.15,.792,'Skin'),(c,.46,.772,'Skin'),(c,.672,.732,'Skin'),
        (c,.784,.663,'Blush'),(c,.895,.512,'Blush'),(c,.954,.327,'Blush'),(c,.994,.111,'Blush')]
    loft(draw,[(seg.head.lerp(seg.tail,t),m*r*.959,m*r,ink) for seg,t,m,ink in stations],
         'Skin',20,ref=dorsal,shape=.921)
    z=(dorsal-c.axis*dorsal.dot(c.axis)).normalized()
    tangent=c.axis.cross(z).normalized()
    f=frame(tangent,c.axis)
    pad=c.head.lerp(c.tail,.53)+z*r*.641
    # The thin translucent crescent at each nail bed is geometry.
    draw=Piece(HANDS,weights)
    oval(draw,pad,r*.548,c.length*.298,r*.103,'Nail',f,16,7,.76)
    oval(draw,pad-c.axis*c.length*.17+z*r*.051,r*.388,c.length*.091,r*.055,'Lunula',f,12,6,.81)

def hand(s):
    wrist=head(s,'Hand')
    knuckles=end(s,'Hand')
    long=(knuckles-wrist).normalized()
    outside=(X-long*long.x).normalized()*s
    across=long.cross(outside)
    def bind(p):
        t=easing((p-wrist).dot(long),-.022,.031)
        return [(name(s,'Forearm'),1.-t),(name(s,'Hand'),t)]
    b=Piece('Dermis',bind)
    stations=[(-.74,.029,.034),(-.53,.026,.032),(-.38,.024,.031),(-.18,.022,.03),
        (.02,.0215,.032),(.175,.022,.034),(.3,.0227,.037),(.47,.024,.043),
        (.67,.021,.045),(.829,.019,.047),(.95,.016,.045),(.994,.012,.041),(1.044,.009,.03)]
    def warp(i,theta,p,o,v,n):
        if i<6:return p
        # Taper the metacarpals down to the outside finger and bow the palm.
        a=(p-o).dot(Y)/.046
        return p+outside*((1.-a*a)*.002)+long*(-.009*max(0,-a)**2)
    loft(b,[(wrist.lerp(knuckles,t),u,v) for t,u,v in stations],'Skin',36,
         ref=outside,axis=long,shape=.835,warp=warp)
    # Thumb saddle, hypothenar pad, metacarpal joints and dorsal tendons.
    f=frame(across,long)
    oval(b,wrist.lerp(knuckles,.438)-outside*.013+Y*.018,.021,.034,.016,'Skin',f,20,12)
    oval(b,wrist.lerp(knuckles,.516)-outside*.015-Y*.023,.017,.03,.009,'Skin',f,20,10)
    for j in range(4):
        pt=head(s,DIGITS[j]+'1')
        oval(b,pt-long*.006+outside*.012,.0104,.016,.008,'Blush',f,16,9)
        a=wrist+outside*.020+Y*(1.5-j)*.013
        d=pt+outside*.011
        t=(d-a).normalized()
        oval(b,a.lerp(d,.45)+outside*.004,.0039,(d-a).length*.435,.0023,'Skin',frame(t.cross(outside),t),12,9,.87)
    for j in range(5):fingertip(s,j)

def sleeve(s):
    sh=head(s,'Arm')
    elbow=head(s,'Forearm')
    wrist=head(s,'Hand')
    upper=(elbow-sh).normalized()
    axis=(wrist-elbow).normalized()
    b=Piece(HANDS,blend(name(s,'Arm'),name(s,'Forearm'),elbow,(upper+axis).normalized(),.058))
    profile=[]
    for t,w,d in [(-.18,.045,.053),(-.115,.07,.075),(.05,.072,.076),(.139,.062,.071),
                (.473,.06,.063),(.68,.053,.06),(.78,.058,.057),(.81,.059,.058),(.86,.049,.055),(.94,.051,.056)]:
        profile.append((sh.lerp(elbow,t),w,d,DARK))
    for t,w,d,ink in [(0,.051,.056,DARK),(.09,.049,.051,DARK),(.145,.051,.052,DARK),(.237,.052,.051,DARK),
            (.41,.047,.05,DARK),(.465,.049,.051,DARK),(.536,.044,.043,DARK),(.558,.046,.048,DARK),(.588,.046,.048,DARK),
            (.606,.041,.043,DARK),(.631,.044,.049,DARK),(.658,.043,.045,DARK),(.707,.039,.044,SEAM),
            (.727,.039,.043,PIPING),(.751,.038,.042,SEAM),(.811,.035,.04,SEAM),(.824,.032,.036,SEAM)]:
        profile.append((elbow.lerp(wrist,t),w,d,ink))
    def crease(i,a,p,c,r,n):
        k=.0027*min(1,(len(profile)-i-1)/5)
        return p+r.normalized()*k*(.65*sin(7*a-1.47*i)+sin(3*a+i*1.32))
    rows=loft(b,profile,DARK,32,ref=X,warp=crease)
    for at in (4,6,18,21,22,25):seam_loop(b,rows,at,.0018,SEAM)
    for j in (6,22):
        cord(b,[row[j] for row in rows[1:22]],.0019,SEAM)
        stitches(b,[row[j+1] for row in rows[2:22]],LINER,.00067,.008)
    for j in range(32):cord(b,[row[j] for row in rows[22:]],.00069,'Tape',5)
    if s<0:return
    # Analog station watch on the right forearm. No emissive materials.
    strap=Piece(HANDS,name(s,'Forearm'))
    d=wrist-axis*.025
    n=(X-axis*axis.x).normalized()
    u=axis.cross(n)
    f=frame(u,axis)
    loft(strap,[(d+axis*t,r,r*1.2) for t,r in [(-.012,.026),(-.009,.029),(.009,.0285),(.012,.026)]],'Rubber',32,ref=n)
    d+=n*.028
    strap.turn(d,n,[(-.003,.017),(0,.019),(.007,.019),(.009,.017),(.009,.015),(.008,.015)],'Oxide',48)
    strap.turn(d,n,[(.008,.015),(.009,.015)],'Well',48)
    for i in range(12):
        t=i*pi/6
        outer=u*cos(t)+axis*sin(t)
        strap.shaft(d+n*.009+outer*.012,d+n*.009+outer*.014,.0005,PIPING if i%3==0 else 'Dyneema',6)
    for dir,r,ink in [(u*.6+axis,.009,'Cloud'),(-u+axis*.6,.012,PIPING)]:
        strap.shaft(d+n*.0094,d+n*.0094+dir.normalized()*r,.00065,ink,8)

def shoe(s):
    foot=head(s,'Foot')
    ball=head(s,'Toe')
    b=Piece(LOWER,blend(name(s,'Foot'),name(s,'Toe'),ball,Y,.024))
    base=V((s*.134,.055,0))
    def warp(i,a,p,c,v,n):
        t=(p.y-.055)/.146
        # Narrow heel, toe splay and upturn at the front.
        p.x=base.x+(p.x-base.x)*(.947+.108*t-.035*t*t)+s*t*.006
        p.z+=.016*easing(t,.64,1.)+.004*easing(t,-.66,-1.)
        return p
    shell=loft(b,[(base+Z*z+Y*dy,w,d,m) for z,w,d,dy,m in [
        (.002,.055,.139,0,'Gasket'),(.006,.061,.145,0,'Grip'),(.012,.064,.146,0,'Gasket'),
        (.014,.064,.146,0,'Cloud'),(.028,.063,.145,0,'Dyneema'),(.031,.062,.145,0,'Cloud'),
        (.034,.06,.144,0,'Canvas'),(.043,.06,.14,0,'RoleCloth'),(.052,.059,.137,0,'RoleCloth'),
        (.065,.057,.128,-.008,'RoleCloth'),(.08,.054,.108,-.028,'RoleCloth'),
        (.099,.05,.087,-.048,'RoleCloth'),(.114,.048,.072,-.06,'RoleCloth'),
        (.124,.047,.066,-.065,'Charcoal'),(.13,.047,.059,-.066,'Charcoal'),
        (.131,.041,.054,-.066,'Charcoal'),(.127,.035,.048,-.066,'Charcoal')]],
        'RoleCloth',32,axis=Z,shape=.71,warp=warp)
    for k in (3,6,8,14):seam_loop(b,shell,k,.00145,'Gasket' if k==6 else 'Canvas')
    for i in (0,16):
        path=[row[i] for row in shell[7:14]]
        cord(b,path,.005,SEAM,10)
        stitches(b,path,'Dyneema',.0012,.006)
    # Interval lacing follows the toe ramp instead of a flat quad.
    u=V((1,-.04*s,0)).normalized()
    pairs=[]
    for j,(y,z) in enumerate([(.119,.077),(.104,.086),(.086,.094),(.067,.102),(.051,.115),(.041,.128)]):
        p=V((s*.136,y,z))
        points=[p+u*(d*(.026-.001*j)) for d in SIDES]
        for point in points:
            b.turn(point,Z,[(0,.0043),(.002,.0046),(.003,.0028)],'Oxide',12)
        for i in range(2):
            if pairs:cord(b,[pairs[-1][i],pairs[-1][i].lerp(points[1-i],.5)+Z*(.009+i*.002),points[1-i]],.0022,'Dyneema',8)
        pairs.append(points)
    cuff=Piece(LOWER,name(s,'Shin'))
    loft(cuff,[(foot+Z*z,rx,ry,m) for z,rx,ry,m in [
            (-.05,.041,.057,SEAM),(.012,.041,.048,SEAM),(.027,.041,.047,LINER),(.042,.04,.043,SEAM),(.078,.044,.046,SEAM)]],
            SEAM,24)
    for i in range(7):
        box=base+Y*((i-3)*.029)+Z*.003
        b.box(box,(.091,.006,.005),'Rubber',.002,.0007)

def slacks(s):
    hip=head(s,'Thigh')
    knee=head(s,'Shin')
    ankle=head(s,'Foot')
    axis=(hip-ankle).normalized()
    b=Piece(LOWER,blend(name(s,'Shin'),name(s,'Thigh'),knee,axis,.078))
    rings=[]
    for t,w,d,m in [(.124,.045,.051,SEAM),(.148,.051,.057,'Tape'),(.218,.053,.06,DARK),(.25,.061,.067,DARK),(.296,.058,.061,DARK),
        (.326,.062,.07,DARK),(.522,.062,.074,DARK),(.691,.062,.07,DARK),(.752,.061,.069,DARK),(.781,.066,.072,DARK),
        (.834,.068,.076,SEAM),(.868,.068,.078,SEAM),(.971,.067,.075,SEAM)]:
        rings.append((ankle.lerp(knee,t),w,d,m))
    for t,w,d,m in [(.018,.068,.074,SEAM),(.149,.073,.078,SEAM),(.19,.075,.083,DARK),(.239,.074,.09,DARK),
        (.412,.078,.091,DARK),(.593,.083,.099,DARK),(.8,.087,.111,DARK),(.966,.092,.117,DARK),(1.051,.084,.11,DARK)]:
        rings.append((knee.lerp(hip,t),w,d,m))
    def warp(i,t,p,c,r,a):return p+r.normalized()*(.0037*sin(4*t+i*1.228)+.0024*cos(6*t-1.333*i))
    rows=loft(b,rings,DARK,28,axis=axis,shape=.928,warp=warp)
    for j in (1,2,10,15):seam_loop(b,rows,j,.002,'Tape')
    for j in ((1,12) if s==1 else (2,13)):
        cord(b,[row[j] for row in rows],.0019,SEAM)
        stitches(b,[row[j+1] for row in rows],LINER,.00082,.008)
    # A woven pocket cut diagonally across the thigh. Two exposed zipper teeth.
    face=(Y+X*s*.44).normalized()
    up=(hip-knee).normalized()
    f=frame(face.cross(up),up)
    p=knee.lerp(hip,.51)+face*.087
    b.box(p,(.098,.145,.017),'Tape',.016,.004,f)
    b.box(p+f[2]*.01,(.084,.133,.015),DARK,.014,.003,f)
    b.box(p+f[2]*.02+f[1]*.041,(.081,.009,.005),SEAM,.003,.001,f)
    b.box(p+f[2]*.026+f[1]*.042+f[0]*.027,(.015,.041,.004),PIPING,.004,.001,f)
    for i in SIDES:
        q=p+f[2]*.017+f[0]*i*.041
        stitches(b,[q-f[1]*.053,q+f[1]*.052],LINER,.00086,.007)
    shoe(s)

def waist():
    b=Piece(LOWER,'Pelvis')
    body=loft(b,[(V((0,y,z)),rx,ry,m) for z,y,rx,ry,m in [
        (.869,-.011,.109,.083,DARK),(.9,-.01,.17,.117,DARK),(.958,-.009,.185,.119,DARK),
        (.976,-.01,.179,.112,SEAM),(1.01,-.011,.166,.111,SEAM),(1.032,-.015,.171,.111,LINER),
        (1.041,-.022,.175,.113,LINER),(1.115,-.026,.163,.111,LINER),(1.156,-.03,.166,.112,LINER),
        (1.236,-.062,.166,.104,LINER),(1.418,-.121,.124,.06,SEAM)]],DARK,36,axis=Z,shape=.85)
    for k in (3,4,5,7):seam_loop(b,body,k,.0023,'Tape')
    f=frame(X,Y*.61-Z*.79)
    b.box(V((0,.107,.999)),(.099,.05,.021),'Oxide',.007,.002,f)
    b.box(V((0,.114,1.004)),(.059,.036,.015),'Rubber',.006,.002,f)
    for s in SIDES:
        b.box(V((s*.087,.096,.995)),(.028,.073,.016),DARK,.005,.0015,f)
    # Upper torso and head are real-scale shadow casters, invisible in camera.
    b=Piece('Profile','Chest')
    loft(b,[(V((0,y,z)),x,r) for z,y,x,r in [(1.04,-.013,.158,.113),
        (1.306,-.015,.191,.128),(1.44,-.016,.203,.131),(1.5,-.02,.143,.088),
        (1.52,-.019,.062,.068),(1.61,0,.058,.062)]],DARK,20,axis=Z)
    oval(Piece('Profile','Head'),V((0,.013,1.672)),.087,.102,.126,DARK,PLAN,16,11,.853)

def continuous_skin():
    # Resolve the webbing and smooth the bases of the individual digits.
    # Transfer signed anatomical weights from the original articulated
    # surfaces. Fingernails and the wristwatch stay discrete.
    source=objects.pop('Dermis')
    skin=source.copy()
    skin.data=source.data.copy()
    bpy.context.scene.collection.objects.link(skin)
    active=bpy.context.view_layer.objects
    bpy.ops.object.select_all(action='DESELECT')
    active.active=skin
    skin.select_set(True)
    skin.data.remesh_voxel_size=.00163
    skin.data.use_remesh_preserve_attributes=True
    bpy.ops.object.voxel_remesh()
    modifier=skin.modifiers.new('Webbing','SMOOTH')
    modifier.iterations=4
    modifier.factor=.79
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    source.select_set(True)
    active.active=source
    bpy.ops.object.data_transfer(data_type='VGROUP_WEIGHTS',use_create=True,vert_mapping='POLYINTERP_NEAREST',
                                 layers_select_src='ALL',layers_select_dst='NAME',mix_mode='REPLACE')
    source.select_set(False)
    active.active=skin
    bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
    bpy.ops.object.vertex_group_smooth(group_select_mode='ALL',factor=.48,repeat=4)
    bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL',limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    assert all(v.groups for v in skin.data.vertices)
    bpy.ops.object.shade_smooth()
    uv=skin.data.uv_layers.active or skin.data.uv_layers.new()
    for loop in skin.data.loops:
        x,y,z=skin.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv=(y+.5,z-.5+x*.15)
    bpy.data.objects.remove(source,do_unlink=True)
    target=objects[HANDS]
    target.select_set(True)
    active.active=target
    bpy.ops.object.join()

def share_maps(h,data):
    maps={k['bufferView']:k for k in h['images']}
    compact=bytearray()
    remap={}
    retained=[]
    for i,v in enumerate(h['bufferViews']):
        a=v.get('byteOffset',0)+8
        raw=data[a:a+v['byteLength']]
        if i in maps:
            ref=maps[i]
            path=OUT/('echo_'+ref['name']+'.png')
            assert path.read_bytes()==raw,path
            ref.pop('bufferView')
            ref['uri']=path.name
        else:
            compact.extend(bytes((-len(compact))%4))
            remap[i]=len(retained)
            v['byteOffset']=len(compact)
            retained.append(v)
            compact.extend(raw)
    h['bufferViews']=retained
    for a in h['accessors']:a['bufferView']=remap[a['bufferView']]
    h['buffers'][0]['byteLength']=len(compact)
    compact.extend(bytes((-len(compact))%4))
    return struct.pack('<I4s',len(compact),b'BIN\0')+compact

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
paint()
for key,hue,r in [('Skin','ad6950',.54),('Blush','aa604b',.58),('Fold','9f5c46',.59),
                  ('Nail','c98975',.39),('Lunula','d09a80',.42)]:mat(key,hue,.009,r)
rig=anatomy.make_armature()
for s in SIDES:
    hand(s)
    sleeve(s)
    slacks(s)
waist()
assemble(rig)
continuous_skin()
# Draw the abdomen back out of the near plane of the head camera.
for v in objects[LOWER].data.vertices:
    x,y,z=v.co
    if z<.635:continue
    y-=(.073*easing(z,.741,1.012)+.036*easing(z,1.041,1.231))*easing(y,-.165,.037)
    radial=sqrt(x*x+(.178-y)**2)
    if radial>.303:
        fit=.303+.024*(1-exp((.303-radial)/.024))
        ratio=1.-easing(z,.635,.826)*(1.-fit/radial)
        x*=ratio
        y=.178+ratio*(y-.178)
    v.co=V((x,y,z))
objects[LOWER].data.update()
for data in (bpy.data.materials,bpy.data.images):
    for block in list(data):
        if block.users==0:data.remove(block)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'daywear.blend'),compress=True)
path=OUT/'daywear.glb'
with tempfile.TemporaryDirectory(prefix='lf-daywear-') as stage:
    dest=Path(stage)/'daywear.glb'
    bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',export_texcoords=True,
        export_normals=True,export_tangents=True,export_yup=True,export_apply=True,
        export_skins=True,export_animations=False,export_cameras=False,export_lights=False)
    h,data=read_glb(dest)
    assert len(h['skins'])==1
    for m in h['materials']:
        source=bpy.data.materials[m['name']]
        pbr=m['pbrMetallicRoughness']
        if 'baseColorTexture' in pbr:pbr['baseColorFactor']=[round(c,7) for c in source.diffuse_color]
        pbr['metallicFactor']=round(source.metallic,6)
        if 'metallicRoughnessTexture' in pbr:pbr['roughnessFactor']=1.
    info={}
    for n in h['nodes']:
        if 'mesh' not in n:continue
        tris=0
        for p in h['meshes'][n['mesh']]['primitives']:
            assert {'NORMAL','TANGENT','JOINTS_0','WEIGHTS_0','TEXCOORD_0'}<=p['attributes'].keys()
            tris+=h['accessors'][p['indices']]['count']//3
        info[n['name']]=tris
    data=share_maps(h,data)
    write_glb(dest,h,data)
    path.write_bytes(dest.read_bytes())
    meta=dict(asset=path.name,blender=bpy.app.version_string,sha256=digest(path),triangles=info,bytes=path.stat().st_size,
              materials=len(h['materials']),maps=[i['uri'] for i in h['images']],joints=len(h['skins'][0]['joints']))
    (OUT/'daywear.json').write_text(json.dumps(meta,indent=2)+'\n')
