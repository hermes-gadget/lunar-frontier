"""Port 01. In Blender +Z faces Halcyon and the two service lines run along Z."""
from shipkit import *

ART = Path(__file__).resolve().parent
OUTPUT = ART.parents[1]/'assets/coupler'
STAGE = Path('/tmp/lf-art/coupler')
AXIS = .373
GAP = .082
STEP = GAP/3.
HOST = 'DockRing'
VISITOR = 'CaptureRing'
LINES = [(-1, 'Hydrogen', 'hydrogen'), (1, 'Oxygen', 'oxygen')]
VIEWS = {
    'approach': {'position_m':[0.,.038,0.], 'aim_m':[0.,-1.,0.], 'up':[0.,0.,-1.],
                 'vertical_fov_deg':51., 'near_m':.005},
    'ports': {'position_m':[0.,.011,.643], 'aim_m':[0.,.004,.043], 'up':[0.,1.,0.],
              'vertical_fov_deg':57., 'near_m':.004},
    'hydrogen': {'position_m':[0.,.011,.643], 'aim_m':[-.373,.000,.0], 'up':[0.,1.,0.],
                 'vertical_fov_deg':10.5, 'near_m':.004},
    'oxygen': {'position_m':[0.,.011,.643], 'aim_m':[.373,.000,.0], 'up':[0.,1.,0.],
               'vertical_fov_deg':10.5, 'near_m':.004},
}
TASK = [[s*.286,.049,.443] for s in SIDES]


def pose(xyz):
    return V((xyz[0], -xyz[2], xyz[1]))


def pigments():
    surfaces()
    old = images['stencil']
    white = materials['stencil'][0]
    sample = next(n for n in white.node_tree.nodes if n.type == 'TEX_IMAGE')
    sample.image = images['stencil'] = bpy.data.images.load(str(ART/'maps/port.png'))
    LABELS.clear()
    LABELS.update(json.loads((ART/'maps/port.json').read_text()))
    bpy.data.images.remove(old)
    for name,code,m,r in [
            ('reed', '996a38', .78, .336), ('satin', 'ced0cb', .74, .291),
            ('letter', 'faf8e9', .06, .49), ('tyre', '18242a', .21, .446),
            ('dial', 'eeeece', .11, .38), ('tungsten', '596674', .81, .294)]:
        mat(name, code, m, r).name = 'LF_Port_'+name
    # On the cylinder walls the second UV component is axial. The fine
    # cutter marks therefore wrap around the polished sleeves.
    surface=materials['satin'][0]
    materials['satin']=(surface,.196)
    graph=surface.node_tree
    bs=next(n for n in graph.nodes if n.type=='BSDF_PRINCIPLED')
    for k in ('n','orm'):
        source=graph.nodes.new('ShaderNodeTexImage')
        source.image=bpy.data.images.load(str(ART/'maps'/('port_lathe_'+k+'.png')))
        source.image.colorspace_settings.name='Non-Color'
        source.location=(-747,338 if k=='n' else -124)
        if k=='n':
            xyz=graph.nodes.new('ShaderNodeNormalMap')
            xyz.location=(-361,281)
            xyz.inputs['Strength'].default_value=.77
            graph.links.new(source.outputs[0],xyz.inputs['Color'])
            graph.links.new(xyz.outputs[0],bs.inputs['Normal'])
        else:
            channels=graph.nodes.new('ShaderNodeSeparateColor')
            channels.location=(-368,-114)
            graph.links.new(source.outputs[0],channels.inputs[0])
            graph.links.new(channels.outputs['Green'],bs.inputs['Roughness'])


def tube(b, p, z0, z1, inner, outer, material, edge=.001, n=48):
    """Annular section with machined interior and exterior shoulders."""
    assert z0+2*edge<z1 and inner+2*edge<outer
    b.turn(p,Z,[(z0, outer-edge), (z0+edge, outer), (z1-edge, outer), (z1, outer-edge),
                (z1,inner+edge), (z1-edge,inner), (z0+edge,inner), (z0,inner+edge),
                (z0,outer-edge)], material, n, True, False)


