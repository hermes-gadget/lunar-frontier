"""Helios R04 survey reserve. Model exterior only, in Blender metres."""
from legacy import *

ART = Path(__file__).resolve().parent
DELIVERY = ART.parents[1] / 'assets/field_generator'
STAGE = Path('/tmp/lf-art/field_generator')
SOCKET = V((.24, .92, .76))
FACE = V((-.13, .87, 1.06))
BEACON = V((0., .13, 1.75))
GAUGES = []
PADS = []
for key, pos in [('PowerPort', SOCKET), ('OperatorPanel', FACE),
                 ('StatusLamp', BEACON), ('OperatorStand', V((-.13, 1.72, 0.)))]:
    ANCHORS[key] = godot(pos)


def pigments():
    surfaces()
    old = images['stencil']
    sampler = next(n for n in materials['stencil'][0].node_tree.nodes if n.type == 'TEX_IMAGE')
    sampler.image = images['stencil'] = bpy.data.images.load(str(ART / 'maps/helios_plates.png'))
    LABELS.clear()
    LABELS.update(json.loads((ART / 'maps/helios_plates.json').read_text()))
    bpy.data.images.remove(old)
    mat('ash', '26313a', .51, .436, 'enamel', .723)
    mat('edge', '4e5d64', .73, .343)
    mat('shield', 'cb8c52', .769, .366, 'blanket', .839, normal=.731)
    mat('bake', '88573c', .802, .451, 'blanket', .721, normal=.697)
    mat('hot', 'ff9e31', .092, .286, strength=2.8)
    mat('flare', 'ffbb4c', .037, .29, strength=4.15)
    mat('readout', '8af7ef', .041, .298, strength=1.78)
    for key, (material, _) in materials.items():
        if not material.name.startswith('LF_'):
            material.name = 'LF_Helios_' + key


def datum(s):
    return V((s * .561, -.118, 0.))


def frame_and_pads():
    b = Module('Carrier')
    # Four low composite pads, separated from the truss by a fluted boot.
    for s in SIDES:
        for t in SIDES:
            p = V((s * .721, t * .686, 0.))
            PADS.append(godot(p))
            b.turn(p, Z, [(0., .159, 'seal'), (.016, .188, 'loam'), (.044, .188, 'steel'),
                 (.054, .178, 'ash'), (.06, .156, 'steel'), (.067, .107, 'granite'),
                 (.088, .098, 'seal'), (.094, .083, 'alloy'), (.105, .093, 'worn'),
                 (.124, .093, 'seal'), (.133, .078, 'worn'), (.147, .086, 'worn'),
                 (.156, .099, 'steel'), (.167, .091, 'worn'), (.192, .091, 'worn'),
                 (.205, .111, 'orange'), (.23, .111, 'ink'), (.238, .131, 'steel'),
                 (.267, .131, 'ash')], 'granite', 20)
            for j in range(6):
                d = rad(j, 6, pi/6)
                b.bolt(p + d * .141 + Z * .066, Z, .012, 'alloy')
                b.beam(p + d * .123 + Z * .07, p + d * .083 + Z * .113, .018, .017, 'armor', .002)
            b.box(p + Z * .272, (.327, .29, .079), 'worn', .053, .008)
            b.beam(p + Z * .267, V((s*.561, t*.321, .318)), .083, .064, 'steel', .005)
    b.bezel((0., 0., .365), 1.872, 1.762, .183, .148, .153, 'ash', PLAN, .012)
    b.bezel((0., 0., .414), 1.906, 1.796, .107, .138, .168, 'worn', PLAN, .012)
    b.bezel((0., 0., .294), 1.884, 1.765, .031, .065, .138, 'steel', PLAN, .005)
    for s in SIDES:
        q = datum(s)
        b.box(q + Z * .376, (.646, 1.417, .145), 'granite', .132, .008)
        b.box(q + Z * .45, (.673, 1.294, .047), 'edge', .128, .008)
        for t in SIDES:
            p = V((.646*s, .605*t, .477))
            b.box(p, (.348, .125, .047), 'steel', .016, .003)
            b.tag('step', p + Z*.0248, .175, .042, PLAN if t<0 else frame(-X,-Y))
            for j in SIDES:
                b.bolt(p + V((j*.136, 0., .024)), Z, .013, 'ink', True)
        p = V((.939*s, 0., .359))
        for i in range(9):
            q = p + Y*(i-4)*.106
            b.box(q, (.069,.018,.021), 'seal', .006,.002,side(s))
        for t in SIDES:
            q = V((s*.956, t*.612,.41))
            b.box(q, (.224,.108,.022), 'orange', .019,.003,side(s))
            ringposts(b,q+X*s*.013,side(s),.16,.06,.009)
        p = V((s*.636, .898, .384))
        b.box(p, (.354,.117,.042), 'armor', .019,.004,FRONT)
        b.box(p+Y*.021, (.32,.083,.014), 'seal', .011, .002,FRONT)
        for i in range(4):
            q = p + X*(i-1.5)*.066 + Y*.031
            b.prism(q,[(-.014-s*.018,-.03),(.014-s*.018,-.03),
                       (.014+s*.018,.03),(-.014+s*.018,.03)],.009,'sand',FRONT,.001)
        for j in SIDES:
            b.bolt(p+X*j*.152+Y*.03,Y,.009,'alloy')
    b.box((0., .543, .357), (1.087,.588,.175), 'ash',.094,.013)
    b.box((0.,-.263, .377), (.694,1.027,.183),'granite',.058,.009)
    for x in [-.786,-.435,0.,.435,.786]:
        b.bolt(V((x,-.891,.397)), -Y,.012,'steel',True)
    b.tag('heritage', (0., .8998, .412), .581,.045, FRONT)
    p = V((0.,-.9,.388))
    b.box(p,(.716,.153,.029),'granite',.021,.003,INSIDE)
    b.tag('serial',p-Y*.016,.279,.114,INSIDE)
    for j in SIDES:
        q = p+X*j*.239-Y*.017
        b.box(q,(.13,.074,.018),'edge',.01,.002,INSIDE)
        for x in SIDES:
            b.bolt(q+X*x*.038-Y*.011,-Y,.015,'alloy',True)
    return b


