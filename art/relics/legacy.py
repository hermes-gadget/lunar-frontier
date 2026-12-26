"""Foundations for three earlier generations of polar survey vehicles.

Blender metres, +Y facing the visitor. Convert to Godot once at export.
"""
from fieldkit import *
from plantkit import annulus

SOURCE=Path(__file__).resolve().parent
RUNTIME=SOURCE.parents[1]/'assets/relics'
SCRATCH=Path('/tmp/lf-art/relics')
SIZES={'hopper':(5.,5.),'crawler':(4.,4.),'array':(9.,6.)}
NAMES={'hopper':('SNIPE','H03'),'crawler':('PLOVER','C08'),'array':('KITE','R12')}
SIDES=(-1,1)
TAU=2*pi
CONTACTS=[]
ANCHORS={}
SHAPES=[]
DRIVES={}
BAY={}
POSES={}
def surfaces():
    coatings()
    old=images['stencil']
    n=next(n for n in materials['stencil'][0].node_tree.nodes if n.type=='TEX_IMAGE')
    n.image=images['stencil']=bpy.data.images.load(str(SOURCE/'maps/marks.png'))
    LABELS.clear()
    LABELS.update(json.loads((SOURCE/'maps/marks.json').read_text()))
    bpy.data.images.remove(old)
    for k in ['grain','orm','n']:
        img=images['dust_'+k]=bpy.data.images.load(str(SOURCE/f'maps/dust_{k}.png'))
        if k!='grain': img.colorspace_settings.name='Non-Color'
    def worn(name,tint,m,r,tile=1.3):
        material=mat(name,tint,m,r,'dust',tile,normal=.87)
        graph=material.node_tree
        tex=graph.nodes.new('ShaderNodeTexImage')
        tex.image=images['dust_orm']
        tex.location=(-860,72)
        split=graph.nodes.new('ShaderNodeSeparateColor')
        split.location=(-471,47)
        shader=next(n for n in graph.nodes if n.type=='BSDF_PRINCIPLED')
        graph.links.new(tex.outputs[0],split.inputs['Color'])
        graph.links.new(split.outputs['Green'],shader.inputs['Roughness'])
    worn('storm','7d7875',.29,.74)
    worn('canvas','b9ad91',.29,.71)
    worn('loam','565555',.36,.71)
    worn('worn','e6e4d9',.27,.68,1.018)
    worn('silt','8f8b8e',.42,.64,.881)
    mat('gilt','f6ad39',.812,.33,'blanket',.978,normal=.76)
    mat('tea','b2651c',.731,.37,'blanket',1.272,normal=.81)
    mat('burn','88441f',.596,.49)
    mat('sand','fcb62e',.193,.362,'enamel',.755)
    mat('pearl','ffdf91',.611,.291)
    mat('bluesteel','304957',.371,.388)
    mat('ward','edf4ee',.182,.393)
    mat('indigo','0f1d2a',.51,.35)
    mat('night','090f14',.12,.605)
    mat('steel','879199',.798,.324)
    mat('granite','3d4149',.751,.411)
    mat('cold','65def5',.254,.211)
    mat('violet','a3a6f3',.251,.31)
    mat('fern','81d38a',.227,.31)
    mat('optic','244255',.74,.126)
    mat('aerial','ffb334',.041,.256,strength=3.27)
    mat('whitehot','ffebca',.09,.26,strength=2.15)
    for key,(m,_) in materials.items():
        if not m.name.startswith('LF_'): m.name='LF_Survey_'+key

def facing(s):
    return FRONT if s>0 else INSIDE

def rad(i,n,phase=0.):
    return X*cos(TAU*i/n+phase)+Y*sin(TAU*i/n+phase)

def rotor(name,p,axis,angle,caption):
    b=Module(name,p,motion=caption)
    b.axis=axis
    b.angle=radians(angle)
    DRIVES[name]={'rotation_axis':{'X':'x','Y':'z','Z':'y'}[axis],
                  'published_deg':0,'end_deg':round(angle*(-1 if axis=='Y' else 1),5)}
    return b

def slide(name,p,vector,caption):
    b=Module(name,p,motion=caption)
    b.travel=V(vector)
    DRIVES[name]={'travel_m':godot(vector)}
    return b

def drive(b,t):
    if hasattr(b,'travel'): b.obj.location=b.origin+b.travel*t
    if hasattr(b,'angle'): b.obj.rotation_euler=Matrix.Rotation(b.angle*t,3,b.axis).to_euler()

def touch(name,p,span,base=None):
    point=V(p)
    point.z=0.
    record={'position_m':godot(point),'span_m':span}
    if name: record['node']=name
    CONTACTS.append(record)
    return Module(name,point) if name else base

