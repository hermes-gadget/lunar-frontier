"""B18 Thumper. A tethered core sampler for the Echo glove. Metres, +Y forward."""
from pathlib import Path
import json,sys,struct,hashlib,tempfile
import bpy
from math import pi,sin,cos,tau
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path[:0]=[str(HERE.parent/'habitat')]
sys.dont_write_bytecode=True
import fabricate as art
from fabricate import part,Basis,TOP,X,Y,Z,V,rod,bar,hose,flex,wall
from hatches import crest
import finish
OUT=ROOT/'assets'/'sampler'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
finish.make()
scene=bpy.context.scene
scene.unit_settings.system='METRIC'
scene['datum']='Palm centre (0,0,0), drill along +Y, piston axis Z=0.104 m'
coll=bpy.data.collections.new('B18 / Survey shop')
scene.collection.children.link(coll)
back=wall('y',-1)
front=wall('y',1)
z=.104
motor=Basis((0,0,z),-X,Z)
def cover(f,p,w,h,t,m='shell',r=.006,b=.001):
    f.plate(p,(w,h,t),m,r,b,4)
def shell(y,w,h,d,m,r=.009):
    cover(back,(0,z,-y),w,h,d,m,r,.002)
def cylinder(y,r,length,m,bevel=.001):
    motor.disc((0,0,y),r,length,m,48,bevel)
def collar(y,r,h,t,m):
    motor.rim((0,0,y),r,h,t,m,48,.0007)
def vents(f,x,y,d,w,count):
    span=.0058*count
    cover(f,(x,y,d),w+.007,span+.007,.004,'rubber',.003)
    for i in range(count):
        cover(f,(x,y-.5*(span-.0058)+.0058*i,d+.0022),w,.003,.0027,'iron',.001,.0006)
# Grasp. Gloved fingers close round a rubberised elliptical handle rather than
# penetrating the boxy battery housing.
part('Carrier')
cover(TOP,(0,0,.003),.031,.041,.158,'rubber',.015,.001)
for i in range(13):
    cover(TOP,(0,0,.0085*i-.05),.033,.043,.003,'grip',.016,.0007)
cover(TOP,(0,0,-.078),.058,.082,.022,'graphite',.011,.003)
cover(TOP,(0,0,-.089),.067,.086,.023,'orange',.013,.003)
cover(TOP,(0,0,-.108),.068,.085,.019,'slate',.009,.002)
for x in (-1,1):
    cover(TOP,(.03*x,0,-.108),.008,.069,.018,'rubber')
    rod((x*.019,-.024,-.07),(x*.019,-.024,.052),.004,'iron',12)
cover(TOP,(0,0,.069),.068,.112,.032,'graphite',.019,.003)
cover(TOP,(0,.047,.041),.022,.024,.051,'saffron',.008,.002)
# Cartridge cradle and ejection handles.
shell(-.001,.101,.097,.158,'graphite',.022)
shell(.019,.111,.103,.119,'shell',.022)
shell(-.047,.115,.109,.017,'orange',.022)
shell(-.066,.107,.102,.028,'slate',.021)
shell(-.076,.101,.092,.017,'shell',.018)
shell(.081,.098,.103,.018,'blue',.014)
for side in (-1,1):
    f=wall('x',side,.0555,up=z)
    cover(f,(.014*side,.001,.0008),.089,.061,.005,'linen',.009,.0016)
    cover(f,(.015*side,.007,.0032),.079,.031,.003,'blue',.004)
    f.label('THUMPER',.015*side,.011,.0052,.008,'white',weight=.155)
    f.label('B 18',.015*side,.001,.0052,.005,'aqua')
    f.studs(.014*side,.001,.004,.078,.05,.0024,hero=True)
    for j in range(7):
        cover(f,(.015*side+.0075*(j-3),-.017,.0039),.004,.009,.003,'iron',.001)
    for level in (-1,1):
        a=(side*.047,-.074,z+level*.038)
        b=(side*.047,.064,z+level*.038)
        rod(a,b,.0053,'iron')
        for y in (-.06,-.03,.058):
            motor.disc((side*.047,level*.038,y),.0076,.01,'titanium',20,.001)
        back.stud(side*.038,z+level*.031,.085,.0034,hero=True)
# A real mechanical fuel gauge and depth pointer on the rear face.
cover(back,(0,z,.085),.078,.062,.012,'rubber',.01,.0015)
cover(back,(0,z,.092),.071,.056,.006,'blue',.009)
back.rim((-.012,z,.096),.025,.021,.006,'bright',56)
back.disc((-.012,z,.098),.021,.002,'smoke',56)
for i in range(17):
    a=-pi*.28+i*1.56*pi/16
    colour='orange' if i<4 else ('aqua' if i%4==0 else 'white')
    r=.014 if i%4==0 else .0165
    back.line((-.012+r*cos(a),z+r*sin(a)),(-.012+.019*cos(a),z+.019*sin(a)),.0995,.0012,colour)
