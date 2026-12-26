"""Shared material language, machine interfaces and runtime data."""
from math import pi,cos,sin,tau
from fabricate import TOP,V,X,Y,Z,Basis,wall,part,rod,hose,MATERIALS
import common,materials
from common import marker,moving,status,beacon,vent,panel_name
from hatches import crest,pipe_union
from track import arrow

PALETTES={
    'silica':('SilicaCrate','saffron','SILICA'),
    'ilmenite':('IlmeniteBasket','brick','ILMENITE'),
    'titanium':('TitaniumBillets','cobalt','TITANIUM'),
    'glass':('GlassRack','jade','GLASS'),
    'valves':('ValvePair','carmine','VALVES'),
    'lenses':('LensCase','iris','LENSES'),
}
STATES={}
MOTIONS={}
PROXIES=[]


def reset():
    common.fixed()
    STATES.clear()
    MOTIONS.clear()
    PROXIES.clear()


def setup(far):
    materials.PALETTE.update({
        'quartz':('E0DCD1',.79,.07,'mineral',2.61),
        'chalk':('F2EBDB',.86,.051,'mineral',2.96),
        'sand':('C2AD88',.87,.08,'mineral',3.11),
        'spinel':('3C3649',.53,.52,'mineral',3.13),
        'blackstone':('2E323E',.63,.48,'mineral',2.48),
        'oxide':('725147',.57,.59,'mineral',3.13),
        'crystal':('A2DAD4',.11,.066),
        'polish':('6FC5C5',.16,.58),
        'cobalt':('3274B3',.431,.12,'paint',1.07),
        'jade':('269A7E',.39,.1,'paint',1.137),
        'carmine':('D34739',.38,.17,'paint',1.197),
        'iris':('996BC7',.39,.13,'paint',1.072),
        'optical':('443F83',.077,.632),
        'lens':('218BAF',.074,.612),
        'gilt':('CE9F69',.21,.747,'metal',1.745),
        'billet':('B0C3D6',.262,.791,'metal',1.122),
        'chamotte':('AA805E',.632,.052,'paint',1.047),
        'ceramic':('F0E6C6',.603,.066,'paint',1.134),
        'induction':('FFBB63',.29,.033,'',1,5.354),
        'spark':('A6EEFF',.273,.018,'',1,3.441),
        'lilac':('D3A6FF',.327,.036,'',1,1.541),
    })
    tiles={} if far else materials.maps()
    for pair in tiles.values():
        for image in pair:
            image.name=image.name.replace('Hearth_','LFI_')
    materials.finish(tiles)
    if not far:
        mat=MATERIALS['crystal']
        mat.use_backface_culling=True
        mat.surface_render_method='BLENDED'
        bs=mat.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Alpha'].default_value=.39
        bs.inputs['IOR'].default_value=1.467
        bs.inputs['Coat Weight'].default_value=.412
        bs.inputs['Coat Roughness'].default_value=.071


def contact(name,centre,size):
    """Simple blocking volume in Blender coordinates, recorded in Godot space."""
    x,y,z=centre
    dx,dy,dz=size
    assert min(size)>0
    PROXIES.append(dict(name=name,centre=[x,z,-y],size=[dx,dz,dy]))


def control(name,note):
    STATES[name]=note
    part(name)


def axis(name,p,kind,direction,note,limits=None):
    moving(name,p,note)
    data=dict(kind=kind,axis=direction)
    if limits is not None:
        data['range']=limits
    MOTIONS[name]=data


def contract(model,nodes):
    if model.removesuffix('_far') in PALETTES:
        return dict(interface='T01',mount=[0,1.35,0],
                    godot_envelope=[.742,1.025,1.066])
    sockets=['RailLeft','RailStation','RailRight']
    if model=='junction':
        sockets.append('RailBranch')
    assert set(STATES).issubset(nodes)
    return dict(rail_ports={key:nodes[key] for key in sockets},
                operating_states=STATES,axes=MOTIONS,godot_collision_boxes=PROXIES)


def lamps_on(prefix):
    control(prefix+'Status','Operating bars and caged beacon. Bind per instance for idle, active or fault.')


def warning_panel(f,title,w=.574,h=.127):
    f.plate((0,0,0),(w,h,.024),'saffron',.016,.003)
    f.label(title,.041,0,.013,min(h*.459,(w-.136)/(len(title)*.941)),'ink',
            gap=.242,weight=.143)
    f.ink([(-w*.5+.018,-h*.32),(-w*.5+.085,-h*.32),(-w*.5+.051,h*.32)],.014,'ink')


def arms(f,radius,z,count,size=.015):
    for i in range(count):
        a=tau*i/count
        f.stud(radius*cos(a),radius*sin(a),z,size,hero=True)