def hull(p,size,rotation=None):
    record={'center_m':godot(p),'size_m':[size[0],size[2],size[1]]}
    if rotation:
        record['axes']=[godot(rotation@u) for u in (X,Z,-Y)]
    SHAPES.append(record)

def rod(a,b,r):
    SHAPES.append({'from_m':godot(a),'to_m':godot(b),'radius_m':r})

def ringbolt(b,p,n,r,k,bolt=.023,c='alloy',phase=0):
    u=n.cross(X if abs(n.x)<.94 else Y).normalized()
    v=n.cross(u)
    for i in range(k):
        t=TAU*i/k+phase
        b.bolt(V(p)+r*(u*cos(t)+v*sin(t)),n,bolt,c)

def hinge(b,p,n,r=.114,color='sand'):
    b.turn(p,n,[(-r,r*1.06,'indigo'),(-r*.79,r*1.17,'alloy'),(-r*.55,r*1.057,'seal'),
        (r*.7,r*1.049,'titanium'),(r*.821,r*1.083,color),(r*.947,r*.964,'granite'),
        (r*.98,r*.72,'seal'),(r*1.072,r*.682,'steel')],'alloy',12)
    b.bolt(p+n*r*1.081,n,r*.4,'titanium',True)

def rail(b,p,e,r=.058,m='worn',trim='sand',detail=12):
    p=V(p)
    axis=V(e)-p
    L=axis.length
    b.turn(p,axis,[(0,r*1.28,'granite'),(L*.114,r*1.316,'steel'),(L*.144,r*1.313,'seal'),
       (L*.168,r*1.21,m),(L*.2,r,m),(L*.684,r,trim),(L*.769,r*1.01,'seal'),
       (L*.808,r*1.064,'chrome'),(L*.877,r*1.144,'granite'),(L,r*1.213,'steel')],'steel',detail)

def fix(name,b,p,n,label):
    """A physical fixture on a named body as well as a gameplay datum."""
    ANCHORS[name]=godot(p)
    b.socket=(label,V(p),V(n))

def gauge(b,p,f,w=.164,h=.036):
    b.box(V(p)-f[2]*.016,(w+.036,h+.031,.039),'seal',.01,.004,f)
    b.box(V(p),(w,h,.021),'pilot',.006,.004,f)
    for s in SIDES:
        b.box(local(p,f,s*w*.221,.0,.013),(.008,h+.012,.019),'indigo',.002,0,f)

def shroud(b,p,f,w,h,depth,m='gilt',rows=12,cols=17,ripple=.013,seed=5):
    """Draped insulation sheet with restrained hem and physical folds."""
    buf=b.target()
    points=[]
    key=seed*1.2317
    uv=[]
    for j in range(rows+1):
        for i in range(cols+1):
            u=i/cols
            v=j/rows
            hem=(min(1.,u*8.,v*8.,(1.-u)*8.,(1.-v)*8.))**.54
            d=hem*(depth+ripple*(.83*sin(u*9+key+v*12)+sin(v*17-u*26+key)+.24*cos(v*52+u*67)))
            points.append(local(p,f,(u-.5)*w,(v-.5)*h,d))
            uv.append((u*w/materials[m][1],v*h/materials[m][1]))
    start=buf.add(points)
    for j in range(rows):
        for i in range(cols):
            k=(cols+1)*j+i
            corners=(k,k+1,k+cols+2,k+cols+1)
            buf.face([start+v for v in corners],m,False,[uv[v] for v in corners])

def beacon(p,base,post,wide=.102):
    """A keyed, hooded, amber survey receiver and matching aperture lamp."""
    p=V(p)
    direction=(p-V(base)).normalized()
    post.shaft(base,p-direction*.129,wide*.267,'black',12)
    for u in (.17,.64,.77):
        q=p.lerp(V(base),u)
        post.shaft(q,q+direction*.048,wide*.401,'sand',12)
    post.turn(p,direction,[(-.189,wide*.54,'granite'),(-.156,wide*.832,'ink'),(-.119,wide,'sand'),
       (-.086,wide,'seal'),(-.078,wide*.86,'indigo'),(.085,wide*.81,'seal'),(.088,wide,'ink'),
       (.104,wide,'worn'),(.123,wide*.8,'ink'),(.148,wide*.329,'alloy')],'steel',16)
    lamp=BAY['lamp']
    lamp.shaft(p-direction*.079,p+direction*.08,wide*.925,'aerial',20)
    for i in range(4):
        a=rad(i,4,pi*.25)*wide*.93
        post.shaft(p+a-direction*.103,p+a+direction*.098,wide*.073,'alloy',6)
    fix('Indicator',lamp,p,Y,'recording_beacon')
    BAY['aerial']=p