back.label('B18',-.012,z-.008,.0995,.0054,'white')
for i in range(6):
    cover(back,(.023,z-.018+i*.0062,.095),.015,.0038,.003,'aqua' if i<4 else 'dim',.001,.0004)
back.label('CELL',.023,z+.02,.096,.004,'white')
part('Pointer',(-.012,-.1,z))
back.line((-.014,z),(-.012,z+.015),.1005,.0019,'gold')
back.disc((-.012,z,.1007),.0027,.0018,'brass',18)
part('Carrier')
# Indexed cassette latch, polished striking rails and braided return.
cap=TOP.at(0,.016,.158)
cover(cap,(0,0,0),.065,.101,.01,'slate',.009)
cover(cap,(0,0,.005),.049,.077,.008,'orange',.009)
for i in range(6):cover(cap,(0,.005*(i-2.5),.009),.039,.0026,.003,'canvas',.001,.0003)
cap.label('CORE',0,-.026,.010,.008,'white')
crest(cap,0,.026,.01,.011,'white')
for x in [-.044,.044]:
    cover(cap,(x*.7,-.068,-.006),.014,.029,.009,'iron')
    cap.stud(x*.7,-.063,-.001,.0037,hero=True)
cylinder(.104,.046,.041,'iron')
for i in range(5):collar(.092+i*.006,.049,.044,.003,'slate')
cylinder(.141,.037,.092,'rubber')
for i in range(12):collar(.13+i*.0042,.039,.033,.0028,'grip')
for side in (-1,1):
    for dy in (-.017,.017):
        rod((.049*side,.082,z+dy),(.049*side,.215,z+dy),.004,'bright')
        for y in [.092,.189]:motor.disc((.049*side,dy,y),.0075,.018,'iron',18)
    # Recessed white work-light and separate ceramic strike guard.
    motor.disc((side*.038,-.039,.086),.014,.03,'orange',32)
    motor.rim((side*.038,-.039,.102),.013,.009,.004,'rubber',32)
    motor.disc((side*.038,-.039,.104),.009,.003,'task',24)
    hose([(side*.027,.071,.052),(side*.027,.087,.042),(side*.038,.11,.046),(side*.043,.148,.058),(side*.038,.181,.07)],.004,'brass',10)
    q=wall('x',side,.059)
    cover(q,(.134*side,z,.0),.084,.032,.009,'shell',.006)
    q.stripes(.134*side,z,.005,.056,.015,'graphite',6,.62)
    q.studs(.134*side,z,.006,.073,.018,.002,hero=True)
# Sliding orange sleeve travels on two rods; chuck and teeth have their own pivots.
part('Percussion',(0,.184,z))
cylinder(.184,.045,.034,'orange')
collar(.18,.048,.043,.014,'saffron')
collar(.196,.047,.038,.004,'graphite')
for i in range(12):
    a=i*tau/12
    b=Basis((.046*cos(a),.189,z+.046*sin(a)),Y,V((-sin(a),0,cos(a))))
    cover(b,(0,0,0),.005,.012,.003,'slate',.001,.0003)
for s in (-1.,1.):
    cover(back,(s*.049,z,-.182),.016,.053,.017,'shell',.008)
    back.stud(s*.049,z,-.172,.003,hero=True)
part('Chuck',(0,.2,z))
collar(.207,.038,.014,.037,'iron')
collar(.223,.036,.016,.011,'graphite')
collar(.237,.027,.014,.019,'titanium')
collar(.246,.028,.015,.006,'orange')
for i in range(14):
    a=tau*i/14.
    b=Basis((.037*cos(a),.206,z+.037*sin(a)),Y,V((-sin(a),0,cos(a))))
    cover(b,(0,0,0),.024,.008,.004,'brass' if i%5==0 else 'bright',.002,.0007)
# Retrievable corer, with ceramic wear tips and a tungsten cutting helix.
part('Core',(0,.238,z))
cylinder(.28,.013,.104,'slate')
collar(.252,.019,.011,.014,'orange')
collar(.331,.017,.01,.019,'iron')
collar(.345,.018,.01,.011,'bright')
for i in range(3):
    path=[]
    for step in range(30):
        a=tau*(i/3+step/22)
        path.append((.013*cos(a),.26+.0023*step,z+.013*sin(a)))
    hose(path,.003,'brass',7)
    a=i*tau/3.
    rod((.013*cos(a),.345,z+.013*sin(a)),(.013*cos(a+.3),.363,z+.013*sin(a+.3)),.004,'bright',8)
# Faceted basalt chips at the contact point, converted to a shared MultiMesh.
part('Spall')
TOP.radial((0,0,0),[(.37,-.46),(.85,-.08),(.61,.24),(.21,.52)],'slate',5,True,False)
mesh_list=art.finish(coll)
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'sampler.blend'),compress=True)
for ob in mesh_list:ob.modifiers.new('Cap faces','TRIANGULATE').min_vertices=5
path=OUT/'sampler.glb'
with tempfile.TemporaryDirectory(prefix='lf-sampler-') as tmp:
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
    (OUT/'sampler.json').write_text(json.dumps(meta,indent=2)+'\n')
