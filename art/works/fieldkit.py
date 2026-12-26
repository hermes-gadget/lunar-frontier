"""Common machined parts for the first logistics installation."""
from tooling import *
from math import radians
HERE=Path(__file__).resolve().parent
OUTPUT=HERE.parents[1]/'assets/works'
GOLD='brass'
registration={}

def coatings():
    # Reuse the vehicle's measured-scale ceramic and foil maps and our own ink.
    images['stencil']=bpy.data.images.load(str(HERE/'maps/field_signs.png'))
    LABELS.clear()
    LABELS.update(json.loads((HERE/'maps/field_signs.json').read_text()))
    LABELS['silicon']=[0.,0.,1.,1.]
    mat('ivory','e6e4d9',.12,.42,'enamel',.95)
    mat('bone','f1ede0',.09,.4,'enamel',.84)
    mat('mist','a9b5b9',.31,.46,'enamel',.95)
    mat('ink','303b44',.51,.44,'enamel',.77)
    mat('armor','626f79',.62,.43,'enamel',.87)
    mat('orange','ff6719',.24,.38,'enamel',.81)
    mat('copper','e19a58',.81,.33,'blanket',1.05,normal=.68)
    mat('brass','c88043',.79,.37)
    mat('alloy','aeb9bc',.79,.34)
    mat('titanium','747d87',.81,.32)
    mat('chrome','e3e3df',.93,.251)
    mat('seal','10181e',.08,.62)
    mat('black','13212a',.41,.34)
    mat('glass','163343',.62,.154)
    mat('teal','337472',.31,.4)
    mat('lamp','ffead1',.12,.23,strength=2.35)
    mat('pilot','61eedb',.08,.29,strength=1.92)
    mat('amber','ff942c',.18,.29,strength=1.91)
    mat('stencil','ffffff',.04,.5)
    sun=mat('wafer','ffffff',.47,.222)
    texture=sun.node_tree.nodes.new('ShaderNodeTexImage')
    images['wafer']=bpy.data.images.load(str(HERE/'maps/field_wafers.png'))
    texture.image=images['wafer']
    texture.location=(-607,261)
    bsdf=next(n for n in sun.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    sun.node_tree.links.new(texture.outputs[0],bsdf.inputs['Base Color'])
    for name,(m,_) in materials.items():
        m.name='LF_Field_'+name

def godot(pos):
    return [round(pos[0],5),round(pos[2],5),round(-pos[1],5)]

class Module(Batch):
    """A separately addressable assembly, using world coordinates when authoring."""
    def __init__(self,name,origin=(0,0,0),parent=None,rest=(0,0,0),motion=None):
        super().__init__(name,origin,parent)
        self.rest=rest
        self.motion=motion
        self.socket=None
    def finish(self):
        obj=super().finish()
        obj.rotation_euler=self.rest
        return obj

def ringposts(b,p,f,w,h,d=.017,detail=False):
    for s in (-1,1):
        for t in (-1,1):
            b.bolt(local(p,f,s*w*.5,t*h*.5),f[2],d,'alloy',detail)

def cleat(b,x,y,r=.232,z=.232,cap='ink'):
    p=V((x,y,0))
    b.turn(p,Z,[(0,.83*r,'seal'),(.039,r,'armor'),(.086,r,'titanium'),(.101,.89*r,'ink'),
        (.103,.719*r,'armor'),(.136,.571*r,'black'),(.152,.5*r,'alloy'),(z,.481*r,cap)],'alloy',12,False)
    for i in range(4):
        a=pi*(.25+i*.5)
        axis=X*cos(a)+Y*sin(a)
        b.bolt(p+axis*r*.79+Z*.104,Z,r*.061,'alloy')
        b.beam(p+axis*r*.664+Z*.111,p+axis*r*.454+Z*.147,.033,.035,cap,.004)
    b.turn(p,Z,[(z-.049,r*.61,'ink'),(z-.022,r*.63,cap),(z+.069,r*.586,'armor')],cap,12,False)

def strut(b,a,end,r=.072):
    a=V(a)
    v=V(end)-a
    L=v.length
    b.turn(a,v,[(0,r*1.239,'titanium'),(.11*L,r*1.319,'ink'),(.14*L,r*1.32,'chrome'),(.16*L,r*.741,'chrome'),
        (.363*L,r*.74,'ink'),(.389*L,r*1.121,'alloy'),(.43*L,r*1.129,'ivory'),(.734*L,r*1.131,'orange'),
        (.788*L,r*1.134,'alloy'),(.836*L,r*1.132,'seal'),(.879*L,r*1.13,'armor'),(L,r*1.044,'ink')],'armor',12)

def vent(b,p,f,w,h,n,bright=False):
    b.box(p,(w,h,.082),'titanium',min(w,h)*.119,.011,f)
    b.box(local(p,f,0,0,.046),(w*.917,h*.837,.03),'seal',.026,.005,f)
    for j in range(n):
        b.box(local(p,f,0,((j+.5)/n-.5)*h*.802,.061),(w*.843,h*.39/n,.052),
              'alloy' if bright else 'armor',.008,.004,f)

def couple(name,p,f,kind):
    """Face origin is the end of the socket, with the box entirely behind it."""
    p=V(p)
    b=Module(name,p)
    b.socket=(kind,p,f[2])
    data=kind=='data'
    trim='teal' if data else 'orange'
    b.box(local(p,f,0,.055,-.157),(.351,.457,.143),'armor',.054,.012,f)
    b.box(local(p,f,0,.055,-.085),(.29,.381,.032),'black',.038,.006,f)
    b.turn(p,f[2],[(-.094,.122,'seal'),(-.061,.122,'titanium'),(-.054,.113,trim),(-.012,.111,trim),(-.003,.092,'brass'),
           (0,.083,'seal'),(-.023,.079,'black'),(-.055,.075,'seal')],'seal',12,False)
    for s in (-1,1):
        b.shaft(local(p,f,.031*s,0,-.064),local(p,f,.031*s,0,-.016),.016 if data else .021,'alloy' if data else 'brass',10)
    b.tag('data' if data else 'pwr',local(p,f,0,.189,-.068),.211,.049,f)
    ringposts(b,local(p,f,0,.052,-.085),f,.296,.367,.012)
    return b

def telltale(name,p,f,w=.317):
    p=V(p)
    b=Module(name,p,motion='Status lamp. Set surface LF_Field_pilot per instance.')
    b.box(p,(w,.103,.07),'black',.018,.007,f)
    b.box(local(p,f,0,0,.036),(w-.061,.055,.031),'pilot',.009,.004,f)
    for k in (-1,1):
        b.box(local(p,f,w*.31*k,0,.053),(.016,.089,.023),'armor',.007,.004,f)
    return b

def grip(b,p,f,len=.335,m='orange'):
    stations=[(-.5,0),(-.5,.089),(.5,.089),(.5,0)]
    b.pipe([local(p,f,a*len,0,d) for a,d in stations],.021,m,.052,10)
    for s in (-1,1):
        b.shaft(local(p,f,s*.5*len,0,-.027),local(p,f,s*.5*len,0,.021),.042,'ink',12)

def chevrons(b,p,f,width=.218,depth=.104):
    for i in (-.319,.319):
        q=local(p,f,i*width,0,.008)
        outline=[(-.488,-.5),(-.156,-.5),(.346,0),(-.156,.5),(-.488,.5),(.009,0)]
        b.prism(q,[(a*depth,c*width) for a,c in outline],.013,'orange',f,.002)