def placards(prefix,branch=False):
    """Two high-contrast strips per connection, clear of the full-loaded envelope."""
    fixed=prefix+'Saddle'
    for port in ('Left','Right','Branch') if branch else ('Left','Right'):
        for side in [-1,1]:
            part(fixed)
            if port=='Branch':
                f=TOP.at(side*.815,-2.156,0,pi if side<0 else 0)
            else:
                sign=-1 if port=='Left' else 1
                f=TOP.at(sign*2.175,side*.817,0,-pi/2)
            f.plate((0,0,.879),(.183,.348,.411),'iron',.033,.006)
            f.plate((0,0,1.044),(.245,.476,.143),'orange',.038,.007)
            f.plate((0,0,1.109),(.276,.563,.065),'blue',.033,.006)
            f.plate((0,0,1.141),(.209,.479,.029),'rubber',.026,.004)
            f.studs(0,0,1.142,.227,.486,.014,hero=True)
            if port=='Branch':
                if side<0:
                    control('BranchOut','Show for splitting main-line cargo to the +Z branch.')
                else:
                    control('BranchIn','Show when merging traffic from the +Z branch.')
            for i in range(3):
                arrow(f,0,(i-1)*.141,1.158,.126,.16,'gold' if port=='Left' else 'aqua')
            if port=='Branch':
                g=wall('y',-1,2.394)
            else:
                g=wall('x',sign,2.413)
            x=side*.815*(1 if port=='Branch' else sign)
            part(fixed)
            g.plate((x,.944,0),(.273,.229,.064),'blue',.031,.005)
            g.plate((x,.944,.034),(.231,.159,.032),'shell',.021,.004)
            g.label({'Left':'A','Right':'B','Branch':'C'}[port],x,.948,.052,.101,'ink',
                    weight=.158)
            if port=='Branch':
                marker('BranchGate'+('Out' if side<0 else 'In'),f.p(0,0,1.159))
    part(fixed)


def operator(face,prefix,title,trim,labels,values):
    """Face receives a frame centered on the front of its stand, looking out."""
    base=prefix+'Panel'
    part(base)
    face.plate((0,0,0),(.782,.824,.172),'graphite',.091,.013,5)
    face.plate((0,.008,.084),(.736,.774,.061),'linen',.069,.009,4)
    face.plate((0,.317,.111),(.614,.087,.017),trim,.011,.003)
    face.label(title,0,.321,.123,min(.045,.579/(.941*len(title))),'white',
               gap=.256,weight=.147)
    face.plate((0,.071,.119),(.642,.342,.051),'rubber',.034,.007)
    face.plate((0,.071,.141),(.599,.304,.027),'smoke',.026,.003)
    for j,(item,count) in enumerate(zip(labels,values)):
        y=.132-.13*j
        face.label(item,-.259,y,.156,min(.038,.223/(len(item)*.94)),
                   'white',-1,gap=.261,weight=.138)
        for i in range(10):
            face.plate((.011+.027*i,y,.157),(.019,.041,.006),'crest' if i<count else 'dim',
                       .002,.001,1)
    face.line((-.267,.067),(.269,.067),.157,.003,'dim')
    face.studs(0,0,.117,.659,.687,.015,hero=True)
    for i,col in enumerate(['carmine','mint','gold']):
        h=face.at((i-1)*.211,-.237,.112)
        h.disc((0,0,.013),.077,.041,'iron',20)
        h.disc((0,0,.042),.059,.061,col,18,.006)
        h.line((-.018,0),(.02,0),.075,.009,'white')
    marker('OperatorPanel',face.p(0,.051,.163))


def gas_bottle(g,h=.94,r=.199,mt='linen',trim='mint'):
    g.radial((0,0,0),[(r*.62,0),(r*.91,.041),(r,.102),(r,h-.158),
             (r*.914,h-.094),(r*.766,h-.05),(r*.417,h-.021),(r*.388,h)],mt,24)
    for z in [.177,h-.216]:
        g.disc((0,0,z),r+.008,.071,'iron',24)
        g.disc((0,0,z+.022),r+.014,.021,'titanium',24)
    g.disc((0,0,h-.129),r+.004,.062,trim,22)
    g.disc((0,0,h+.026),r*.591,.062,'iron',16)
    g.disc((0,0,h+.064),r*.372,.056,'brass',10)
    return g.p(0,0,h+.087)


def saddle(prefix):
    common.machine_base(prefix,5,4)
    placards(prefix)
    contact('Foundation',(0,0,.351),(4.803,3.861,.702))
    for side in [-1,1]:
        contact('Machine'+('Front' if side>0 else 'Rear'),(0,side*1.315,1.797),
                (4.639,1.271,2.237))


def fan(f,r=.311):
    """Radial heat-exchanger vanes behind a three-ring impact guard."""
    f.disc((0,0,0),r,.052,'iron',28)
    f.disc((0,0,.029),r*.922,.028,'chute',24)
    f.rim((0,0,.037),r,r*.879,.049,'titanium',32,.003)
    for i in range(9):
        h=f.at(0,0,.059,tau*i/9)
        h.at(r*.493,r*.038,0,.354).plate((0,0,0),(r*.694,r*.181,.034),
                'slate',.021,.004,2)
    for j in range(3):
        h=f.at(0,0,.087,tau*j/3)
        h.plate((r*.57,0,0),(r*.749,.031,.023),'iron',.009,.002,1)
        f.rim((0,0,.093),r*(.384+.18*j),r*(.355+.18*j),.013,'bright',24,.002)
    f.disc((0,0,.089),r*.226,.084,'graphite',18)
    f.disc((0,0,.127),r*.155,.029,'bay',14)
    f.stud(0,0,.143,.017,hero=True)
