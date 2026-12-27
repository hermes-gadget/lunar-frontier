"""Original two-stop lift, in metres. +Y forward, Z up. Console faces -Y."""
from pathlib import Path
import bpy,sys,struct,tempfile,json,hashlib
from math import sin,cos,tau,pi
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
OUT=ROOT/'assets'/'lift'
sys.path.insert(0,str(HERE.parent/'habitat'))
sys.dont_write_bytecode=True
import fabricate as art
import finish
from fabricate import Basis,TOP,X,Y,Z,V,rod,bar,hose,part,wall
from hatches import crest
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
finish.make()
scene=bpy.context.scene
scene.unit_settings.system='METRIC'
scene['datum']='Pressure car centre on floor. Panel origin at backplate centre.'
coll=bpy.data.collections.new('Artemis / Two-stop lift')
scene.collection.children.link(coll)

def block(f,x,y,z,w,h,d,m,r=.016):
    f.plate((x,y,z),(w,h,d),m,r,min(.004,d*.27),3)
def word(f,x,y,z,text,h,col='white'):
    f.label(text,x,y,z,h,col,weight=.127)

# The same glove-sized actuator and protected instrument are installed
# at each landing and on the inner rails. The ink field updates in game.
part('LiftPad')
f=wall('y',-1)
block(f,0,0,-.014,.441,.725,.164,'graphite',.048)
block(f,0,0,.057,.45,.72,.065,'orange',.057)
block(f,0,0,.087,.416,.681,.033,'shell',.046)
block(f,0,.219,.107,.377,.156,.021,'blue',.018)
word(f,.037,.215,.119,'LIFT',.076)
crest(f,-.118,.218,.12,.081,'white')
block(f,0,.047,.104,.383,.144,.032,'rubber',.019)
block(f,0,.047,.121,.353,.123,.006,'smoke',.009)
f.disc((0,-.162,.115),.126,.026,'graphite',40,.004)
f.rim((0,-.162,.123),.122,.093,.044,'iron',40,.004)
f.disc((0,-.162,.139),.089,.04,'orange',40,.005)
f.disc((0,-.162,.159),.078,.008,'saffron',40,.001)
for s in (-1,1):
    for i in (-1,1):
        f.line((.043*i,-.162+s*.013),(0,-.162+s*.048),.165,.012,'ink')
    block(f,s*.154,-.167,.113,.028,.187,.024,'graphite',.012)
    for j in range(5):block(f,s*.154,-.227+.031*j,.126,.017,.013,.008,'bright',.003)
f.studs(0,0,.107,.352,.615,.012,hero=True)
# Rails stay outside the doors. The closed return loop, pulleys and
# counter-guides sit above the pressure glazing's structural sill.
part('LiftGuide')
for sign in (-1,1):
    for edge in (-1,1):
        x=sign*1.584
        y=edge*1.33
        block(TOP,x,y,3.817,.145,.157,7.628,'graphite')
        block(TOP,x-.04*sign,y,3.82,.146,.107,7.616,'iron')
        rod((x-.12*sign,y,.019),(x-.12*sign,y,7.57),.022,'bright',12)
        rod((x,y+.102,0),(x,y+.102,7.571),.017,'brass',10)
        for z in [.093,3.833,7.51]:
            block(TOP,x+.084*sign,y,z,.26,.259,.154,'blue',.028)
            block(TOP,x+.061*sign,y,z,.269,.273,.067,'orange',.028)
        g=Basis((x-.12*sign,y,7.386),sign*Y,Z)
        g.disc((0,0,0),.168,.12,'iron',28,.01)
        g.rim((0,0,-.062),.165,.128,.023,'saffron',28)
        g.disc((0,0,-.076),.059,.046,'graphite',20)
        g.disc((0,0,-.102),.031,.019,'bright',6)
# Counter-moving platform railings. Lift desk wiring stays out of the
# open centre and the existing 1.88 m clear hatch width.
part('LiftCar')
for sign in [-1,1]:
    x=sign*1.516
    block(TOP,x,0,.067,.182,2.765,.134,'blue')
    block(TOP,x,0,.136,.102,2.713,.025,'orange')
    for edge in [-1,1]:
        y=edge*1.327
        for z in [.215,.981]:
            block(TOP,x+.03*sign,y,z,.294,.299,.21,'slate',.037)
            block(TOP,x-.065*sign,y,z,.191,.31,.075,'saffron')
        g=Basis((x-.139*sign,y,.561),-sign*Y,Z)
        block(g,0,.037,0,.269,.531,.096,'shell',.042)
        g.studs(0,.037,.056,.204,.452,.011)
        block(g,0,.037,.056,.13,.357,.017,'grip')
        g.stripes(0,.04,.068,.131,.286,'orange',4,.62)
    for z in [.55,1.01]:
        rod((x,-1.308,z),(x,1.308,z),.038,'bright',16)
        for edge in [-1,1]:
            rod((x,edge*.384,z),(x,edge*1.018,z),.046,'grip',16)
    for y in [-.159,.159]:
        rod((x,y,.117),(x,y,1.545),.047,'iron',14)
    g=Basis((x,0,1.421),-sign*Y,Z)
    block(g,0,-.142,-.004,.50,1.014,.119,'blue',.079)
    block(g,0,-.474,-.066,.463,.167,.034,'orange',.042)
    hose([g.p(-.122,-.39,.051),g.p(-.136,-.498,.143),g.p(-.174,-.644,.145),
          g.p(-.158,-.927,.112),g.p(-.139,-1.249,.044)],.017,'brass',10)
    for y in [-1.,1.]:
        block(TOP,sign*.93,y*.799,.008,.05,1.296,.005,'saffron')
    for side in (-1,1):
        block(TOP,side*.514,sign*1.534,.008,.895,.126,.005,'ink')
        TOP.stripes(side*.514,sign*1.534,.011,.84,.106,'saffron',9,.65)
# Brushed entry placards are visible above a closed door from each floor.
for level in [1,2]:
    part('LiftMark'+str(level))
    block(f,0,0,-.022,1.65,.385,.137,'iron',.052)
    block(f,0,0,.049,1.609,.36,.041,'blue',.041)
    block(f,.525,0,.074,.453,.284,.022,'orange',.029)
    word(f,-.195,.006,.071,'LIFT',.184)
    word(f,.525,.004,.087,'0'+str(level),.156)
    f.studs(0,0,.074,1.525,.275,.012)
mesh_list=art.finish(coll)
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'lift.blend'),compress=True)
for ob in mesh_list:ob.modifiers.new('Cap faces','TRIANGULATE').min_vertices=5
path=OUT/'lift.glb'
with tempfile.TemporaryDirectory(prefix='lf-lift-') as tmp:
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
    (OUT/'lift.json').write_text(json.dumps(meta,indent=2)+'\n')