def radiator_bank(b, s):
    p = datum(s)
    b.turn(p, Z, [(.443,.267,'granite'),(.475,.306,'steel'),(.501,.311,'ash'),
        (.529,.303,'bake'),(.532,.264,'bake'),(.553,.241,'seal'),(.572,.196,'steel'),
        (.583,.172,'night'),(1.337,.172,'ash'),(1.369,.203,'edge'),(1.414,.207,'ash'),
        (1.441,.182,'seal'),(1.452,.13,'bake')], 'ash', 36)
    for h in (.612, .72, 1.246, 1.333):
        b.turn(p+Z*h, Z, [(-.019,.166,'edge'), (-.012,.193,'steel'), (.008,.193,'granite'),
                            (.013,.167,'ash')], 'ash', 24, caps=False)
    # The swept, notched blades share a dark finish. Only their faceted
    # grazing edges pick up a narrow highlight from the low Sun.
    for j in range(18):
        u = rad(j, 18, pi/18)
        f = frame(u,Z)
        rise = .087*(.62*u.x*s - .82*u.y)
        shape = [(.154,.595),(.207,.559),(.264,.557),(.338,.637),
                 (.35,.685),(.35,.762),(.343,.776),(.343,1.14+rise),
                 (.351,1.161+rise),(.351,1.298+rise),(.314,1.382+rise),
                 (.233,1.458+rise),(.198,1.452),(.155,1.378)]
        b.prism(p, shape, .018, 'ash', f,.0031)
        b.prism(p, [(.34,.786),(.347,.795),(.347,1.13+rise),(.34,1.137+rise)],
                .021, 'edge', f,.0012)
        # Deep channels of an extrusion, grouped into three asymmetric tiers.
        for z0,z1,r in [(.638,.774,.226),(.795,1.13+rise,.226),(1.157+rise,1.304+rise,.226)]:
            b.box(p+u*r+Z*(z0+z1)*.5,(.025,z1-z0,.028),'black',.004,.0014,f)
        if j % 3 == 0:
            b.box(p+u*.35+Z*.708, (.011,.049,.025), 'brass',.002,.001,f)
            b.bolt(p+u*.355+Z*.708,u,.006,'steel')
    b.turn(p, Z, [(1.403,.142,'seal'),(1.46,.179,'steel'),(1.477,.187,'edge'),
        (1.499,.173,'seal'),(1.507,.169,'worn'),(1.537,.167,'worn'),
        (1.557,.138,'steel'),(1.559,.112,'ash'),(1.552,.104,'ink')], 'ash', 32)
    ringbolt(b,p+Z*1.556,Z,.126,8,.01,'edge',pi/8)
    b.tag('heat',p+Z*1.553,.175,.042,frame(-X,-Y))
    for t in SIDES:
        # Braided straps terminate in the fixed side sills. No moving parts.
        lug = p + V((s*.288,t*.361,.46))
        b.box(lug, (.107,.122,.065),'steel',.017,.003)
        b.bolt(lug+Z*.034,Z,.015,'ink',True)
        b.pipe([lug+Z*.024,lug+Z*.135,p+V((s*.387,t*.28,.709)),p+V((s*.387,t*.232,1.0))],
               .022,'steel',.092,10)
    guard = p+X*s*.387
    # A folded grab rail protects the outer bank without covering its silhouette.
    b.pipe([guard+Y*.232+Z*.942,guard+Y*.21+Z*1.289,
            guard+Y*.124+Z*1.412,guard-Y*.124+Z*1.412,
            guard-Y*.21+Z*1.289,guard-Y*.232+Z*.942],.024,'orange',.064,12)
    for t in SIDES:
        q = guard + Y*t*.232
        b.turn(q,Z,[(.884,.024,'granite'),(.931,.032,'black'),(.953,.033,'alloy'),
                   (.972,.032,'brass'),(.99,.031,'granite'),(1.014,.028,'ink')],'ink',12)
    q = guard+Z*1.146
    b.box(q,(.477,.161,.049),'granite',.041,.005,side(s))
    b.box(q+X*s*.025,(.456,.142,.016),'worn',.033,.003,side(s))
    b.tag('code',q+X*s*.034,.206,.089,side(s))
    for t in SIDES:
        a = q+Y*t*.161+X*s*.035
        b.bolt(a,X*s,.016,'steel',True)
    # The protective rails key into the retaining bands above the markings.
    for t in SIDES:
        a = guard+Y*.214*t+Z*1.212
        b.shaft(a-Z*.024,a+Z*.024,.032,'ash',12)
        b.shaft(a-Z*.006,a+Z*.011,.033,'steel',12)


