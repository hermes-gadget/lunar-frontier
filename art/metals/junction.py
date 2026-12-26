"""J01. A flush three-port turntable with circular saw cuts at the mating rails."""
from math import pi,tau,sin,cos,sqrt
import fabricate as fab
from fabricate import X,Y,Z,TOP,wall,Basis,part,bar,rod,hose,flex
from hatches import pipe_union,crest
from common import marker,pad,beacon,status,vent,panel_name,fence
from track import arrow
from metallurgy import control,contact,axis,placards,operator,lamps_on,arms,warning_panel


R=1.388
GAP=.006


def foundation():
    part('JunctionSaddle')
    for k in (-1,1):
        for j in (-1,1):
            x,y=k*1.906,j*1.902
            pad(x,y)
            for i in (-1,1):
                rod((x,y+i*.176,.236),(x-k*.71,y+i*.176,.498),.049,'iron',12)
                rod((x,y+i*.176,.236),(x-k*.304,y+i*.176,.351),.063,'graphite',12)
    TOP.radial((0,0,0),[(.539,.041),(.584,.069),(.536,.132),
               (.446,.181),(.446,.402),(.531,.471)],'iron',32)
    TOP.disc((0,0,.291),.453,.067,'bay',32)
    for k in (-1,1):
        TOP.plate((0,1.693*k,.467),(4.503,.264,.163),'blue',.043,.009)
        TOP.plate((1.936*k,0,.482),(.249,4.606,.219),'slate',.051,.007)
    TOP.plate((0,0,.558),(4.688,4.68,.196),'blue',.502,.021,8)
    TOP.plate((0,0,.638),(4.678,4.671,.076),'shadow',.492,.013,7)
    for k in (-1,1):
        for j in (-1,1):
            g=TOP.at(k*1.758,j*1.737)
            g.plate((0,0,.681),(1.028,1.074,.056),'graphite',.158,.009,5)
            for v in range(7):
                g.plate(((v-3)*.127,0,.717),(.088,.925,.036),'slate',.011,.004,1)
            g.studs(0,0,.733,.893,.889,.023,hero=True)
    for i in range(4):
        f=wall('x' if i%2==0 else 'y',-1 if i<2 else 1,2.338)
        f.plate((0,.551,0),(3.807,.242,.118),'iron',.046,.009)
        for k in [-1,1]:
            h=f.at(1.356*k,.555,.066)
            h.plate((0,0,0),(.826,.151,.057),'graphite',.032,.005)
            h.stripes(0,.003,.03,.679,.097,'saffron',7)
            for j in [-1,1]:
                h.stud(.367*j,0,.033,.016)
        f.plate((0,.548,.066),(1.721,.132,.046),'blue',.021,.005)
        f.label('J01',0,.552,.092,.073,'white',gap=.298,weight=.139)
        for k in [-1,1]:
            f.plate((.557*k,.563,.092),(.424,.044,.029),'bay',.007,.002,1)
    marker('RailLeft',(-2.5,0,1.05))
    marker('RailRight',(2.5,0,1.05))
    marker('RailBranch',(0,-2.5,1.05))
    marker('RailStation',(0,0,1.05))
    marker('LoadPad',(0,0,1.35))
    contact('TurnoutBase',(0,0,.428),(4.69,4.68,.756))
    contact('Drive',(0,1.806,1.423),(3.904,1.081,1.452))
    for k in [-1,1]:
        contact('Return'+('L' if k<0 else 'R'),(k*1.778,-1.667,1.064),(1.069,1.149,.872))


def curved_section(g,offset,profile,material,rotor):
    """Cut each axial fibre at its own radius. This keeps the rail ends concentric."""
    radius=R-GAP if rotor else R+GAP
    ends=[[],[]]
    for x,z in profile:
        x+=offset
        at=sqrt(radius*radius-x*x)
        ends[0].append(g.p(x,at if rotor else 2.5,z))
        ends[1].append(g.p(x,-at if rotor else at,z))
    a,b=(fab.ACTIVE.loop(ring) for ring in ends)
    fab.connect(a,b,material)
    fab.ACTIVE.face(a[::-1],material)
    fab.ACTIVE.face(b,material)


