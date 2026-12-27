"""Horizon watch station, two-place pressure-room desk. Blender metres, +Y forward."""
from pathlib import Path
import bpy,sys,struct,tempfile,json,hashlib
from math import sin,cos,tau,pi
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
OUT=ROOT/'assets'/'control'
sys.path.insert(0,str(HERE.parent/'habitat'))
sys.dont_write_bytecode=True
import fabricate as art
import finish
from fabricate import Basis,TOP,X,Y,Z,V,rod,bar,hose,part,wall
from hatches import crest
from cabin import travel_mug
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
finish.make()
scene=bpy.context.scene
scene.unit_settings.system='METRIC'
scene['datum']='Room origin at deck centre / north glass +Y / tilt 0.24 rad'
coll=bpy.data.collections.new('Horizon / Observation station')
scene.collection.children.link(coll)
def box(b,x,y,z,w,d,h,mat='shell',r=.014,s=.003):
    b.plate((x,y,z),(w,d,h),mat,r,s,3)
def badge(b,text,x,y,z,h,col='white'):
    b.label(text,x,y,z,h,col,weight=.132)
def knob(b,x,y,r,mat='bright'):
    b.disc((x,y,.007),r*1.29,.014,'rubber',22)
    b.disc((x,y,.018),r,.022,mat,22,.003)
    box(b,x,y+r*.47,.029,r*.23,r*.69,.003,'ink',.001,.0004)
def vents(b,x,y,z,w,n):
    box(b,x,y,z,w+.024,n*.023+.012,.009,'rubber')
    for i in range(n):box(b,x,y+.023*(i-(n-1)*.5),z+.005,w,.011,.009,'iron',.004,.001)
def switch(b,x,y,z,c):
    box(b,x,y,z,.048,.062,.018,'rubber',.006)
    box(b,x,y,z+.013,.038,.053,.016,c,.005)
    box(b,x,y+.012,z+.021,.02,.005,.002,'white',.002,.0003)
def chair(x):
    # Low rounded backs keep a standing operator's view clear at 1.65 m.
    q=TOP.at(x,1.6,0)
    for z,r,l,m in [(.02,.283,.04,'slate'),(.05,.216,.041,'rubber'),(.082,.155,.055,'iron'),(.223,.078,.29,'bright'),(.272,.11,.149,'graphite'),(.368,.183,.063,'iron')]:
        q.disc((0,0,z),r,l,m,32,.006)
    q.rim((0,0,.063),.191,.178,.018,'orange')
    box(q,0,0,.404,.606,.581,.092,'shell',.115,.021)
    box(q,0,.019,.484,.565,.531,.119,'indigo',.106,.046)
    for side in [-1,1]:
        box(q,side*.264,0,.502,.064,.441,.107,'grip',.032,.023)
        rod(q.p(side*.249,-.141,.372),q.p(side*.236,-.281,.75),.026,'titanium')
    back=Basis(q.p(0,-.259,.764),X,(0,-.118,.993))
    box(back,0,0,0,.59,.524,.091,'blue',.094,.016)
    box(back,0,.003,-.052,.552,.467,.111,'indigo',.089,.033)
    box(back,0,.191,.008,.493,.123,.136,'orange',.054,.026)
    box(back,0,-.051,.052,.52,.311,.059,'linen',.054,.013)
    vents(back,0,-.097,.082,.241,3)
    box(back,0,.017,.083,.29,.041,.009,'ink',.005)
    badge(back,'WATCH  0'+('1' if x<0 else '2'),0,.017,.089,.025)
    back.studs(0,-.05,.083,.433,.207,.012)
    for side in [-1,1]:
        box(back,side*.21,-.035,.086,.044,.36,.014,'grip')
        box(back,side*.21,-.075,.097,.06,.072,.019,'bright')
        box(back,side*.21,-.075,.108,.046,.059,.014,'orange')
def survey(f):
    # A paper contour notebook clipped to the shelf, with a tethered grease pencil.
    g=f.at(.655,.27,.012,-.145)
    box(g,0,0,.007,.308,.336,.012,'orange')
    box(g,0,0,.018,.291,.321,.012,'sheet')
    box(g,0,.143,.026,.127,.029,.006,'iron',.006)
    badge(g,'RIM  SURVEY',-.008,.089,.025,.018,'ink')
    for n in range(4):
        def iso(i):
            a=tau*i/19.
            r=(.03+n*.019)*(1+.16*sin(a*3+n*.22))
            return (r*cos(a),-.026+r*sin(a)*.72)
        for k in range(19):g.line(iso(k),iso(k+1),.025,.0024,'blue')
    g.line((-.09,-.075),(.078,.035),.026,.004,'rescue')
    g.disc((.078,.035,.027),.007,.002,'rescue',12)
    for y in [-.109,-.129]:g.line((-.098,y),(.035,y),.025,.003,'slate')
    rod(g.p(.116,-.132,.033),g.p(.12,.086,.033),.006,'saffron')
    rod(g.p(.12,.083,.033),g.p(.12,.11,.033),.007,'bright')