def recorder(key,p):
    """Interchangeable flight recorder on two shear rails, datum at the lip.

    The hatch drops 110° to expose the cartridge and its two parallel keyways.
    """
    p=V(p)
    BAY.update(center=p)
    name,code=NAMES[key]
    color={'hopper':'cold','crawler':'violet','array':'fern'}[key]
    b=Module('Archive',p)
    fix('Recorder',b,p+Y*.226-Z*.062,Y,'archive')
    ANCHORS['Stand']=godot(V((p.x,p.y+1.321,0.)))
    hull(p-Y*.213,(.961,.493,.729))
    b.box(p-Y*.421,(.916,.677,.153),'bluesteel',.079,.015,FRONT)
    b.box(p-Y*.339,(.706,.499,.055),'night',.051,.008,FRONT)
    b.bezel(p-Y*.205,.966,.708,.376,.103,.076,'armor',FRONT,.014)
    b.bezel(p-Y*.157,.786,.537,.306,.061,.049,'indigo',FRONT,.008)
    b.bezel(p-Y*.022,.926,.645,.048,.089,.058,'worn',FRONT,.009)
    b.bezel(p+Y*.001,.82,.551,.021,.061,.033,'seal',FRONT,.004)
    for s in SIDES:
        b.box(p+X*(s*.485)-Y*.214,(.084,.426,.541),'canvas',.024,.008)
        for side_z in (-.208,.208):
            b.box(p+X*(s*.467)-Y*.201+Z*side_z,(.158,.502,.067),'titanium',.014,.005)
            b.bolt(p+X*(s*.485)+Y*.056+Z*side_z,Y,.028,'alloy',True)
        b.box(p+X*(s*.421)+Y*.019,(.081,.298,.058),'indigo',.021,.004,FRONT)
        b.tag('lock',p+X*(s*.421)+Y*.049+Z*.088,.076,.021,FRONT)
        b.turn(p+X*(s*.421),Y,[(.045,.034,'ink'),(.056,.037,'chrome'),(.07,.031,'seal'),
            (.072,.024,'granite'),(.087,.022,'sand')],'sand',12)
        b.box(p+X*(s*.421)+Y*.088,(.008,.027,.006),'black',.002,0,FRONT)
        for j in range(3):
            b.box(p+X*(s*.421)+Y*.049-Z*(.059+j*.024),(.053,.01,.008),'sand' if j else 'whitehot',0,0,FRONT)
        # Rails and connectors exposed after recovery.
        for zz in (-.179,.179):
            b.box(p+X*(s*.206)-Y*.161+Z*zz,(.067,.293,.043),'steel',.008,.004)
            b.box(p+X*(s*.206)-Y*.029+Z*zz,(.036,.063,.031),'granite',.006,.002)
        b.shaft(p+X*(s*.289)-Y*.312,p+X*(s*.289)-Y*.031,.016,'alloy',10)
        socket=p+X*s*.081-Y*.324
        b.box(socket,(.121,.083,.056),'titanium',.013,.004,FRONT)
        for j in range(5):
            for z in SIDES:
                q=socket+X*(j-2)*.02+Z*z*.014
                b.shaft(q+Y*.027,q+Y*.059,.006,'pearl',8)
    b.box(p+Z*.346-Y*.011,(.835,.138,.128),'seal',.027,.006,FRONT)
    b.box(p+Z*.357+Y*.046,(.787,.111,.054),'sand',.017,.008,FRONT)
    b.tag('record',p+Y*.075+Z*.359,.534,.073,FRONT)
    for s in SIDES:
        b.tag('arrow',p+X*(s*.327)+Y*.075+Z*.361,.063,.067,FRONT)
        b.box(p+Z*.342+X*(s*.466),(.098,.139,.128),'seal',.019,.005,FRONT)
        b.box(p+Z*.342+X*(s*.466)+Y*.066,(.073,.12,.027),'steel',.016,.004,FRONT)
    lamp=BAY['lamp']=Module('Indicator',p+Z*.34,motion='Reserve pulse on the aerial and recorder. Continuous white after the scan, dim when emptied.')
    for s in SIDES:
        lamp.box(p+Z*.342+X*(s*.466)+Y*.084,(.052,.096,.028),'aerial',.012,.005,FRONT)
    pivot=p+Y*.061-Z*.275
    lid=rotor('ServiceHatch',pivot,'X',-110.,'Drop forward and down to give a clear view from standing height.')
    lid.box(p+Y*.061,(.736,.481,.066),'sand',.046,.009,FRONT)
    lid.box(p+Y*.094,(.619,.378,.026),'indigo',.036,.005,FRONT)
    lid.box(p+Y*.113+Z*.063,(.502,.184,.025),'bluesteel',.017,.004,FRONT)
    lid.tag('wingw',p+Y*.127+X*.143+Z*.069,.124,.121,FRONT)
    lid.tag(code+'w',p+Y*.127-X*.078+Z*.063,.212,.105,FRONT)
    lid.tag('pull',p+Y*.111-Z*.139,.192,.035,FRONT)
    for s in SIDES:
        lid.box(p+Y*.161+X*s*.245-Z*.058,(.068,.093,.151),'alloy',.015,.005,FRONT)
        lid.bolt(p+Y*.237+X*s*.245-Z*.058,Y,.017,'granite',True)
        lid.box(p+X*(s*.246)+Y*.062-Z*.237,(.109,.057,.106),'granite',.012,.005,FRONT)
        lid.shaft(pivot+X*s*.176,pivot+X*s*.306,.039,'titanium',14)
        for x in (.14,.344):
            q=pivot+X*s*x
            b.shaft(q-X*.032,q+X*.032,.043,'seal',14)
            b.box(q-Y*.039,(.059,.083,.072),'ink',.01,.005)
        b.shaft(pivot+X*s*.094,pivot+X*s*.411,.016,'steel',12)
        b.bolt(pivot+X*s*.41,X*s,.021,'chrome',True)
        for z in SIDES:
            lid.bolt(p+X*s*.32+Y*.094+Z*z*.196,Y,.016,'steel',True)
    lid.shaft(p+Y*.214-X*.226-Z*.062,p+Y*.214+X*.226-Z*.062,.022,'sand',16)
    for i in range(-5,6):
        q=p+Y*.214+X*i*.032-Z*.062
        lid.shaft(q,q+X*.004,.0225,'black',12)
    lid.tag('return',p+Y*.026+Z*.08,.431,.084,frame(-X,-Z))
    for s in SIDES:
        lid.box(p+Y*.025-X*s*.305,(.032,.33,.011),'granite',.004,.002,INSIDE)
    # Cartridge datum is the upper lug, centered laterally.
    box=slide('SampleCassette',p-Y*.144,Y*.399,'Slide 399 mm after lowering the door. Hide only at full recovery.')
    fix('Sample',box,p-Y*.017,Y,'sample')
    c=p-Y*.153
    box.box(c,(.509,.215,.274),'granite',.019,.005)
    box.box(c+Z*.139,(.482,.203,.019),color,.012,.003)
    box.tag(code+'serial',c+Z*.15,.252,.106,frame(-X,-Y))
    for s in SIDES:
        box.box(c+X*(s*.211),(.058,.223,.302),'steel',.014,.004)
        box.box(c+X*(s*.154),(.042,.226,.287),'indigo',.01,.004)
        box.box(c+X*(s*.209)+Z*.152,(.03,.151,.008),'sand',.003,.002)
    box.box(p-Y*.06,(.52,.273,.041),'sand',.025,.004,FRONT)
    box.box(p-Y*.041,(.481,.235,.033),'indigo',.013,.003,FRONT)
    box.tag('recover',p-Y*.023+Z*.07,.31,.046,FRONT)
    box.tag('play',p-Y*.023+Z*.07+X*.186,.035,.035,FRONT)
    box.tag('sample',p-Y*.023-Z*.085,.223,.041,FRONT)
    for j in range(3):
        q=p+X*(j-1)*.118-Z*.011-Y*.012
        box.shaft(q-X*.05,q+X*.05,.032,color,14)
        for s in SIDES:
            box.shaft(q+X*s*.038,q+X*s*.052,.034,'alloy',12)
    for x in SIDES:
        box.bolt(p+X*x*.206-Y*.023-Z*.081,Y,.012,'alloy',True)
    return b

def proxy_bay(b,base=None):
    p=BAY['center']
    light=BAY['aerial']
    start=p-Y*.18+Z*.266 if base is None else base
    b.box(p-Y*.213,(.952,.539,.691),'indigo',.051)
    b.box(p+Y*.046,(.769,.472,.058),'sand',.032,0,FRONT)
    b.box(p+Y*.086,(.556,.284,.057),'bluesteel',.024,0,FRONT)
    b.box(p+Y*.08+Z*.36,(.817,.113,.063),'sand',.008,0,FRONT)
    b.shaft(start,light,.032,'alloy',6)
    b.shaft(light-Z*.161,light-Z*.076,.097,'sand',8)
    b.shaft(light+Z*.079,light+Z*.134,.091,'worn',8)
    return b
