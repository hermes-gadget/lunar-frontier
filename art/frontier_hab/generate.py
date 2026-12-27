"""Original modular architecture and fixtures. Metres, Z up, +Y forward."""
from pathlib import Path
import bpy,sys,math,json,struct
here=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path.insert(0,str(here.parent/'habitat'))
import fabricate as rig
from fabricate import Basis,TOP,X,Y,Z,part,wall,rod,bar,flex
from hatches import instrument,crest
import finish
out=here.parents[1]/'assets'/'frontier_hab'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
finish.make()
face=wall('y',1)
def box(x,y,z,w,d,h,m='shell',r=.023,b=.005):
    TOP.plate((x,y,z),(w,d,h),m,r,b,2)
def stripe(f,x,y,z,w,h):
    f.plate((x,y,z),(w,h,.006),'graphite',.005,.001)
    f.stripes(x,y,z+.004,w-.04,h*.9,'saffron',count=max(2,int(w/.2)))
def panel(name,w,window=False):
    part(name)
    f=face
    if window:
        f.frame((0,2,0),(w,4,.176),(w-.55,2.23),'slate',.05,.22,.018,5)
        f.plate((0,2,0),(w-.4,2.4,.04),'pane',.22)
    else:
        f.plate((0,2,0),(w,4,.15),'slate',.045,.015)
    for k in (-1,1):
        side=wall('y',k,.073)
        if window:
            side.frame((0,2,.022),(w-.15,2.72,.07),(w-.51,2.23),'shell',.19,.24,.012,5)
            side.frame((0,2,.05),(w-.43,2.31,.033),(w-.53,2.21),'rubber',.19,.25,.005,5)
            for x in (-.25,.25):
                side.plate((x*w,2,.031),(.05,2.27,.07),'iron')
        else:
            for i in (-1,1):
                for j in (-1,1):
                    side.plate((i*w*.235,2+j*.735,.025),(w*.463,1.44,.087),'linen' if i==j else 'shell',.075,.018)
                    side.studs(i*w*.235,2+j*.735,.072,w*.463-.154,1.28,.014)
            side.plate((0,2,.06),(w*.43,.11,.03),'blue')
        for j in (-1,1):
            side.plate((0,2+j*1.71,.02),(w-.13,.43,.1),'shell',.06,.012)
            side.plate((0,2+j*1.71,.068),(w-.26,.18,.03),'graphite')
            side.plate((j*.27*w,2+j*1.71,.086),(w*.26,.064,.009),'orange')
            side.plate((-.21*j*w,2+j*1.71,.086),(w*.13,.05,.008),'soft')
            side.plate((j*(w*.5-.042),2,.043),(.087,3.92,.16),'iron')
        for x in (-1,1):
            side.studs(0,2+x*1.71,.095,w-.38,.14)
panel('Panel',4)
panel('Glass',4,True)
panel('Lite',2,True)
part('Deck')
box(0,0,-.155,4,4,.165,'slate',.02,.014)
for i in (-1,1):
    for j in (-1,1):
        x,y=i*.923,j*.923
        box(x,y,-.039,1.822,1.822,.078,'iron',.044,.01)
        TOP.frame((x,y,-.003),(1.748,1.748,.009),(1.714,1.714),'graphite',.034,.022,.002)
        TOP.studs(x,y,.002,1.63,1.63,.016)
        for s in (-1,1):
            box(x+s*.65,y,.0005,.014,1.59,.004,'bright',.001,.0004)
            box(x,y+s*.72,.0004,.2,.036,.004,'rubber',.01,.001)
        box(i*1.909,y,-.034,.132,1.83,.065,'graphite')
        box(i*1.909,y,-.001,.051,1.12,.002,'orange',.001,.0004)
        box(x,j*1.909,-.034,1.83,.132,.065,'graphite')
        stripe(TOP,x,j*1.909,-.001,.94,.11)
    box(i*.94,0,-.244,1.811,3.895,.02,'linen')
    box(i*1.51,0,-.266,.21,3.28,.049,'slate')
    box(i*1.51,0,-.294,.12,2.98,.01,'soft')