def desk(side):
    x=1.15*side
    base=TOP.at(x,2.58,0)
    # Stamped underframe and a suspended return-filter drawer.
    # The two boots reach Y=2.13 in the authored seated cycle. Recess
    # the drawers between the air filters to leave a full-depth footwell.
    box(base,0,.203,.347,1.942,.683,.654,'graphite',.083,.026)
    box(base,0,.209,.359,1.962,.667,.593,'linen',.075,.019)
    face=Basis((x,2.427,.371),X,Z)
    box(face,0,0,0,1.885,.511,.042,'blue',.066,.011)
    for i in [-1,1]:
        box(base,.735*i,-.294,.349,.46,.48,.656,'graphite',.049,.017)
        box(base,.735*i,-.284,.354,.487,.468,.61,'linen',.048,.021)
        box(face,.735*i,0,.362,.338,.43,.039,'shell',.042)
        vents(face,.735*i,-.041,.392,.212,7)
        box(face,.735*i,.142,.391,.177,.038,.025,'orange')
    for k in range(3):
        y=-.143+k*.144
        box(face,0,y,.037,1.02,.13,.029,'slate',.019)
        box(face,0,y,.052,.35,.046,.014,'rubber')
    for n in range(2):
        box(base,0,0,.706+n*.045,1.985,1.165,.062,'iron' if not n else 'shell',.071,.012)
    box(base,0,0,.791,1.946,1.121,.026,'blue',.064,.007)
    box(base,0,-.54,.803,.893,.037,.021,'rubber',.012)
    for i in [-1,1]:
        box(base,.904*i,-.49,.81,.049,.073,.014,'orange')
        bar(base.p(.787*i,.421,.791),base.p(.787*i,.235,1.229),.06,.062,'iron')
    # Carried just above the work surface, leaving the glass clear overhead.
    scr=Basis((x,2.726,1.119),X,(0,sin(.24),cos(.24)))
    box(scr,0,0,-.044,1.884,.642,.114,'linen',.065,.019)
    box(scr,0,0,.009,1.852,.608,.049,'graphite',.052,.01)
    box(scr,0,0,.031,1.724,.561,.012,'rubber',.023)
    box(scr,0,0,.037,1.688,.534,.008,'smoke',.007)
    for i in [-1,1]:
        box(scr,.891*i,.18,.039,.031,.113,.018,'orange',.009)
        for j in range(3):box(scr,.891*i,.037-j*.055,.039,.033,.035,.017,'slate',.007)
        scr.stud(.891*i,-.219,.035,.013,hero=True)
    # Individual keycaps, detented gain controls and a protected master switch.
    # Raised wrist rest meets the crew's shared Seated animation.
    k=TOP.at(x,2.178,.895)
    box(k,0,0,-.056,.883,.309,.096,'graphite',.043)
    box(k,0,0,-.012,.915,.336,.028,'iron',.035)
    box(k,0,0,.011,.947,.363,.026,'slate',.034)
    box(k,-.057,.025,.022,.676,.241,.013,'ink',.013)
    for j in range(4):
        for i in range(13):
            y=.107-.052*j
            xx=-.347+.047*i+.006*j
            if j==3 and 3<=i<10:
                if i==3:box(k,xx+.141,y,.033,.32,.041,.016,'linen',.006,.003)
                continue
            box(k,xx,y,.033,.041,.041,.018,'orange' if i==12 else ('shell' if j else 'shadow'),.006,.003)
    for i in range(4):switch(k,.353+i%2*.06,.094-i//2*.073,.034,['mint','saffron','white','orange'][i])
    knob(k,.376,-.088,.046)
    box(k,-.07,-.139,.033,.546,.042,.017,'grip')
    badge(k,'LIFE SUPPORT' if side<0 else 'POWER BUS',-.07,-.139,.042,.019)
    tray=TOP.at(x,1.999,.805)
    if side<0:
        travel_mug(tray,-.683,.21,'orange',.57)
        travel_mug(tray,-.843,.31,'linen',2.78)
        ctrl=tray.at(.655,.216,.008)
        box(ctrl,0,0,.015,.283,.274,.032,'graphite')
        for i in [-1,1]:
            knob(ctrl,.063*i,.061,.037)
            switch(ctrl,.063*i,-.044,.031,'orange' if i<0 else 'mint')
        badge(ctrl,'MIX',0,-.099,.033,.019)
    else:
        survey(tray)
        # A handheld optical rangefinder, caps on and strapped to a charger.
        bino=tray.at(-.694,.218,.006,.16)
        box(bino,0,0,.016,.253,.277,.035,'rubber',.042)
        for i in [-1,1]:
            front=Basis(bino.p(i*.059,0,.099),bino.u,Z)
            front.radial((0,0,0),[(.06,-.125),(.059,-.075),(.043,.011),(.039,.091)],'iron',20)
            front.rim((0,0,-.089),.063,.051,.047,'orange',20)
            front.disc((0,0,.096),.043,.023,'rubber',20)
        box(bino,0,0,.101,.184,.085,.086,'slate')
        box(bino,0,0,.147,.169,.024,.019,'grip')
    chair(x)
part('Dais')
for side in [-1,1]:desk(side)
# Full-width observation bay. Tension ribs sit outside the two operators'
# sightlines. The nested blind is parked above the clear glass.
part('BayWindow')
inside=wall('y',-1)
inside.frame((0,2,0),(8.,4.,.186),(7.39,2.514),'slate',.048,.28,.014,6)
box(inside,0,2,0,7.51,2.63,.044,'pane',.27,.005)
for s in [-1,1]:
    f=wall('y',s,.078)
    f.frame((0,2,.02),(7.96,3.226,.08),(7.362,2.472),'shell',.157,.29,.018,6)
    f.frame((0,2,.048),(7.521,2.651,.048),(7.32,2.422),'rubber',.339,.268,.009,6)
    for j in [-1,1]:
        box(f,j*2.405,2,.025,.098,2.54,.161,'iron')
        box(f,j*2.405,2,.104,.044,2.464,.027,'linen')
        box(f,j*3.863,2,.066,.233,3.97,.148,'linen',.037)
        box(f,j*3.863,2,.14,.105,3.68,.013,'iron')
        for y in [1.,3.]:
            box(f,j*2.405,y,.123,.109,.305,.031,'graphite')
            box(f,j*2.405,y,.142,.06,.092,.02,'orange')
            box(f,j*3.859,y,.152,.126,.262,.037,'graphite')
            f.stud(j*3.859,y,.177,.032,hero=True)
    for j in [-1,1]:
        box(f,0,2+j*1.795,.046,7.528,.358,.112,'shell',.043)
        for x in [-2.48,0.,2.48]:
            box(f,x,2+j*1.795,.117,2.373,.189,.039,'blue',.034)
            f.studs(x,2+j*1.795,.139,2.223,.103,.013)
            for side in [-1,1]:
                box(f,x+.77*side,2+j*1.795,.138,.488,.048,.021,'orange')
            if x==0.:badge(f,'HORIZON',0,2+j*1.795,.141,.077)
for i in range(5):
    box(inside,0,3.319+i*.058,.152,7.39,.047,.093,'shadow' if i else 'graphite',.015)
for i in range(7):
    x=(i-3)*1.123
    rod((x,-.129,.599),(x,-.227,.599),.025,'iron',12)
    box(inside,x,.599,.131,.121,.104,.038,'blue',.019)
rod((-3.424,-.227,.599),(3.424,-.227,.599),.026,'bright',16)
for i in range(6):
    x=(i-2.5)*1.123
    rod((x-.406,-.227,.599),(x+.406,-.227,.599),.036,'grip',16)
# Ceiling return air trunk and task lights shared with the living module.
part('Canopy')
roof=Basis((0,0,3.704),X,-Y)
box(roof,0,0,.042,1.214,6.62,.119,'graphite',.19,.012)
for i in [-1,1]:
    box(roof,.501*i,0,.104,.19,6.48,.061,'shell',.072)
    for j in [-1,0,1]:
        box(roof,.501*i,2.104*j,.139,.07,1.822,.031,'soft',.029)
        box(roof,.303*i,2.104*j,.113,.083,2.059,.064,'iron',.018)
        box(roof,.303*i,2.104*j+.914,.155,.073,.216,.027,'orange')
for i in range(-3,4):
    box(roof,0,i*.854,.112,.445,.805,.058,'linen',.042)
    vents(roof,0,i*.854,.146,.25,9)
# Above the rear collar, where it cannot claim a player's furnishing slot.
for role,copy in [('CabinTag','HABITAT'),('WatchTag','OBSERVATION')]:
    part(role)
    rim=Basis((0,-3.688,2.917),-X,Z)
    box(rim,0,0,0,2.307,.488,.074,'iron',.062)
    box(rim,0,0,.042,2.213,.41,.041,'blue',.053)
    box(rim,-.852,0,.068,.376,.374,.027,'orange',.027)
    crest(rim,-.852,0,.084,.231,'white')
    badge(rim,copy,.181,.036,.069,.128)
    badge(rim,'PRESSURE MODULE',.181,-.104,.069,.045,'mint')
    rim.studs(0,0,.066,2.122,.32,.014)
    for i in [-1,1]:
        rod(rim.p(1.194*i,-.199,.019),rim.p(1.194*i,.2,.019),.026,'orange')
# Retractable straps and personal supply satchels on overhead rails.
part('CabinStores')
for side in [-1,1]:
    g=Basis((3.638*side,0,3.374),-Y*side,Z)
    box(g,0,0,0,3.012,.397,.193,'slate',.044)
    for j in [-1,0,1]:
        q=g.at(.966*j,0,.129)
        box(q,0,0,0,.922,.38,.235,['quilt','indigo','pale'][j+1],.106,.042)
        for i in [-1,1]:
            box(q,.262*i,0,.06,.063,.397,.171,'grip',.029)
            box(q,.262*i,-.025,.148,.081,.057,.019,'bright')
            box(q,.262*i,-.025,.16,.065,.042,.019,'orange')
        box(q,0,.005,.12,.307,.084,.014,'sheet')
        badge(q,['LINEN','SPARES','FILTERS'][j+1],0,.005,.129,.037,'ink')
mesh_list=art.finish(coll)
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'control.blend'),compress=True)
for ob in mesh_list:ob.modifiers.new('Cap faces','TRIANGULATE').min_vertices=5
path=OUT/'control.glb'
with tempfile.TemporaryDirectory(prefix='lf-control-') as tmp:
    stage=Path(tmp)/path.name
    bpy.ops.export_scene.gltf(filepath=str(stage),export_format='GLB',export_tangents=True,export_normals=True,export_texcoords=True,
        export_yup=True,export_apply=True,export_materials='EXPORT',export_animations=False,export_lights=False,export_cameras=False,check_existing=False)
    content=stage.read_bytes()
    size=struct.unpack_from('<I',content,12)[0]
    h=json.loads(content[20:20+size])
    data=content[28+size:]
    triangles={}
    for m in h['meshes']:
        triangles[m['name']]=sum(h['accessors'][p['indices']]['count']//3 for p in m['primitives'])
        assert all({'TEXCOORD_0','TANGENT','NORMAL'}<=p['attributes'].keys() for p in m['primitives'])
    # Share the existing identical finish maps. Keep the scene self-contained
    # if the workshop has regenerated its maps with a newer Blender version.
    skip={}
    for page in h['images']:
        ref=ROOT/'assets'/'frontier_hab'/('kit_'+page['name']+'.png')
        if not ref.is_file(): continue
        v=h['bufferViews'][page['bufferView']]
        start=v.get('byteOffset',0)
        if data[start:start+v['byteLength']]==ref.read_bytes():
            skip[page.pop('bufferView')]=1
            page['uri']='../frontier_hab/'+ref.name
    compact=bytearray()
    retained=[]
    remap={}
    for i,view in enumerate(h['bufferViews']):
        if i in skip:continue
        a=view.get('byteOffset',0)
        compact.extend(bytes((-len(compact))%4))
        view['byteOffset']=len(compact)
        remap[i]=len(retained)
        retained.append(view)
        compact.extend(data[a:a+view['byteLength']])
    for a in h['accessors']:a['bufferView']=remap[a['bufferView']]
    for image in h['images']:
        if 'bufferView' in image:image['bufferView']=remap[image['bufferView']]
    h['bufferViews']=retained
    h['buffers'][0]['byteLength']=len(compact)
    page=json.dumps(h,separators=(',',':')).encode()
    page+=b' '*((-len(page))%4)
    compact.extend(bytes((-len(compact))%4))
    path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(page)+len(compact),len(page),b'JSON')+page+struct.pack('<I4s',len(compact),b'BIN\0')+compact)
    meta=dict(blender=bpy.app.version_string,sha256=hashlib.sha256(path.read_bytes()).hexdigest(),triangles=triangles,
            materials=len(h['materials']),maps=[image.get('uri',image['name']) for image in h['images']])
    (OUT/'control.json').write_text(json.dumps(meta,indent=2)+'\n')