def seat(b, p, substance):
    # Harrier receives the polished shuttle on its own sprung seat.
    # Already-authored end cap sits 82 mm behind the collar datum.
    b.turn(p, Z, [(-.08196,.104, 'tungsten'),(-.076,.105,'seal'),
         (-.072,.105,'alloyDark'), (-.067,.097,'satin'), (-.061,.091,'seal'),
         (-.055,.084,'tungsten'), (-.051,.082,'reed'),(-.046,.077,'satin'),
         (-.043,.075,'satin'),(-.043,.070,'seal'),(-.041,.068,'seal'),
         (-.041,.056,'tungsten'),(-.044,.053,'seal'),(-.074,.050,'obscura')], 'seal', 48)
    tube(b,p,-.060,-.055,.096,.111,substance,.0007)
    tube(b,p,-.068,-.059,.084,.097,'satin')
    for i in range(12):
        u=rad(i,12,pi/12)
        b.bolt(p+u*.105-Z*.055, Z, .0033, 'alloyDark')


def receiver(base, visitor, side, key, substance):
    p=X*(side*AXIS)
    witness=-(X*side*AXIS+Y*.643).normalized()
    holder=frame(Z.cross(witness),Z)
    seat(visitor, p, substance)
    tube(base,p,.042,.08196,.1047,.1098,'satin',.00063)
    tube(base,p,.042,.059,.1101,.125,'tungsten',.0013)
    tube(base,p,.039,.046,.1098,.126,substance,.00078)
    # The three concentric tubes nest entirely inside the original recess.
    # Their 36 mm depths leave 8.67 mm overlap at each hard stop.
    for j,(inner, outer) in enumerate([(.0888,.1026), (.0741,.0878), (.043,.0731)]):
        stage=slider(key+'Stage'+str(j+1),p,HOST,-Z*STEP*(j+1),
            'Extend concentrically after capture. Final travel reaches the Harrier seat.')
        if j==1:
            stage.angle=radians(43*side)
            stage.axis='Z'
            stage.drive.update({'rotation_axis':'y','end_deg':43*side})
        tube(stage,p,.041,.077,inner,outer-.0019,'satin',.0007)
        tube(stage,p,.041,.048,inner+.0001,outer, 'tungsten' if j else substance,.0006)
        tube(stage,p,.0484,.0505,outer-.0022,outer, 'reed' if j!=2 else 'seal',.00037)
        if j < 2:
            tube(stage,p,.052,.0545,outer-.0021,outer-.0003,'tungsten',.00041)
        if j==2:
            tube(stage,p,.0417,.044,.052,.069,'seal',.00051)
        if j:
            if j==1:
                for k in range(28):
                    d=rad(k,28,atan2(witness.y,witness.x)-side*radians(43))
                    t=Z.cross(d)
                    if k:
                        stage.box(p+d*.08612+Z*.065,(.0029,.014,.0014),
                                  'tungsten',.0004,0.,frame(t,Z))
                    else:
                        stage.box(p+d*.08664+Z*.0614,(.016,.0208,.0021),
                                  'orange',.0014,.0004,frame(t,Z))
                        stage.box(p+d*.08791+Z*.0615,(.004,.0175,.00037),
                                  'letter',.00043,0.,frame(t,Z))
            # Contrasting grooves on the bright cylindrical glands.
            for z in [.0555,.0576]:
                tube(stage,p,z,z+.00093,outer-.0021,outer-.00145,'tungsten',.00014)
            for k in range(28 if j==1 else 24):
                d=rad(k,28 if j==1 else 24,pi/36)
                t=Z.cross(d)
                stage.box(p+d*(outer-.00011)+Z*.0447,(.0043,.0045,.00084),
                          'satin' if k%4==0 else 'tyre',.00062,0.,frame(t,Z))
            continue
        # Directional index marks remain visible when the valve threads home.
        for k in range(24):
            d=rad(k,24,atan2(witness.y,witness.x))
            t=Z.cross(d)
            stage.box(p+d*.1009+Z*.061,(.004,.018 if k%3 else .023,.0015),
                      'tungsten',.0004,0.,frame(t,Z))
    # Eye-level locking triangles. Each comes to rest directly above a shaft stripe.
    a=witness*.146+p+Z*.0304
    base.box(a,(.036,.019,.014),'ink',.003,.00045,holder)
    base.tag('arrow',a+witness*.0073,.021,.012,holder)
    tube(base,p,.034,.040,.126,.145,'alloyDark',.00084)
    tube(base,p,.0343,.036,.143,.15,'bronze',.00031)
    tube(base,p,.037,.04085,.1445,.1488,substance,.00038)
    tube(visitor,p,-.041,-.034,.125,.145,'alloyDark',.00093)
    tube(visitor,p,-.040,-.037,.1445,.1488,substance,.00038)
    tube(visitor,p,-.036,-.0343,.143,.15,'bronze',.00031)
    for sign in SIDES:
        which=base if sign>0 else visitor
        for i in range(20):
            u=rad(i,20,pi/20)
            f=frame(Z.cross(u),Z)
            which.box(p+u*.145+Z*.0368*sign,(.014,.0068,.014),
                      'satin' if i%5 else substance,.00135,.0005,f)
            if i%5==0:
                which.bolt(p+u*.134+Z*.034*sign,-Z*sign,.0041,'chrome')
    # The lock line and the rotating index are seen obliquely in the macro camera.
    q=p+witness*.146-Z*.0304
    visitor.box(q,(.036,.019,.014),'black',.003,.00038,holder)
    visitor.tag('tip',q+witness*.0073,.022,.012,holder)