part('Hatch')
for x in (-1,1):
    face.plate((x*1.461,2,0),(1.073,4,.2),'linen',.06,.015)
face.plate((0,3.195,0),(1.93,1.61,.2),'shell')
for k in (-1,1):
    f=wall('y',k,.1)
    for x in (-1,1):
        f.plate((x*1.03,1.255,.018),(.174,2.51,.09),'iron')
        f.plate((x*1.03,.64,.067),(.083,.94,.014),'orange')
        f.plate((x*1.03,2.09,.067),(.077,.66,.014),'green')
        f.plate((x*1.549,2,.013),(.73,3.75,.06),'shell',.11,.014)
        f.studs(x*1.549,2,.048,.574,3.54)
        f.handhold(x*1.35,1.05,.059,.06,.52,.017,vertical=True)
        f.plate((x*1.56,3.35,.053),(.37,.56,.032),'slate')
        for i in range(5):
            f.plate((x*1.56,3.17+i*.093,.071),(.305,.039,.023),'iron')
    f.plate((0,2.515,.01),(2.17,.23,.07),'graphite')
    f.plate((0,2.515,.045),(1.92,.086,.021),'task')
    f.plate((0,3.02,.018),(1.61,.37,.055),'blue')
    f.label('SEAL 04',0,3.02,.048,.148,'white')
    crest(f,-.636,3.02,.049,.207,'orange')
    instrument(f,-1.53,1.68,.049,1)
part('Leaf')
face.plate((0,1.165,0),(.94,2.33,.118),'shell',.048,.01)
for k in (-1,1):
    f=wall('y',k,.059)
    f.plate((0,1.17,.012),(.805,2.155,.044),'slate',.05)
    for i in range(4):
        f.plate((0,.383+i*.52,.032),(.745,.475,.038),'linen',.043)
    f.plate((0,1.16,.064),(.84,.148,.04),'orange')
    stripe(f,0,.24,.054,.63,.13)
part('Jack')
for z,w,h,m in [(.06,.72,.12,'iron'),(.17,.51,.15,'orange'),(.78,.34,1.16,'graphite'),(1.48,.43,.22,'iron'),(2.39,.26,1.55,'bright'),(3.32,.44,.36,'slate'),(3.735,.57,.47,'orange')]:
    TOP.disc((0,0,z),w*.5,h,m,16,.015)
for x in (-1,1):
    for y in (-1,1):
        rod((x*.154,y*.154,.14),(x*.154,y*.154,3.78),.022,'iron')
part('Rail')
for x in (-1.9,0,1.9):
    box(x,0,.047,.15,.19,.095,'slate')
    box(x,0,.56,.066,.058,1.032,'orange')
for h,r in [(.5,.019),(1.077,.037)]:
    rod((-2,0,h),(2,0,h),r,'orange')
box(0,0,.157,4,.09,.16,'slate')
part('Truss')
for y in (-.158,.158):
    for z in (-.055,-.445):box(0,y,z,8,.104,.1,'iron')
    for i in range(16):
        a,b=(-.405,-.08) if i%2 else (-.08,-.405)
        bar((i*.5-4,y,a),(i*.5-3.5,y,b),.047,.066,'shell')
for x in (-3.87,3.87):box(x,0,-.25,.24,.47,.48,'orange')
part('Step')
box(0,0,-.056,3.9,.49,.112,'slate')
box(0,-.201,.002,3.855,.052,.01,'saffron')
for i in range(4):box(0,-.1+i*.081,.001,3.855,.02,.009,'iron')
part('Shutter')
face.plate((0,.199,0),(6,.397,.137),'slate')
for k in (-1,1):
    f=wall('y',k,.07)
    f.plate((0,.198,0),(5.913,.309,.032),'shell')
    f.plate((0,.195,.021),(5.34,.042,.019),'iron')
part('Transfer')
for x in (-1,1):
    face.disc((x*.565,1.18,.141),.43,.18,'graphite')
    face.rim((x*.565,1.18,.25),.39,.28,.12,'brass')
    face.disc((x*.565,1.18,.321),.257,.03,'slate')
    face.plate((x*.565,1.18,.353),(.33,.074,.045),'orange')
    face.label('FEED',x*.565,1.8,.164,.12,'blue')
