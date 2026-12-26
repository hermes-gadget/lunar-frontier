"""C16 Iris solar-dynamic collector. Author in metres, +Y toward the cabinet."""
from fieldkit import *

ART=Path(__file__).resolve().parent
DELIVERY=ART.parents[1]/'assets/iris'
STAGE=Path('/tmp/lf-art/iris')
TAU=2*pi
SIDES=(-1,1)
PIVOT=V((0.,0.,6.86))
TRAVEL=1.65
THRUST=V((0.,0.,5.38))
VERTEX=.435
FOCAL=3.975
RADIUS=4.55
SECTORS=24
BANDS=(.536,1.272,2.08,2.892,3.718,RADIUS)
PANEL=V((-.29,4.79,1.24))
SOCKET=V((.62,4.84,.87))
PADS=[]
ANCHORS={k:godot(v) for k,v in [
    ('OperatorPanel',PANEL),('OperatorStand',(-.29,5.72,0.)),
    ('PowerPort',SOCKET),('Collector',PIVOT),('Azimuth',THRUST)]}
LENS=('mirror0','mirror1','mirror2','mirror3','mirror4','mirror5')


def pigments():
    coatings()
    old=images['stencil']
    sampler=next(n for n in materials['stencil'][0].node_tree.nodes if n.type=='TEX_IMAGE')
    sampler.image=images['stencil']=bpy.data.images.load(str(ART/'maps/iris.png'))
    LABELS.clear()
    LABELS.update(json.loads((ART/'maps/iris.json').read_text()))
    bpy.data.images.remove(old)
    for key,hue,m,r in zip(LENS,['d4deed','eef1f9','b1c4d9','dddfe8','fcf4df','8ca0ba'],
                        [.754,.704,.786,.799,.739,.775],[.147,.125,.136,.158,.15,.148]):
        mat(key,hue,m,r)
    mat('anthracite','26313b',.517,.441,'enamel',.83)
    mat('cold','142637',.71,.322)
    mat('ribs','8f9daa',.681,.351)
    mat('felt','333d42',.41,.59)
    mat('gilt','efb460',.785,.296)
    mat('hot','ffa13c',.19,.26,strength=2.7)
    mat('charge','5cebdc',.087,.24,strength=2.11)
    mat('park','f7ecd1',.12,.236,strength=1.87)
    mat('pool','ffb955',.109,.197,strength=2.78)
    for name,(m,_) in materials.items():
        if not m.name.startswith('LF_Field_'):
            m.name='LF_Iris_'+name


def radial(i,div=SECTORS):
    a=TAU*i/div
    return X*cos(a)+Z*sin(a)


def sector(i):
    u=radial(i)
    return u, V((-u.z,0.,u.x))


def sag(r):
    return VERTEX+r*r/(4*FOCAL)


def parabola(u,r,offset=0.):
    return PIVOT+u*r+Y*(sag(r)+offset)


def reserve_panel(b,p,key,u,v,w,h,f=FRONT,depth=.009):
    q=local(p,f,u,v)
    b.box(q,(w+.016,h+.012,depth*2.),'anthracite',.012,.002,f)
    b.tag(key,q+f[2]*(depth+.0017),w,h,f)


def build():
    from crown import bowl, receiver
    from foundations import ground, drive
    from meters import cabinet
    foot=Module('Footplate')
    ground(foot)
    desk=Module('OperatorPanel',PANEL)
    cabinet(desk)
    slew=Module('Azimuth',THRUST,motion='Lift 1.65 m from park, then follow the Sun about the vertical axis.')
    drive(slew)
    head=Module('Elevation',PIVOT,slew,motion='Horizon to zenith about Godot +X. The optical axis points along local -Z.')
    skin=Module('Petals',PIVOT,head)
    focus=Module('Receiver',PIVOT+Y*(VERTEX+FOCAL),head)
    bowl(head,skin)
    receiver(focus)