def switch_rail(g,port='Rotor'):
    rotor=port=='Rotor'
    for k in [-1,1]:
        curved_section(g,k*.41,[(-.078,.828),(.078,.828),(.078,.861),(.051,.883),
          (.023,.891),(.022,.957),(.042,.971),(.069,.982),(.067,1.032),
          (-.067,1.032),(-.069,.982),(-.042,.971),(-.022,.957),(-.023,.891),
          (-.051,.883),(-.078,.861)],'iron',rotor)
        curved_section(g,k*.41,[(-.069,1.026),(.069,1.026),(.069,1.044),(.057,1.05),
                                (-.057,1.05),(-.069,1.044)],'bright',rotor)
        curved_section(g,k*.173,[(-.031,.851),(.031,.851),(.031,.973),
                                 (-.031,.973)],'blue',rotor)
        curved_section(g,k*.173,[(-.019,.969),(.019,.969),(.019,.993),
                                 (-.019,.993)],'copper',rotor)
    lower=[(-.189,.768),(.189,.768),(.167,.913),(-.167,.913)]
    curved_section(g,0,lower,'chute',rotor)
    stations=[-.986,-.639,-.279,.0,.279,.639,.986] if rotor else [1.553,1.885,2.273]
    for i,y in enumerate(stations):
        p=g.at(0,y)
        p.plate((0,0,.761),(1.068,.196,.151),'slate',.031,.006)
        p.plate((0,0,.832),(1.042,.126,.048),'iron',.019,.004)
        p.plate((0,0,.934),(.264,.224,.087),'blue',.019,.004)
        if port=='Branch':
            part('BranchOut')
            arrow(p,-.061,0,.981,.122,.102,'aqua')
            part('BranchIn')
            arrow(p.at(0,0,0,pi),-.061,0,.981,.122,.102,'gold')
            part('JunctionSaddle')
        else:
            face=p.at(0,0,0,pi if port=='Left' else 0)
            arrow(face,0,0,.981,.142,.187,'orange')
        for k in [-1,1]:
            h=p.at(k*.317,0)
            h.plate((0,0,.856),(.088,.123,.068),'titanium',.012,.003)
            h.stud(0,0,.891,.019,hero=True)
            h=p.at(k*.497,0)
            h.plate((0,0,.856),(.061,.123,.068),'blue',.012,.003)
            h.stud(0,0,.891,.014)
    if not rotor:
        for k in [-1,1]:
            g.plate((k*.399,1.879,.728),(.212,1.063,.102),'iron',.029,.009)
            g.plate((k*.412,2.296,.714),(.249,.377,.131),'graphite',.021,.006)
            f=Basis(g.p(k*.519,1.919,0),k*g.v,g.n)
            f.plate((0,.779,0),(.962,.191,.071),'slate',.03,.005)
            f.plate((0,.797,.035),(.716,.073,.03),'bay',.017,.003)
            f.studs(0,.782,.038,.881,.101,.016)


def turntable():
    part('JunctionSaddle')
    TOP.rim((0,0,.719),1.554,1.393,.094,'graphite',76,.006)
    TOP.rim((0,0,.767),1.512,1.432,.026,'bright',76,.003)
    TOP.rim((0,0,.782),1.544,1.503,.043,'bay',76,.004)
    for j in range(60):
        a=tau*j/60
        # Keep the four mouths free of raised hardware.
        if min(abs(cos(a)),abs(sin(a)))<.414:
            continue
        h=TOP.at(0,0,0,a)
        h.stud(1.469,0,.784,.018,hero=True)
        h.plate((1.526,0,.811),(.036,.073,.024),'ink',.004,.001,1)
    switch_rail(TOP.at(0,0,0,pi/2),'Left')
    switch_rail(TOP.at(0,0,0,-pi/2),'Right')
    switch_rail(TOP.at(0,0,0,pi),'Branch')
    # Keep the platform, runner heads and center drive on one transforming mesh.
    axis('Turntable',(0,0,.693),'rotate','Y',
         'Hold at 0 for through traffic. Rotate to -PI/2 for +X to +Z or +PI/2 for -Z to +X. Carry the stopped sled at centre.',
         [-pi*.5,pi*.5])
    TOP.disc((0,0,.703),1.368,.048,'iron',72,.009)
    TOP.disc((0,0,.731),1.221,.036,'blue',72,.007)
    TOP.rim((0,0,.736),1.339,1.281,.029,'titanium',72,.005)
    TOP.rim((0,0,.741),1.271,1.193,.038,'saffron',72,.004)
    for k in [-1,1]:
        for j in range(16):
            a=pi*.5*k+(j-7.5)*.112
            f=TOP.at(0,0,0,a)
            f.plate((1.228,0,.761),(.073,.061,.011),'ink',.004,.001,1)
            f.plate((1.122,0,.766),(.127,.071,.061),'graphite',.011,.002,1)
            f.stud(1.119,0,.797,.019,hero=True)
        for i in range(7):
            x=(i-3)*.203
            f=TOP.at(x,k*.701)
            f.plate((0,0,.776),(.162,.198,.06),'slate',.024,.005)
            f.plate((0,0,.812),(.108,.119,.026),'iron',.013,.004)
        TOP.plate((0,k*.894,.759),(.791,.161,.039),'graphite',.027,.005)
        face=TOP.at(0,k*.893,.78,pi if k>0 else 0)
        face.label('INDEX',0,.006,0,.078,'white',gap=.371,weight=.144)
    switch_rail(TOP.at(0,0,0,-pi/2))