def monitor(f,w=1):
    f.plate((0,0,0),(w,.475,.1),'graphite',.044)
    f.plate((0,0,.052),(w-.064,.415,.009),'smoke')
    f.plate((-.28*w,.112,.061),(w*.31,.033,.006),'aqua')
    for j in range(4):
        f.plate((-.28*w,.05-j*.044,.061),(w*(.262-j*.035),.012,.004),'dim')
    for i in range(12):
        h=.155+.08*math.sin(i*.55)
        f.plate(((.028+.035*i)*w,h*.5-.15,.061),(.019*w,h,.005),'green')
for key,w,d,h in [('Bench',2,.8,.92),('Mess',2,1.04,.82),('Cot',2.19,.884,.54),('Chair',.62,.65,.47),('Sofa',1.94,.95,.43)]:
    part(key)
    for i in (-1,1):
        for j in (-1,1):
            box(i*(w*.5-.084),j*(d*.5-.08),h*.5,.061,.065,h,'slate')
            box(i*(w*.5-.084),j*(d*.5-.08),.061,.098,.103,.12,'orange')
    box(0,0,h-.076,w,d,.114,'blue',.055,.017)
    box(0,0,h-.011,w-.024,d-.019,.047,'linen',.057,.015)
    if key=='Bench':
        box(-.665,0,.413,.54,.658,.796,'graphite')
        for i in range(4):
            box(-.665,.338,.137+.186*i,.513,.079,.161,'shell')
            box(-.665,.386,.18+.186*i,.33,.026,.027,'iron')
        box(.476,-.252,1.12,.1,.068,.452,'slate')
        monitor(Basis((.453,-.212,1.31),-X,Z),.93)
        box(.49,.2,.941,.577,.196,.053,'graphite')
        for i in range(5):box(.49,.153+i*.028,.973,.537,.014,.014,'slate')
    if key=='Mess':
        for i in (-1,1):
            box(0,i*.649,.411,1.8,.235,.123,'slate')
            box(0,i*.649,.495,1.785,.228,.069,'indigo')
            for j in (-1,1):box(j*.75,i*.649,.25,.06,.077,.48,'iron')
            box(i*.45,0,.85,.5,.358,.036,'iron')
            TOP.disc((i*.45,0,.91),.127,.112,'linen')
    if key=='Cot':
        box(0,0,.651,2.133,.871,.211,'pale',.144,.085)
        box(-.311,0,.778,1.541,.852,.126,'indigo',.076,.051)
        box(.809,0,.793,.459,.782,.19,'sheet',.106,.068)
        box(.333,0,.844,.083,.84,.015,'orange')
    if key in ('Chair','Sofa'):
        box(0,0,h+.071,w-.045,d-.024,.144,'indigo',.115,.061)
        box(0,-d*.46,h+.267,w,.14,.542,'indigo',.055,.039)
        box(0,-d*.45,h+.449,w*.73,.188,.136,'orange',.091,.043)
part('Scope')
box(-.63,0,1.043,.403,.53,.225,'iron')
box(-.81,-.142,1.283,.073,.15,.585,'shell')
box(-.644,-.103,1.544,.465,.185,.144,'slate')
TOP.disc((-.584,-.103,1.39),.113,.243,'iron')
TOP.disc((-.584,-.103,1.271),.103,.01,'task')
for i in range(4):
    TOP.disc((-.805+i*.105,.18,1.206),.044,.277,'pane',16)
    TOP.disc((-.805+i*.105,.18,1.346),.044,.034,'orange',16)
