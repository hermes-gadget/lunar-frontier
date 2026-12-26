"""Shared fixtures, illustrations and mount conventions for remote power."""
import plantkit
from plantkit import *

SOURCE=Path(__file__).resolve().parent
RUNTIME=SOURCE.parents[1]/'assets/power'
SCRATCH=Path('/tmp/lf-art/power')
SIZES={'cell':(5.,4.),'fission':(12.,12.),'pylon':(4.,4.)}
SIDES=(-1,1)
def surfaces():
    plantkit.palette()
    plate=materials['stencil'][0]
    old=images['stencil']
    n=next(n for n in plate.node_tree.nodes if n.type=='TEX_IMAGE')
    n.image=images['stencil']=bpy.data.images.load(str(SOURCE/'maps/power_plates.png'))
    LABELS.clear()
    LABELS.update(json.loads((SOURCE/'maps/power_plates.json').read_text()))
    bpy.data.images.remove(old)
    for name in ('membrane_grain','membrane_n'):
        images[name]=bpy.data.images.load(str(SOURCE/'maps'/f'{name}.png'))
    images['membrane_n'].colorspace_settings.name='Non-Color'
    mat('pale','c3d0ce',.392,.363,'membrane',.961,normal=.93)
    mat('pearl','f2f1e9',.294,.366,'membrane',.961,normal=.74)
    mat('ivoryGlaze','f0efe3',.116,.211)
    mat('grid','183343',.68,.35)
    mat('edge','9ba5a3',.577,.38)
    mat('tab','ef7629',.479,.318)
    mat('bridge','b6693d',.911,.31)
    mat('conduct','efbc79',.81,.284)
    mat('active','ffd49a',.12,.29,strength=2.22)
    mat('heat','ff8b45',.09,.244,strength=3.82)
    for name,(m,_) in materials.items():
        if not m.name.startswith('LF_'): m.name='LF_Power_'+name

def actuator(key,p,axis,angle,caption):
    # All components ship in their active pose. Positive slider t folds or
    # disconnects them. Encode the actual rotation in the Godot frame.
    scale=1. if axis!='Y' else -1.
    axis_name={'X':'x','Y':'z','Z':'y'}[axis]
    b=Module(key,p,motion=caption)
    b.drive={'rotation_axis':axis_name,'published_deg':0.,'end_deg':angle*scale}
    b.axis=axis
    b.travel=radians(angle)
    return b

def indicator(key,p,f,colour='pilot',w=.16,h=.045):
    b=Module(key,p,motion='Visible while this circuit is active.')
    b.box(p,(w,h,.019),colour,min(w,h)*.14,.003,f)
    return b

def control_face(b,q,f,w,h,ink='ivory'):
    b.box(q,(w,h,.121),ink,.082,.012,f)
    b.box(local(q,f,0,0,.063),(w-.067,h-.067,.034),'seal',.066,.006,f)
    b.box(local(q,f,0,0,.081),(w-.094,h-.094,.024),'ink',.058,.004,f)
    sign=q+f[2]*.094
    ringposts(b,sign,f,w-.228,h-.193,.014,True)
    return sign

def switch_box(b,at,key):
    # Straight bearing through the fascia with a separate orange lever.
    x,y,z=at
    p=V(at)
    b.turn(p,Y,[(-.067,.231,'black'),(-.01,.231,'armor'),(.003,.215,'chrome'),
           (.009,.201,'seal'),(.008,.177,'black')],'ink',28)
    for j in range(10):
        angle=(j-9)*radians(77.)/9
        direction=V((sin(angle),0,cos(angle)))
        a=p+direction*.186+Y*.013
        b.shaft(a,a+direction*.018,.0052,'bone' if j%3 else 'tab',6)
    b.turn(p,Y,[(.008,.09,'seal'),(.022,.093,'alloy'),(.028,.078,'ink'),(.046,.077,'armor')],'ink',20)
    sw=actuator(key,p+Y*.049,'Y',-77.,'Rotate about Godot +Z to put the station in standby.')
    c=sw.origin
    sw.turn(c,Y,[(0,.067,'black'),(.018,.078,'orange'),(.041,.069,'ink')],'ink',18)
    sw.box(c+Z*.067+Y*.021,(.069,.186,.041),'orange',.012,.004,FRONT)
    sw.box(c+Z*.114+Y*.043,(.046,.078,.008),'black',.011,.002,FRONT)
    sw.box(c+Z*.138+Y*.048,(.032,.019,.008),'bone',.003,.001,FRONT)
    sw.bolt(c+Y*.043,Y,.033,'chrome',True)
    return sw

def bar(b,p,key,resource,label,segments=8):
    p=V(p)
    f=FRONT
    b.box(p,(.271,.965,.106),'mist',.042,.009,f)
    b.box(p+Y*.056,(.238,.909,.029),'seal',.033,.005,f)
    b.box(p+Y*.074+Z*.351,(.201,.147,.013),resource,.019,.003,f)
    b.tag(label,p+Y*.0815+Z*.354,.161 if resource=='water' else .131,.089,f)
    b.tag('bar',p+Y*.072-Z*.377,.186,.046,f)
    for i in range(segments):
        q=p+Z*((i+.5)*.561/segments-.314)+Y*.078
        b.box(q,(.161,.477/segments,.019),'black',.008,.002,f)
        for s in SIDES:
            b.box(q+X*s*.094,(.019,.014,.009),'edge',.002,.001,f)
        lamp=Module(key+f'{i+1:02}',q+Y*.018,motion=f'{key} gauge. Fill bottom up, band {i+1} of {segments}.')
        lamp.box(lamp.origin,(.141,.357/segments,.014),resource+'Pin',.008,.002,f)
        lamp.band={'resource':resource,'index':i+1,'count':segments}
    ringposts(b,p+Y*.055,f,.169,.861,.011)

def lead(b,a,end,r=.043,accent='orange'):
    a=V(a)
    d=V(end)-a
    for t in (.094,.863):
        b.shaft(a+d*t,a+d*(t+.038),r*1.19,accent,10)
    b.shaft(a,a+d,r,'rubber',12)

def hinges(b,p,axis,r=.063,h=.147):
    b.turn(p,axis,[(-h*.5,r*.673,'seal'),(-h*.405,r,'titanium'),(-h*.316,r,'orange'),
             (h*.192,r,'ivory'),(h*.373,r,'armor'),(h*.479,r*.91,'black'),
             (h*.50,r*.72,'titanium')],'armor',16)
    b.bolt(p+V(axis)*h*.502,axis,r*.38,'chrome',True)

def data_panel(b,key,p):
    """Standard field connectors on a broad, fully supported mounting plate."""
    p=V(p)
    b.box(p,(2.763,.313,.729),'armor',.14,.019)
    b.box(p+Y*.151,(2.696,.624,.056),'ivory',.068,.012,FRONT)
    for s in SIDES:
        q=p+V((s*1.071,.292,-.038))
        b.box(q-Y*.173,(.461,.528,.084),'black',.072,.013,FRONT)
        couple('PowerPort' if s<0 else 'DataPort',q,FRONT,'power' if s<0 else 'data')
    badge(b,p+Y*.18,FRONT,key)
    telltale('StatusLamp',p+Y*.213-Z*.229,FRONT,.416)
    ringposts(b,p+Y*.18,FRONT,2.518,.521,.017)