def route_lights():
    """One fixed lamp mesh per port. The reservation is visible throughout indexing."""
    for slot,heading,letter,tone in [('RouteThrough',0,'B','aqua'),
                                     ('RouteLeft',pi,'A','lilac'),
                                     ('RouteBranch',-pi*.5,'C','gold')]:
        for side in [-1,1]:
            part('JunctionSaddle')
            a=heading+side*(.516 if slot=='RouteBranch' else .53)
            h=TOP.at(0,0,0,a)
            h.plate((1.683,0,.768),(.246,.426,.144),'iron',.049,.007)
            h.plate((1.679,0,.84),(.196,.363,.047),'rubber',.036,.006)
            # A second indication, outside the directional placard, stays visible
            # from eye height when a loaded sled occludes the inner ring.
            f=TOP.at(0,0,0,heading).at(2.148,1.084*side)
            f.plate((0,0,.926),(.434,.133,.393),'slate',.019,.005)
            f.plate((0,0,1.113),(.604,.184,.108),'blue',.032,.006)
            f.plate((0,0,1.153),(.559,.153,.047),'rubber',.026,.004)
            control(slot,'Show ring and outboard strips for reserved port '+letter+'.')
            for k in [-1,0,1]:
                h.plate((1.678,.102*k,.872),(.133,.076,.041),tone,.018,.004)
            f.plate((0,0,1.19),(.508,.107,.078),tone,.018,.004)
            f.plate((.263,0,1.145),(.055,.107,.153),tone,.015,.003)