def wrapped_spine(b):
    # Copper thermal fabric and its captive hems are distinct from the frame.
    b.box((0.,-.067,.98),(.37,.963,1.073),'granite',.076,.014)
    for t in SIDES:
        p = V((0., .419 if t > 0 else -.553, .971))
        f = facing(t)
        b.bezel(p,.339,1.001,.026,.021,.018,'bake',f,.002)
        shroud(b, p, f, .311,.978,.035,'shield',20,13,.008,13*t)
        b.box(p+Z*.474+f[2]*.036,(.333,.026,.04),'steel',.005,.002,f)
        for k in SIDES:
            b.bolt(p+X*k*.139+Z*.474+f[2]*.058,f[2],.008,'edge')
        for j in SIDES:
            b.box(p+X*j*.161+f[2]*.01,(.02,.923,.031),'bake',.006,.002,f)
        for k in range(4):
            q = p + Z*(k-1.5)*.221 + f[2]*.046
            b.box(q,(.349,.024,.019),'bake',.003,.0015,f)
            for j in SIDES:
                b.bolt(q+X*.145*j+f[2]*.011,f[2],.009,'steel')
    shroud(b, (0.,-.141,1.514), PLAN, .311,.661,.026,'shield',17,13,.009,97)
    for t in SIDES:
        b.box((.168*t,-.045,1.519),(.027,.823,.031),'steel',.006,.003)
    # A broader insulated back gives arrival from the opposite direction its own read.
    b.box((0.,-.615,.942), (1.298,.174,.856),'ash',.075,.011)
    for s in SIDES:
        f = INSIDE
        q = V((s*.325,-.704,.939))
        shroud(b, q, f, .608,.776,.037, 'shield',21,19,.008,22+s)
        b.bezel(q-Y*.012,.624,.794,.061,.022,.039,'bake',f,.005)
        for j in SIDES:
            a = q+X*j*.176-Y*.067
            b.box(a,(.034,.804,.024),'edge',.006,.002,f)
            for t in SIDES:
                c = a+Z*t*.314
                b.box(c,(.049,.099,.027),'granite',.008,.002,f)
                b.bolt(c-Y*.016,-Y,.013,'alloy')
        for j in SIDES:
            q1 = q+Z*j*.329-Y*.078
            b.beam(q1-X*.29,q1+X*.29,.018,.022,'titanium',.002)
        p = V((s*.709,-.698, .922))
        b.box(p, (.12,.905,.205), 'edge',.031,.007,f)
        b.box(p-Y*.092,(.101,.891,.032),'worn',.021,.003,f)
        for h in (-.376,.0,.376):
            b.bolt(p-Y*.11+Z*h,-Y,.016,'steel',True)
        b.pipe([p+Z*.337,p+Z*.337-X*s*.015-Y*.119,
            p+Z*.227-X*s*.015-Y*.164,p-Z*.217-X*s*.015-Y*.164,
            p-Z*.34-X*s*.015-Y*.111,p-Z*.34],.024,'orange',.072)
        for t in SIDES:
            anchor = p+Z*.309*t-Y*.135-X*s*.015
            b.shaft(anchor-Y*.018,anchor+Y*.033,.033,'black',12)
        # Sloped support at the rear of each upper rim.
        b.pipe([p+Z*.384,p+Z*.493,datum(s)+V((s*.096,-.368,1.553)),
                datum(s)+V((s*.092,-.219,1.57)),datum(s)+V((s*.081,-.093,1.493))],
                .026,'steel',.089,12)
        b.shaft(p+Z*.369,p+Z*.449,.04,'ash',12)
    b.box((0.,-.795,.916), (.762,.223,.032),'ash',.023,.003,INSIDE)
    b.tag('codew', (-.204,-.812,.918), .235,.102,INSIDE)
    b.tag('wattsw', (.126,-.812,.918), .298,.082,INSIDE)
    ringposts(b,V((0.,-.813,.916)),INSIDE,.698,.165,.011)
    for s in SIDES:
        b.beam((s*.386,-.721,.949),(s*.351,-.789,.916),.054,.083,'steel')