def wheel(key, p):
    # A real ten-sided drum. Each glyph has one tangent face, with no
    # dynamic textures, runtime fonts or offscreen viewports.
    b=rotor(key,p,HOST,'X',36.,'One decimal digit. Positive roll advances the value.')
    b.drive['degrees_per_digit']=36.
    for i in range(10):
        axis=Matrix.Rotation(-i*pi/5,3,'X')
        n=axis@(-Y)
        f=frame(X,axis@Z)
        b.box(p+n*.0298,(.0189,.02058,.0042),'dial',.00064,.00025,f)
        b.tag('digit'+str(i),p+n*.0321,.0115,.0159,f)
    b.shaft(p-X*.0098,p+X*.0098,.028,'reed',20)
    b.shaft(p-X*.0102,p+X*.0102,.021,'tungsten',16)


def metres(b, s, key, ink):
    center = V((s*.0795,-.190,.052))
    for suffix, offset in [('Tens',.0027),('Ones',.0234)]:
        wheel(key+suffix, center+X*offset)
    f=INSIDE
    # A deep casting with clear bores for the two rollers.
    b.box(center+Y*.041,(.149,.084,.013),'tungsten',.009,.0011,f)
    b.box(center-X*.042,(.065,.081,.068),'ink',.006,.0008,f)
    b.box(center+X*.056,(.037,.081,.068),'ink',.006,.0008,f)
    for end in SIDES:
        b.box(center+Z*(.038*end),(.143,.008,.071),'armor',.0016,.0006,f)
    b.box(center+Z*.041,(.126,.0059,.071),'tungsten',.0012,.0006,f)
    c=center-Y*.0375+X*.01305
    # The mask covers the unused drum faces. Counters are seen across
    # the optical axis from one fixed inspection lens.
    b.bezel(c,.053,.035,.006,.005,.003,'alloyDark',f,.00052)
    b.bezel(c-Y*.0031,.0454,.0268,.002,.0015,.0028,'satin',f,.00019)
    b.box(c-Y*.0026,(.0013,.024,.002),'black',0.,0.,f)
    b.box(c-X*.05565,(.059,.036,.009),ink,.003,.0007,f)
    b.box(c-X*.05565-Y*.0049,(.0545,.031,.003),'black',.003,.00038,f)
    b.tag(ink,c-X*.05565-Y*.0067,.044,.024,f)
    b.box(c+X*.044,(.036,.036,.009),'ink',.004,.0008,f)
    b.tag('limit',c+X*.0435-Y*.00485,.029,.014,f)
    for sign in SIDES:
        b.box(c-X*.013+Z*(.0304*sign),(.149,.024,.009),'armor',.004,.00084,f)
    for sign in SIDES:
        b.bolt(c+X*(sign*.066-.013)-Y*.0046+Z*.0308, -Y, .0041, 'satin', True)
    # Eight indexed divisions match the eight bands on Harrier. The
    # left stop is the scale origin and each end of travel is physical.
    q=c-X*.013+Z*.0303-Y*.005
    b.box(q,(.117,.018,.004),'black',.003,.00044,f)
    b.box(q-Y*.002,(.109,.012,.002),'glass',.001,.00022,f)
    start=q-X*.054-Y*.0033
    bar=Body(key+'Scale',start,HOST,'Scale local X by units received / 24.')
    bar.box(start+X*.054,(.108,.010,.0011),ink+'Pin',.0003,0.,f)
    for k in range(1,8):
        b.box(start+X*(.0135*k)-Y*.001,(.0015,.013,.0007),'black',0.,0.,f)
    q=c-X*.013-Z*.0292-Y*.0049
    b.box(q,(.127,.019,.002),'ink',.003,.00038,f)
    b.tag('line' if s>0 else 'line2',q-X*.017-Y*.0011,.078,.015,f)
    for i in range(3):
        b.box(q+X*(.033+i*.009)-Y*.0013,(.005,.010,.0016),ink,.001,.0002,f)