part('Medic')
box(-.916,-.369,.88,.084,.074,1.216,'iron')
monitor(Basis((-.827,-.325,1.369),-X,Z),.53)
box(-.833,0,.866,.2,.778,.04,'orange')
part('Machine')
box(0,0,1.117,1.943,.944,2.21,'graphite',.121,.031)
for side in (-1,1):
    f=wall('y',side,.477)
    for i in (-1,1):
        f.plate((i*.456,1.2,.016),(.843,1.976,.094),'linen',.074,.018)
        f.studs(i*.456,1.2,.066,.721,1.836,.014)
    instrument(f,-.51,1.522,.059,2)
    f.label('O2',.395,1.893,.067,.216,'blue')
    f.plate((.414,.944,.071),(.533,1.063,.079),'graphite')
    for i in range(13):f.plate((.414,.505+.071*i,.108),(.48,.03,.033),'iron')
    for i in (-1,1):f.handhold(i*.132,.781,.084,.1,.79,.021,vertical=True)
part('Tank')
TOP.radial((0,0,1),[(.18,-.973),(.36,-.885),(.437,-.69),(.437,.69),(.36,.86),(.159,.948)],'shell')
for z in [.271,1.72]:TOP.rim((0,0,z),.47,.383,.175,'orange')
TOP.disc((0,0,1.954),.21,.107,'iron')
part('Lamp')
TOP.disc((0,0,.027),.196,.054,'slate')
rod((0,0,.031),(0,0,1.422),.031,'brass')
TOP.radial((0,0,1.391),[(.21,-.066),(.209,-.034),(.068,.185),(.04,.204)],'brass')
TOP.disc((0,0,1.311),.163,.04,'soft')
part('Planter')
TOP.radial((0,0,.121),[(.177,-.115),(.241,.169),(.237,.199)],'linen')
TOP.disc((0,0,.325),.21,.033,'twig')
for i in range(15):
    a=i*math.pi*2/15
    u=X*math.cos(a)+Y*math.sin(a)
    v=X*math.sin(a)-Y*math.cos(a)
    r=.177+.06*math.cos(i*2)
    end=Z*(.63+.17*math.sin(i*4))+u*r
    rod((0,0,.316),end,.006,'twig',8)
    f=Basis(end,v,(u*.7+Z).normalized())
    f.plate((0,0,0),(.106,.266,.012),'leaf' if i%2 else 'sage',.043,.004)
    f.plate((0,0,.006),(.008,.195,.005),'sage',.003,.001)
part('Nursery')
for x in (-.93,.93):
    for y in (-.367,.367):box(x,y,1,.072,.071,2,'iron')
for z in (.107,1.088,1.936):
    box(0,0,z,1.96,.866,.095,'shell')
    box(0,0,z-.071,1.778,.67,.048,'task')
part('Stand')
for x in (-.647,.647):
    box(x,0,.051,.17,.275,.102,'orange')
    box(x,0,.846,.074,.074,1.567,'iron')
face.plate((0,1.222,0),(1.6,.511,.1),'blue',.059)
face.plate((0,1.472,.052),(1.436,.065,.035),'orange')
crest(face,-.647,1.209,.054,.189,'white')
# Keep pivots coincident with their in-game placement datum.
collection=bpy.data.collections.new('Artemis structural library')
bpy.context.scene.collection.children.link(collection)
meshes=rig.finish(collection)
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(here/'kit.blend'),compress=True,check_existing=False)
for obj in meshes:
    obj.modifiers.new('Export end caps','TRIANGULATE').min_vertices=5
path=out/'kit.glb'
bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,export_normals=True,
    export_tangents=True,export_texcoords=True,export_apply=True,export_materials='EXPORT',
    export_animations=False,export_lights=False,export_cameras=False,check_existing=False)
with path.open('rb') as file:
    header=struct.unpack('<4sIII4s',file.read(20))
    data=json.loads(file.read(header[3]))
    def info(m):
        tris=0
        for p in m['primitives']:
            assert {'NORMAL','TANGENT','TEXCOORD_0'}.issubset(p['attributes'])
            tris+=data['accessors'][p['indices']]['count']//3
        return tris
    results={m['name']:info(m) for m in data['meshes']}
    meta=dict(triangles=results,total=sum(results.values()),images=[v['name'] for v in data['images']],bytes=path.stat().st_size)
    (out/'kit.json').write_text(json.dumps(meta,indent=2)+'\n')
    print('Built',len(meshes),'parts,',meta['total'],'triangles')