def cabinet(b):
    p = V((0.,.509,.876))
    b.box(p,(1.028,.901,.483),'edge',.091,.014,FRONT)
    b.box(p+Y*.139,(1.063,.887,.273),'worn',.083,.017,FRONT)
    b.box((0.,.782,.799),(.989,.642,.041),'seal',.062,.008,FRONT)
    b.box((0.,.804,.799),(.962,.612,.035),'ash',.049,.006,FRONT)
    for s in SIDES:
        a = V((s*.463,.826,.789))
        for h in [-.222,0.,.222]:
            b.bolt(a+Z*h,Y,.012,'alloy',True)
        q = V((s*.525,.532,.889))
        b.box(q,(.336,.548,.025),'granite',.041,.004,side(s))
        b.box(q+X*s*.015,(.309,.519,.02),'bone',.034,.003,side(s))
        ringposts(b,q+X*s*.027,side(s),.254,.439,.013,True)
        b.tag('closed',q+X*s*.026+Z*.128,.215,.047,side(s))
        for j in range(4):
            pos = q+X*s*.027+Z*(j*.05-.137)
            b.box(pos,(.225,.032,.041),'steel',.009,.003,side(s))
        # A cast, captive handle on each cheek. The power lead stays clear.
        q = V((s*.542,.701,.808))
        b.pipe([q+Z*.25,q+X*s*.091+Z*.25,q+X*s*.124+Z*.20+Y*.053,
            q+X*s*.124-Z*.202+Y*.053,q+X*s*.091-Z*.25,q-Z*.25],.028,'orange',.039,12)
        for t in SIDES:
            a = q+Z*t*.25
            b.shaft(a-X*s*.036,a+X*s*.042,.043,'ash',12)
            b.shaft(a+X*s*.031,a+X*s*.058,.037,'steel',12)
            r = q+X*s*.124+Y*.053+Z*.142*t
            b.turn(r,Z,[(-.024,.029,'granite'),(-.019,.031,'black'),
                (.01,.032,'steel'),(.021,.031,'granite'),(.025,.029,'ink')],'ink',12)
    # The machinery designation can be read above a connected power lead.
    b.box((0.,.774,1.203),(1.029,.209,.054),'ash',.047,.006,FRONT)
    b.box((0.,.803,1.203),(1.014,.192,.032),'bone',.043,.005,FRONT)
    b.tag('wing',(.378,.82,1.204),.141,.151,FRONT)
    b.tag('code',(.148,.82,1.207),.241,.096,FRONT)
    b.tag('name',(-.224,.82,1.204),.398,.076,FRONT)
    for s in SIDES:
        b.bolt((s*.46,.821,1.198),Y,.012,'steel',True)
    b.box((0.,.494,1.329),(.981,.428,.039),'seal',.078,.008)
    b.box((0.,.489,1.356),(.955,.417,.049),'worn',.074,.007)
    b.box((0.,.48,1.382),(.799,.205,.017),'ash',.035,.003)
    b.tag('field',(0.,.478,1.392),.654,.075,frame(-X,-Y))
    ringposts(b,V((0.,.487,1.38)),PLAN,.731,.273,.016,True)
    # The upper cover visually ties the panel to the sealed rear block.
    for s in SIDES:
        q = V((s*.294,.358,1.384))
        b.pipe([q,q+Z*.075,V((s*.278,.214,1.516)),V((s*.225,.061,1.522)),
                V((s*.155,-.012,1.49))],.026,'steel',.066,12)
        b.turn(q,Z,[(-.03,.038,'seal'),(.001,.047,'ink'),(.023,.045,'orange'),
            (.036,.039,'steel'),(.042,.035,'edge')],'edge',14)
    couple('PowerPort',SOCKET,FRONT,'power')
    b.box((.24,.826,1.051),(.368,.086,.022),'seal',.011,.002,FRONT)
    b.tag('wattsw',(.24,.839,1.051),.256,.061,FRONT)
    b.box((.24,.823,.556),(.344,.148,.021),'granite',.014,.003,FRONT)
    b.tag('service',(.24,.835,.55),.212,.048,FRONT)
    for s in SIDES:
        b.bolt((.24+.141*s,.833,.548),Y,.012,'steel')
    # The ring and insulating wrap are continuous around all four sides.
    q = V((-.197,.834,.818))
    b.box(q,(.477,.556,.033),'edge',.048,.005,FRONT)
    b.box(q+Y*.016,(.452,.535,.024),'seal',.045,.004,FRONT)
    ringposts(b,q+Y*.03,FRONT,.385,.451,.01,True)
    q = V((-.197,.863,.922))
    b.turn(q,Y,[(-.016,.149,'granite'),(.0,.156,'steel'),(.009,.151,'steel'),
        (.018,.139,'brass'),(.021,.133,'black'),(.019,.129,'seal')],'seal',36)
    b.tag('dial',q+Y*.020,.257,.257,FRONT)
    needle = V((-.48,0.,.877)).normalized()
    # Reserve a separate bevel batch for the emissive pointer, so the black
    # output surrounds never inherit glowing edges from a shared cutter.
    b.beam(q+Y*.025-needle*.027,q+Y*.025+needle*.099,.009,.005,'hot',.0013,up=Y)
    b.turn(q,Y,[(.021,.028,'edge'),(.026,.027,'alloy'),(.033,.018,'ash')],'ash',18)
    b.bolt(q+Y*.036,Y,.009,'alloy')
    b.tag('grid',(-.197,.864,.741),.162,.026,FRONT)
    # Seven separate inserts indicate output. A powered but unloaded unit has
    # only the thin continuity witness lit. The thermal pointer is independent.
    for j in range(7):
        p = V((-.197+(3-j)*.049,.869,.685))
        b.box(p,(.043,.075,.016),'edge',.006,.001,FRONT)
        b.box(p+Y*.008,(.036,.065,.009),'night',.004,0,FRONT)
        lamp = Module('Output%02d'%(j+1),p+Y*.014,motion='Visible from the first watt of this 50 W band.')
        lamp.box(lamp.origin,(.031,.057,.006),'hot',.004,.001,FRONT)
        GAUGES.append(lamp.name)
    b.tag('index',(-.197,.864,.614),.343,.042,FRONT)
    q = V((.036,.842,.907))
    b.box(q,(.027,.238,.019),'seal',.006,.002,FRONT)
    line = Module('Continuity',q+Y*.011,motion='Output relay enabled.')
    line.box(line.origin,(.013,.192,.008),'readout',.003,.001,FRONT)
    b.box((0.,.812,.493),(.74,.058,.045),'ink',.014,.003,FRONT)
    for x in (-.284,0.,.284):
        b.box((x,.838,.496),(.155,.017,.01),'steel',.005,.002,FRONT)


