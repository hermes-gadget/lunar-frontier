"""Lunar Frontier flight hardware. All coordinates here are Blender metres."""
from fieldkit import *
from plantkit import annulus,flanged
from mathutils.bvhtree import BVHTree

SOURCE=Path(__file__).resolve().parent
RUNTIME=SOURCE.parents[1]/'assets/tanker'
SCRATCH=Path('/tmp/lf-art/tanker')
SIZES={'tanker':(12.,12.),'halcyon':(80.,84.)}
SHIP_NAMES={'tanker':'Harrier','halcyon':'Halcyon'}
SIDES=(-1,1)
RAD=2*pi
def surfaces():
    coatings()
    old=images['stencil']
    n=next(n for n in materials['stencil'][0].node_tree.nodes if n.type=='TEX_IMAGE')
    n.image=images['stencil']=bpy.data.images.load(str(SOURCE/'maps/insignia.png'))
    LABELS.clear()
    LABELS.update(json.loads((SOURCE/'maps/insignia.json').read_text()))
    bpy.data.images.remove(old)
    mat('silver','d2d0c9',.84,.354,'blanket',1.13,normal=.6)
    mat('foil','c87933',.79,.354,'blanket',1.35,normal=.77)
    mat('chalk','f2eee3',.114,.333)
    mat('alloyDark','4e555c',.76,.317)
    mat('oxide','9b5229',.816,.346)
    mat('rib','394857',.71,.382)
    mat('bronze','d99449',.741,.348)
    mat('obscura','070e14',.424,.46)
    mat('sky','81dcff',.24,.25,strength=2.8)
    mat('work','ffd6a0',.07,.37,strength=2.8)
    mat('warm','feae5d',.243,.32,strength=1.98)
    mat('night','adcde4',.131,.31,strength=.92)
    mat('bluehour','6a86a4',.19,.29,strength=.69)
    mat('hot','ff6b2b',.19,.298,strength=4.4)
    mat('oxygen','27b881',.21,.371)
    mat('oxygenPin','86eeb7',.08,.285,strength=2.27)
    mat('hydrogen','965cdc',.19,.346)
    mat('hydrogenPin','d9b6ff',.08,.27,strength=2.27)
    for key,(m,_) in materials.items():
        if not m.name.startswith('LF_'): m.name='LF_Orbit_'+key

def facing(s):
    return FRONT if s>0 else INSIDE

class Body(Module):
    def __init__(self,name,origin=(0,0,0),stage='Keel',motion=None,drive=None):
        super().__init__(name,origin,motion=motion)
        self.stage=stage
        self.drive=drive

def socket(name,p,n,kind,stage='Keel'):
    b=Body(name,p,stage)
    b.socket=(kind,p,n)
    return b

def rotor(name,p,stage,axis,angle,caption):
    b=Body(name,p,stage,caption,{'rotation_axis':{'X':'x','Y':'z','Z':'y'}[axis],
               'published_deg':0,'end_deg':round(angle*(-1. if axis=='Y' else 1.),6)})
    b.axis=axis
    b.angle=radians(angle)
    return b

def slider(name,p,stage,vector,caption):
    b=Body(name,p,stage,caption,{'travel_m':godot(vector)})
    b.travel=V(vector)
    return b

def actuate(b,t):
    if hasattr(b,'travel'): b.obj.location=b.origin+b.travel*t
    if hasattr(b,'angle'): b.obj.rotation_euler=Matrix.Rotation(b.angle*t,3,b.axis).to_euler()

def rail(b,a,z,r=.069,cover='ivory',stripe='orange',n=12):
    a=V(a)
    axis=V(z)-a
    L=axis.length
    b.turn(a,axis,[(0,r*1.34,'alloyDark'),(L*.078,r*1.349,'chrome'),(L*.091,r*1.356,'seal'),
        (L*.127,r*1.3,cover),(L*.175,r,cover),(L*.7,r,stripe),(L*.78,r*1.01,'seal'),
        (L*.818,r*1.064,'alloy'),(L*.857,r*1.184,'alloyDark'),(L,r*1.227,'alloyDark')],'alloy',n)

def rad(i,n,phase=0):
    a=RAD*i/n+phase
    return V((cos(a),sin(a),0))

def ringbolt(b,p,n,r,k,bolt=.03,c='alloy',phase=0):
    u=n.cross(X if abs(n.x)<.94 else Y).normalized()
    v=n.cross(u)
    for i in range(k):
        t=RAD*i/k+phase
        b.bolt(V(p)+r*(u*cos(t)+v*sin(t)),n,bolt,c)