def below(b):
    # This little plate belongs to the active ring. While the ships are
    # closing, its tip reaches the stationary pair of registers above.
    p=V((0.,-.181,-.054))
    b.box(p,(.301,.079,.088),'tyre',.014,.002,INSIDE)
    for s in SIDES:
        q=V((s*.129,-.181,0.))
        b.shaft(q-Z*.09596,q-Z*.088,.014,'tungsten',16)
    b.box(p-Y*.045,(.297,.071,.011),'tungsten',.011,.001,INSIDE)
    p-=Y*.052
    b.box(p,(.279,.064,.006),'ivory',.009,.0008,INSIDE)
    b.box(p-Y*.0032+X*.091,(.079,.065,.005),'obscura',.008,.00071,INSIDE)
    b.tag('ship',p-Y*.00327-X*.041,.163,.0295,INSIDE)
    b.tag('01',p-Y*.006+X*.091,.053,.035,INSIDE)
    for x in SIDES:
        for z in SIDES:
            b.bolt(p+X*.14*x+Z*.022*z,-Y,.0038,'satin',True)
        b.box(p+X*.119*x+Z*.034,(.033,.009,.015),'orange',.002,.0004,INSIDE)
    q=p+Z*.036
    b.box(q,(.105,.019,.011),'ink',.002,.00043,INSIDE)
    b.tag('lock',q-Y*.00575,.036,.011,INSIDE)
    for s in SIDES:
        c=q+X*.034*s-Y*.0058
        b.box(c,(.022,.011,.002),'glass',.001,.00031,INSIDE)
    b.box(p+Z*.0401+Y*.051,(.198,.062,.012),'armor',.006,.00086)
    b.tag('datum',p+Z*.0464+Y*.051,.142,.024)
    # Physical target plate seen down the acquisition lens.
    p=V((0.,0.,-.071))
    b.box(p,(.216,.204,.048),'tungsten',.031,.0033)
    b.shaft(-Z*.09596,-Z*.091,.073,'tyre',24)
    b.box(p+Z*.024,(.207,.197,.007),'letter',.028,.00074)
    b.box(p+Z*.027,(.183,.182,.005),'obscura',.023,.0007)
    for x in SIDES:
        for y in SIDES:
            b.bolt(p+X*.086*x+Y*.083*y+Z*.027,Z,.0061,'tungsten',True)
    tube(b,p,.030,.034,.070,.079,'letter')
    tube(b,p,.030,.033,.046,.049,'reed',.00041)
    b.shaft(p+Z*.028,p+Z*.042,.021,'obscura',16)
    b.shaft(p+Z*.041,p+Z*.045,.015,'orange',16)
    b.shaft(p+Z*.044,p+Z*.0455,.008,'amber',16)
    for i in range(4):
        n=rad(i,4)
        t=Z.cross(n)
        b.box(p+n*.058+Z*.035,(.008,.056,.004),'orange' if i==1 else 'letter',.001,.00034,frame(t,n))
    b.tag('tip',p+Y*.028+Z*.038,.019,.014)
    for s in SIDES:
        rail(b,p+X*.088*s-Y*.070-Z*.006,p+X*.096*s-Y*.173-Z*.007,.008,'alloy','orange',10)