def crown(b):
    p = BEACON
    b.turn(p, Z, [(-.261,.108,'ash'),(-.187,.135,'steel'),(-.16,.135,'worn'),
          (-.142,.115,'seal'),(-.138,.083,'edge'),(-.129,.076,'orange'),(-.106,.077,'ash'),
          (-.076,.07,'steel'),(-.071,.091,'edge'),(-.058,.093,'ash'),(-.049,.073,'bake'),
          (.042,.073,'ash'),(.049,.093,'steel'),(.063,.093,'worn'),(.078,.077,'ash'),
          (.079,.054,'seal')],'ash',20)
    ringbolt(b,p-Z*.155,Z,.118,6,.008,'steel')
    for i in range(4):
        v = rad(i,4,pi/4)*.081
        b.shaft(p+v-Z*.064,p+v+Z*.058,.0065,'steel',8)
    tip = Module('StatusLamp',p,motion='Beacon visible only under load. Slow continuous pulse.')
    tip.shaft(p-Z*.051,p+Z*.047,.077,'flare',24)
    tip.socket = ('status',p,Z)


def build():
    frame_and_pads()
    shell = Module('ThermalShell')
    for s in SIDES:
        radiator_bank(shell,s)
    wrapped_spine(shell)
    crown(shell)
    panel = Module('OperatorPanel',FACE)
    panel.socket = ('service',FACE,Y)
    cabinet(panel)