def machinery():
    part('JunctionDrive')
    # Front service trunk carries the encoder, controller and two field selectors.
    f=wall('y',1,1.967)
    f.plate((0,1.238,0),(3.407,1.139,.616),'blue',.146,.015,6)
    f.plate((0,1.661,-.031),(3.477,.367,.734),'linen',.091,.019,5)
    f.plate((0,1.822,-.029),(3.492,.118,.716),'iron',.039,.009)
    f.plate((0,1.888,-.035),(3.297,.057,.644),'shadow',.024,.006)
    for k in [-1,1]:
        q=f.at(k*1.029,1.245,.309)
        q.plate((0,0,0),(1.09,.936,.064),'slate',.083,.013)
        q.plate((0,0,.043),(1.022,.891,.063),'shell',.067,.009)
        q.studs(0,0,.078,.93,.797,.021,hero=True)
        q.handhold(k*.417,0,.081,.49,.094,.018,'orange',True)
        if k>0:
            panel_name(q,-.049,.043,.073,'J01','ROUTING',.631,.574)
            status(q,-.043,-.312,.081,'Junction',.511)
            part('JunctionDrive')
        else:
            vent(q,.029,.114,.073,.684,.462,6)
            warning_panel(q.at(.034,-.271,.094),'ROTATION')
    operator(f.at(0,1.362,.322),'Junction','SORT / MERGE','blue',('LINE','BRANCH'),(7,4))
    part('JunctionDrive')
    # Full-height clutch housings with fixed grip rails on the branch corners.
    for k in [-1,1]:
        g=TOP.at(k*1.813,-1.799,.721)
        g.plate((0,0,.093),(.851,.827,.232),'graphite',.127,.016)
        g.radial((0,0,0),[(.36,.161),(.391,.223),(.383,.472),(.347,.516),
                 (.301,.539),(.251,.54)],'linen',32)
        g.disc((0,0,.376),.393,.109,'bay',32)
        g.rim((0,0,.544),.302,.218,.073,'slate',32)
        g.disc((0,0,.547),.219,.048,'graphite',24)
        arms(g,.258,.581,10,.017)
        g.disc((0,0,.577),.144,.041,'titanium',18)
        g.disc((0,0,.603),.061,.038,'iron',8)
        fence((k*1.369,-2.257),(k*2.036,-2.257),.705)
        h=wall('y',-1,2.191,k*1.818)
        h.plate((0,1.043,0),(.401,.206,.093),'blue',.039,.008)
        h.label('CLUTCH',0,1.049,.049,.05,'white',gap=.24,weight=.144)
        f=wall('x',k,2.186)
        for j in [-1,1]:
            f.plate((k*j*1.783,.965,0),(.516,.279,.083),'slate',.031,.005)
            vent(f,k*j*1.783,.961,.041,.432,.229,4)
        g=TOP.at(k*1.978,1.752,.704)
        g.plate((0,0,.401),(.471,.791,.804),'graphite',.078,.012,5)
        g.plate((0,0,.764),(.512,.825,.252),'linen',.041,.007,4)
        g.plate((0,0,.874),(.517,.834,.076),'bay',.037,.008)
        for i in range(5):
            x=.081*(i-2)
            g.plate((x,0,.931),(.052,.629,.044),'slate',.011,.004,1)
    # Encoder and service covers inside the trunk stay outside the rotating cut.
    face=wall('y',-1,-1.655)
    face.plate((0,1.127,0),(3.068,.712,.061),'slate',.054,.009)
    for k in [-1,1]:
        h=face.at(k*.961,1.124,.034)
        h.plate((0,0,0),(1.067,.608,.047),'blue',.052,.007)
        h.studs(0,0,.026,.958,.521,.018,hero=True)
        vent(h,0,.009,.031,.792,.361,5)
        h.plate((0,-.226,.039),(.491,.039,.032),'bay',.009,.002)
    g=face.at(0,1.129,.033)
    g.plate((0,0,0),(.764,.612,.054),'graphite',.079,.007)
    g.studs(0,0,.028,.636,.499,.017)
    g.disc((0,0,.057),.265,.077,'iron',32)
    g.rim((0,0,.102),.242,.179,.049,'titanium',32)
    g.disc((0,0,.107),.174,.034,'blue',20)
    g.label('J01',0,.012,.129,.077,'white',gap=.196,weight=.141)
    for j in range(10):
        h=g.at(0,0,.134,tau*j/10)
        h.stud(.213,0,0,.014,hero=True)
    g=TOP.at(.991,1.931,1.921)
    g.disc((0,0,.043),.167,.108,'graphite',24)
    beacon(.991,1.931,2.001,'Junction')
    marker('StatusLamp',(.991,1.931,2.235))
    lamps_on('Junction')
    part('JunctionDrive')
    h=wall('x',1,2.254,1.713,.978)
    h.plate((0,0,0),(.574,.39,.129),'blue',.048,.011)
    h.plate((0,0,.057),(.519,.345,.066),'shell',.041,.006)
    for k in [-1,1]:
        pipe_union(h,.109*k,-.021,.096,.063,'bay' if k>0 else 'mint')
    h.label('BUS',0,.103,.092,.047,'ink',gap=.277)
    marker('PowerPort',h.p(0,0,.153))
    # Guarded selector route diagram is visible from a vehicle or building camera.
    g=TOP.at(-.286,1.961,1.937,pi)
    g.plate((0,0,0),(1.718,.536,.051),'graphite',.076,.007)
    g.studs(0,0,.027,1.594,.434,.015,hero=True)
    g.line((-.599,-.083),(.599,-.083),.028,.041,'white')
    g.line((0,-.083),(0,.179),.028,.041,'white')
    for x,label in [(-.686,'B'),(.694,'A')]:
        g.label(label,x,-.084,.031,.1,'saffron',weight=.149)
    g.label('C',.121,.149,.031,.094,'saffron',weight=.148)
    g.rim((0,-.083,.039),.092,.061,.016,'iron',20,.001)
    g.disc((0,-.083,.047),.051,.019,'mint',18,.002)


def build():
    foundation()
    turntable()
    placards('Junction',True)
    route_lights()
    machinery()