def sight(b):
    # The main sensor board sits on Halcyon's inner end plate.
    q=V((0,0,.038))
    b.turn(q,Z,[(.001,.023,'tungsten'),(.014,.031,'satin'),(.024,.037,'ink'),
             (.029,.042,'orange'),(.041,.042,'tungsten'),(.053,.045,'obscura')],'alloy',24)
    tube(b,q,.001,.005,.017,.024,'black',.00053,28)
    b.shaft(q+Z*.0007,q+Z*.002,.016,'glass',28)
    b.box(q+Z*.047,(.172,.156,.020),'ink',.018,.001)
    for x in SIDES:
        for y in SIDES:
            b.bolt(q+X*.067*x+Y*.061*y+Z*.036,-Z,.007,'tungsten',True)
    p=pose(VIEWS['ports']['position_m'])
    b.box(p-Y*.075+Z*.029,(.109,.064,.096),'tungsten',.009,.001,FRONT)
    b.shaft(p-Y*.075+Z*.029,p-Y*.075+Z*.08496,.018,'satin',16)
    b.turn(p,Y,[(-.033,.0108,'ink'),(-.031,.0108,'orange'),(-.017,.0096,'alloy'),
                 (-.006,.0096,'obscura'),(-.004,.007,'glass')],'glass',24)
    b.turn(p,Y,[(-.007,.0103,'satin'),(-.004,.0103,'work'),(-.0036,.0071,'black'),
                 (-.005,.0071,'black'),(-.007,.0103,'satin')],'satin',24,True,False)
    for s in SIDES:
        b.bolt(p-Y*.031+X*.043*s+Z*.03,Y,.0043,'chrome')
        c=pose(TASK[int(s>0)])
        n=(X*(s*.241)-Y*.058+Z*.002-c).normalized()
        t=Z.cross(n).normalized()
        f=frame(t,n.cross(t))
        b.box(c-n*.023,(.092,.052,.046),'ink',.010,.002,f)
        b.box(c-n*.004,(.088,.047,.009),'mist',.007,.001,f)
        b.box(c+n*.0007,(.072,.033,.003),'work',.004,.0004,f)
        b.shaft(c-n*.026,c-n*.026+Z*.04364,.019,'satin',16)
        a=V((s*.145,-.228,.087))
        mid=V((s*.232,-.377,.084))
        b.pipe([a,mid, c-n*.055+Z*.022, c-n*.026+Z*.015],.007,'tungsten',.052,10)
        b.pipe([a+X*.021*s,mid+X*.019*s,c+X*.023*s-n*.056+Z*.020,
                c+X*.023*s-n*.026+Z*.014],.005,'orange',.048,8)
        b.pipe([p-Y*.076+X*.035*s+Z*.043,V((s*.126,-.632,.071)),
                V((s*.203,-.571,.076)),c-n*.036+Z*.020],.006,'reed',.045,8)
        for u in [.34,.73]:
            b.box(a.lerp(mid,u)+X*.008*s,(.041,.013,.018),'armor',.003,.0007)
        b.box(mid,(.048,.029,.0195),'satin',.003,.001)
        b.bolt(mid-Z*.011,-Z,.006,'black',True)


def build():
    host=Body('Receiver',stage=HOST)
    arrival=Body('FlightPlate',stage=VISITOR)
    for side,key,ink in LINES:
        receiver(host,arrival,side,key,ink)
        metres(host,side,key,ink)
    above=Body('Acquisition',stage=HOST)
    sight(above)
    below(arrival)
    baffles(host,arrival)
    lock=Body('Verified', stage=VISITOR, motion='Two green witnesses after the sleeves have turned.')
    for sign in SIDES:
        lock.box((sign*.034,-.240,-.018),(.018,.009,.0016),'pilot',.001,0.,INSIDE)


def baffles(host, visitor):
    # Thin glare fences keep the upper target board out of the oblique
    # inspection shot. The opposing target remains visible head-on.
    for side,b in ((1,host),(-1,visitor)):
        p=V((0.,-.452,side*.078))
        b.box(p,(.472,.032,.031),'tungsten',.013,.00126)
        b.box(p+Z*side*.016,(.418,.023,.00392),'tyre',.004)
        b.box(p-Y*.016,(.429,.027,.008),'tyre',.005,.00082,INSIDE)
        for j in range(11):
            x=(j-5)*.0369
            b.box(p+X*x-Y*.020,(.033,.013,.003),'alloyDark' if j%5 else 'reed',.002,.00045,INSIDE)
            if j%5==0:
                b.bolt(p+X*x-Y*.021,-Y,.0045,'satin',True)
        for s in SIDES:
            b.box(p+X*s*.223,(.035,.028,.028),'ink',.005,.00049,INSIDE)
            q=p+X*s*.221+Y*.019
            b.shaft(q+Z*side*.014,q-Z*side*.008,.013,'armor',16)
    host.box((0.,-.379,.0877),(.487,.121,.012),'ink',.018,.00045)
    host.box((0.,-.384,.082),(.331,.052,.007),'tungsten',.012,.00048)
    for x in SIDES:
        p=V((x*.193,-.391,.082))
        host.bolt(p,-Z,.006,'satin',True)