def beacon(b,p,f,c='lamp',w=.48,h=.148):
    p=V(p)
    b.box(p,(w,h,.11),'alloyDark',.19*h,.011,f)
    b.box(p+f[2]*.054,(w-.061,h-.032,.046),'obscura',h*.12,.005,f)
    b.box(p+f[2]*.078,(w-.109,h-.055,.028),c,h*.077,.004,f)
    for s in SIDES:
        b.box(local(p,f,s*(w-.076)*.5,0,.061),(.019,h-.004,.07),'alloy',.005,.002,f)

def hinge(b,p,n,r=.14):
    b.turn(p,n,[(-r,r*1.12,'ink'),(-r*.78,r*1.22,'alloy'),(-r*.53,r*1.02,'seal'),
        (r*.68,r*1.024,'titanium'),(r*.81,r*1.049,'orange'),(r*.955,r*.968,'alloyDark'),
        (r*.98,r*.679,'seal'),(r*1.087,r*.654,'alloy')],'alloy',12)
    b.bolt(p+n*r*1.087,n,r*.41,'titanium',True)

def primitive_bounds(parts):
    vertices=[p.obj.matrix_world@V(q) for p in parts for q in p.obj.bound_box]
    return tuple(tuple(round(op(x[j] for x in vertices),5) for j in range(3)) for op in (min,max))


def mating(p,active):
    """Keyed 2.20 m service collar. The datum is the exposed metal face."""
    axis=Z if active else -Z
    key='Adapter' if active else 'Harbour'
    if active:
        b=slider('CaptureRing',p,key,axis*.22,'Extend 220 mm for capture. The exposed face then reaches +Y 14.60 m.')
        b.socket=('docking',p,axis)
    else:
        b=socket('DockRing',p,axis,'docking',key)
    b.turn(p,axis,[(-.656,.732,'alloyDark'),(-.248,.732,'seal'),(-.215,.801,'ink'),
            (-.182,.794,'bronze'),(-.139,.802,'seal'),(-.097,.794,'ink'),(-.096,.654,'seal')],'ink',40)
    b.turn(p,axis,[(-.345,.811,'ink'),(-.326,.868,'orange'),(-.218,.869,'alloyDark'),(-.19,.958,'titanium'),
           (-.158,1.061,'armor'),(-.124,1.093,'alloy'),(-.059,1.1,'chrome'),(-.014,1.079,'titanium'),
           (0,1.055,'alloy'),(0,1.028,'black'),(-.019,1.019,'ink'),(-.019,.93,'ink'),(0,.917,'black'),(-.005,.889,'bronze'),(-.005,.869,'seal'),
           (-.037,.843,'ink'),(-.178,.841,'alloyDark'),(-.201,.79,'black'),(-.345,.811,'ink')],'alloy',48,True,False)
    # Inner transfer ports and a mechanical target, recessed behind the lip.
    for s,shade in [(1,'oxygen'),(-1,'hydrogen')]:
        q=p+X*s*.373
        b.turn(q,axis,[(-.112,.244,'titanium'),(-.079,.226,shade),(-.066,.184,'chrome'),
                (-.045,.165,'bronze'),(-.041,.146,'ink'),(-.048,.137,'obscura'),(-.082,.113,'seal')],'seal',24)
        ringbolt(b,q-axis*.069,axis,.19,8,.014,'alloy')
    q=p+Y*.391-axis*.085
    f=frame(X,Y if active else -Y)
    b.box(q,(.336,.338,.043),'ivory',.029,.005,f)
    for i in SIDES:
        b.box(q+X*i*.077+Y*.077*i+axis*.025,(.151,.151,.013),'obscura',.003,.001,f)
    b.tag('target',p-Y*.384-axis*.094,.466,.093,f)
    for j in range(16):
        d=rad(j,16,pi/16)
        f=frame(axis.cross(d),axis)
        q=p+d*.977
        b.bolt(q-axis*.019,axis,.039,'alloyDark')
        if j%2: continue
        c=p+d*.948-axis*.253
        b.box(c,(.206,.166,.151),'titanium',.026,.007,f)
        b.box(c+d*.084,(.154,.125,.068),'orange',.018,.005,f)
        b.bolt(c+d*.121,d,.032,'ink')
    return b

def approach_lights(name,stage,p,n):
    lamp=Body(name,p,stage,'Show for final approach and pressure check.')
    for j in range(8):
        d=rad(j,8)
        c=p+d*1.174
        f=frame(n.cross(d),n)
        lamp.box(c,(.191,.038,.072),'amber' if j==2 else 'pilot',.008,.004,f)
        lamp.box(c+d*.039-n*.067,(.168,.106,.031),'amber' if j==2 else 'pilot',.017,.005,f)
    return lamp
