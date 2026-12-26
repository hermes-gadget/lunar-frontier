"""P09. Twin vacuum-jacketed accumulators around a pair of expansion stages."""
from math import cos,sin,tau,pi
from random import Random
import fabricate as fab
from fabricate import TOP,part,wall,Basis,X,Y,Z,V,rod,bar,flex,hose
from common import marker,beacon,status,vent,panel_name
from metallurgy import control,axis,contact,operator,saddle,lamps_on,warning_panel,arms
from hatches import pipe_union

TANK_X=1.539
TANK_Y=1.275


def stencil(g,word,x,y,z,height,tone,gap=.2,weight=.144):
    """Separate crossing ink strokes by a fraction of a millimetre at close range."""
    width=.67
    run=(width+gap)*height
    start=x-(run*len(word)-height*gap)*.5
    for i,glyph in enumerate(word):
        if glyph==' ':
            continue
        layer=0
        for polyline in fab.LETTERS[glyph].split('/'):
            points=[(start+i*run+int(polyline[j])*height*width/6,
                     y+(int(polyline[j+1])/9-.5)*height)
                    for j in range(0,len(polyline),2)]
            for a,b in zip(points,points[1:]):
                g.line(a,b,z+.00013*layer,height*weight,tone)
                layer+=1


def rime(g,r,z,w,seed):
    """Broken surface of deposited frost around a cold collar."""
    rng=Random(seed)
    count=36
    phases=[tau*i/count for i in range(count)]
    lo=[rng.uniform(-.74,.25) for i in phases]
    hi=[rng.uniform(-.26,.75) for i in phases]
    prev=None
    for i in range(5):
        pts=[]
        for j,a in enumerate(phases):
            height=z+w*[-.52+lo[j],-.36+lo[j],.03,.36+hi[j],.52+hi[j]][i]
            rr=r+[-.008,.006,.013,.007,-.008][i]+rng.uniform(-.003,.004)
            pts.append(g.p(rr*cos(a),rr*sin(a),height))
        loop=fab.ACTIVE.loop(pts)
        if prev:
            fab.connect(prev,loop,'hoar' if i in (2,4) else 'frost',False)
        prev=loop


def vessel(side):
    x=side*TANK_X
    t=TOP.at(x,TANK_Y)
    oxygen=side<0
    color,light,key,gas=('oxy','oxy_light','ColdOxygen','LOX') if oxygen else (
                          'hydro','hydro_light','ColdHydrogen','LH2')
    y=TANK_Y
    part('ColdVessels')
    t.plate((0,0,.825),(1.173,1.085,.261),'graphite',.177,.014,6)
    t.plate((0,0,.931),(1.155,1.076,.134),'slate',.17,.012,5)
    t.studs(0,0,1.002,.906,.829,.027,hero=True)
    t.disc((0,0,1.091),.481,.238,'iron',28,.011)
    t.disc((0,0,1.164),.513,.129,'blue',30,.008)
    t.radial((0,0,0),[(.329,1.117),(.417,1.229),(.468,1.334),(.482,1.459),
             (.482,3.172),(.459,3.301),(.413,3.391),(.322,3.456),
             (.216,3.518),(.165,3.528),(.165,3.631)],'perlite',34)
    # Welds and visible foil edging retain independent colour on both sides.
    for z in [1.589,2.793]:
        t.disc((0,0,z),.49,.052,'bright',32,.004)
        t.disc((0,0,z),.495,.024,'iron',32,.003)
    t.disc((0,0,2.184),.486,.811,color,34,.007)
    for z in [1.412,2.981]:
        t.disc((0,0,z),.515,.161,'graphite',32,.006)
        t.disc((0,0,z),.524,.067,'satin',32,.005)
        for a in [-1.32,-.373,.324,1.258,2.188,3.675,4.331,5.067]:
            h=t.at(0,0,z,a)
            h.plate((.527,0,0),(.043,.094,.163),'slate',.016,.003)
            h.plate((.539,0,0),(.048,.06,.062),color,.009,.002)
    t.disc((0,0,3.151),.493,.105,color,32,.004)
    t.disc((0,0,3.333),.456,.088,'satin',32,.005)
    t.disc((0,0,3.566),.237,.114,'blue',26,.006)
    t.rim((0,0,3.624),.238,.145,.053,'bright',24,.003)
    arms(t,.199,3.65,8,.016)
    rime(t,.49,1.715,.059,189+side)
    rime(t,.451,3.359,.053,216+side)
    rime(t,.239,3.56,.077,563+side)
    # Flat saddle for the process identity, plus a compact manual override.
    f=wall('y',1,1.747,-x)
    f.plate((0,2.177,-.033),(.783,.681,.147),'iron',.089,.009)
    f.plate((0,2.187,.038),(.759,.642,.067),'blue',.073,.007)
    f.plate((0,2.238,.077),(.697,.439,.041),color,.047,.005)
    stencil(f,gas,0,2.246,.099,.222,'white')
    f.studs(0,2.181,.077,.689,.56,.016,hero=True)
    f.plate((0,1.938,.091),(.561,.074,.048),'rubber',.009,.003)
    control(key,'Show '+gas+' service bar and neck rings while filling this product.')
    f.plate((0,1.938,.119),(.491,.042,.026),light,.009,.003)
    t.disc((0,0,3.042),.516,.04,light,32,.003)
    t.disc((0,0,1.356),.509,.031,light,32,.002)
    part('ColdVessels')
    q=f.at(0,1.439,.038)
    q.plate((0,0,0),(.367,.381,.114),'slate',.041,.006)
    q.disc((0,0,.08),.15,.093,'iron',22,.005)
    q.rim((0,0,.123),.133,.083,.034,'bright',22,.002)
    q.disc((0,0,.127),.081,.041,'rubber',16,.003)
    q.disc((0,0,.148),.056,.024,color,8,.002)
    rime(q,.131,.103,.027,696+side)
    marker('OxygenValve' if oxygen else 'HydrogenValve',q.p(0,0,.171))
    # A caged external level tube and two bright retaining braces.
    sx=x+side*.605
    rod((sx,y,1.354),(sx,y,3.064),.067,'chute',14)
    for a in [1.426,2.997]:
        bar((x+.437*side,y,a),(sx+side*.051,y,a),.149,.184,'graphite',.023,.005)
        TOP.disc((sx,y,a),.099,.17,'iron',16,.004)
    for j in range(9):
        z0=1.622+j*.14
        TOP.disc((sx,y,z0),.079,.084,color if j<6 else 'slate',14,.002)
    f=wall('x',side,abs(sx)+.078,side*y)
    f.plate((0,2.19,0),(.256,1.319,.042),'graphite',.032,.005)
    f.plate((0,2.198,.019),(.17,1.247,.042),'rubber',.023,.004)
    for i in range(10):
        f.plate((-.025,1.674+.115*i,.047),(.079,.087,.026),
                color if i<7 else 'slate',.011,.002,1)
        f.line((.024,1.664+.115*i),(.069,1.664+.115*i),.046,.009,'white')
    # Cryogenic transfer elbow, foam insulation and short runs of bright lagging.
    flex([(x,y,3.594),(x,y,3.781),(x,y-.063,3.942),
          (x,y-.204,4.019),(x,.749,4.019),(x,.391,3.975),(x,.286,3.837),
          (x,.286,3.503)],.111,'frost',14,4)
    for n in range(4):
        h=wall('y',1,.75+.093*n,-x,4.017)
        h.disc((0,0,0),.126,.053,color if n in (0,3) else 'bright',18,.003)
    # The vessel ears sit on their own catch plates, away from the sled corridor.
    for j in [-1,1]:
        px=x+side*j*.365
        rod((px,y+.251,1.042),(px,y+.251,1.389),.045,'brass',10)
        TOP.disc((px,y+.251,1.126),.067,.107,'slate',12,.002)


def vane(frame,a,radius,side):
    """A twisted, swept turbine blade with a thick root and thin outer lip."""
    prev=None
    for step in range(6):
        t=step/5
        f=frame.at(0,0,0,a+side*(.29*t+.12*t*t))
        x=radius*(.278+.694*t)
        w=radius*(.056+.047*t)
        rise=.042-.017*t
        width=.013-.006*t
        loop=fab.ACTIVE.loop(f.p(x,w*k,side*k*rise+width*j) for k,j in
                             [(-1,-1),(1,-1),(1,1),(-1,1)])
        if prev:
            fab.connect(prev,loop,'satin',True)
        else:
            fab.ACTIVE.face(loop[::-1],'satin')
        prev=loop
    fab.ACTIVE.face(prev,'bright')


def turbine(side):
    """Opposed horizontal turbines expose blade motion behind fixed fragment guards."""
    primary=side>0
    y=1.697 if primary else 1.692
    z=2.364 if primary else 2.161
    r=.544 if primary else .416
    count=13 if primary else 11
    f=wall('y',side,y,0,z)
    key='ColdImpeller' if primary else 'ColdBooster'
    part('ColdDrive')
    f.disc((0,0,-.311),r+.179,.563,'graphite',36,.013)
    f.rim((0,0,-.06),r+.197,r+.068,.19,'perlite',36,.009)
    f.rim((0,0,.013),r+.17,r+.039,.169,'iron',36,.006)
    f.disc((0,0,-.036),r+.041,.106,'chute',36,.008)
    f.disc((0,0,.014),r+.026,.029,'void',32,.002)
    f.rim((0,0,.099),r+.112,r+.022,.152,'blue',40,.005)
    f.rim((0,0,.155),r+.168,r+.095,.072,'satin',40,.005)
    f.rim((0,0,.181),r+.105,r+.035,.034,'graphite',40,.003)
    arms(f,r+.135,.192,16,.014)
    control('ColdPulse','Illuminate expansion stages and frost line while cooling.')
    f.rim((0,0,.124),r+.031,r+.013,.053,'cryogen',36,.003)
    f.rim((0,0,.211),r+.077,r+.057,.016,'cryogen',36,.002)
    axis(key,f.p(0,0,.099),'rotate','Z',
         'Rotate around local Z at '+('2.13' if primary else '-2.87')+' rad/s during cooling.')
    h=f.at(0,0,.099)
    for i in range(count):
        vane(h,tau*i/count,r,side)
    h.disc((0,0,-.053),r*.982,.016,'rad',36,.002)
    h.rim((0,0,.001),r*.991,r*.934,.087,'satin',36,.003)
    h.radial((0,0,0),[(r*.333,-.054),(r*.36,-.026),(r*.359,.043),
             (r*.281,.077),(r*.177,.087)],'iron',22)
    h.disc((0,0,.082),r*.206,.016,'bay',22,.002)
    h.disc((0,0,.092),r*.156,.016,'bright',10,.002)
    h.disc((0,0,.105),r*.089,.021,'blue',6,.002)
    for j in range(5):
        g=h.at(0,0,0,j*tau/5)
        g.plate((r*.297,0,.067),(.061,.031,.031),
                'orange' if j==0 else 'titanium',.008,.002)
    part('ColdDrive')
    # Three stationary radial hoops stand in front of the visible rotor.
    for j in range(3):
        g=f.at(0,0,.245,tau*j/3+.484)
        g.plate((r*.641,0,0),(r*.876,.044,.041),'perlite',.009,.002)
        g.plate((r*.817,0,.018),(.104,.047,.022),'orange',.004,.002)
        g.plate((r+.045,0,-.028),(.093,.083,.079),'slate',.018,.003)
        g.disc((r+.042,0,.011),.026,.017,'bright',8,0)
    for factor in [.247,.654,1.025]:
        f.rim((0,0,.239),r*factor,r*factor-.014,.022,'perlite',32,.002)
    marker('ColdStage' if primary else 'ReturnStage',f.p(0,0,.264))


def drive():
    part('ColdDrive')
    for k in [-1,1]:
        h=TOP.at(0,k*1.267)
        h.plate((0,0,.816),(1.961,1.106,.198),'graphite',.119,.015)
        h.plate((0,0,1.134),(1.787,1.029,.686),'blue',.087,.011)
        h.plate((0,0,1.557),(1.657,1.011,.374),'iron',.079,.011)
        h.plate((0,-.302*k,2.357),(1.472,.391,1.563),'slate',.072,.011)
        for j in [-1,1]:
            g=TOP.at(j*.803,k*1.089)
            g.plate((0,0,2.319),(.234,.629,1.803),'blue',.049,.009)
            g.plate((0,0,3.142),(.279,.664,.159),'shadow',.039,.005)
            p=wall('y',k,1.733,j*.799,2.287)
            p.plate((0,0,0),(.14,1.555,.13),'graphite',.031,.007)
            p.handhold(0,.039,.077,.818,.107,.021,'orange',True)
            for i in [-1,1]:
                p.stud(0,i*.651,.069,.021,hero=True)
    # The wet ends sit above the shared through-track and clear a full T01 load.
    TOP.plate((0,-.111,3.267),(4.021,1.67,.285),'blue',.163,.019,6)
    TOP.plate((0,-.111,3.426),(3.977,1.647,.146),'perlite',.14,.013,5)
    for k in [-1,1]:
        f=wall('x',k,1.943,0,3.221)
        f.plate((0,0,0),(1.894,.409,.181),'graphite',.066,.009)
        f.plate((0,0,.101),(1.267,.259,.082),'teal',.027,.005)
        f.label('P09',0,.014,.145,.144,'white',gap=.261,weight=.153)
        for j in [-1,1]:
            f.stud(.838*j,.008,.094,.027,hero=True)
            for i in range(3):
                f.plate((j*(.324+i*.098),0,.148),(.06,.117,.034),'ice',.009,.002)
        g=TOP.at(k*1.511,.281)
        g.disc((0,0,3.54),.21,.131,'graphite',20,.005)
        g.disc((0,0,3.61),.188,.073,'bright',20,.004)
        arms(g,.157,3.65,8,.013)
    contact('ColdBridge',(0,0,3.292),(4.144,1.946,.432))
    f=wall('y',1,1.736)
    operator(f.at(0,1.232,.051),'Cold','CRYO PUMP','teal',('FLOW','TEMP'),(8,3))
    part('ColdDrive')
    for k in [-1,1]:
        h=f.at(k*.637,1.237,.052)
        h.plate((0,0,0),(.436,.652,.166),'slate',.068,.009)
        vent(h,0,.069,.086,.354,.374,5)
        h.plate((0,-.198,.091),(.288,.074,.041),'bay',.009,.002)
        h.studs(0,.002,.085,.336,.571,.016)
    f.plate((0,3.286,-.255),(1.891,.477,.775),'graphite',.079,.011)
    f.plate((0,3.298,.103),(1.932,.411,.117),'perlite',.053,.008)
    f.plate((0,3.301,.153),(1.817,.315,.069),'teal',.039,.006)
    stencil(f,'P09 / CRYOPLANT',0,3.357,.191,.113,'white',gap=.257)
    status(f,0,3.203,.189,'Cold',.636)
    part('ColdDrive')
    TOP.plate((0,.581,3.527),(.511,.519,.091),'iron',.081,.008)
    beacon(0,.669,3.558,'Cold')
    marker('StatusLamp',(0,.669,3.792))
    lamps_on('Cold')
    turbine(1)
    turbine(-1)


def recuperator(k):
    """Plate stack and copper return bends behind the wet ends."""
    x=k*1.522
    y=-1.242
    g=TOP.at(x,y)
    part('ColdRadiators')
    g.plate((0,0,.853),(1.218,1.076,.314),'slate',.111,.012,4)
    g.plate((0,.072,1.269),(1.139,.938,.566),'blue',.094,.011,4)
    g.plate((0,.073,1.497),(1.181,.981,.164),'perlite',.077,.009,4)
    g.plate((0,0,2.033),(.867,.792,1.094),'graphite',.073,.013,4)
    for i in range(9):
        z=1.601+.111*i
        g.plate((0,0,z),(1.097,1.039,.041),'satin',.059,.004)
        g.plate((0,0,z+.034),(.978,.942,.047),'rad',.056,.004)
    for j in [-1,1]:
        for s in [-1,1]:
            x1=x+j*.488
            y1=y+s*.439
            rod((x1,y1,1.537),(x1,y1,2.678),.031,'bright',10)
            TOP.disc((x1,y1,2.601),.053,.132,'iron',8,.003)
        f=wall('y',-1,1.75,x+.328*j)
        f.plate((0,2.08,0),(.109,1.09,.063),'slate',.029,.006)
        f.plate((0,2.038,.032),(.057,.683,.014),'bay',.009,.002)
        for w in [-1,1]:
            f.stud(0,2.073+w*.481,.039,.017,hero=True)
    g.plate((0,0,2.61),(1.156,1.089,.196),'perlite',.081,.011,5)
    g.plate((0,0,2.732),(1.082,1.012,.114),'teal',.063,.008)
    f=wall('y',-1,1.752,x,2.081)
    panel_name(f,0,0,.044,'P09','EXPANDER',.493,.47)
    h=wall('x',k,2.071,k*y)
    h.plate((0,1.264,0),(.721,.396,.124),'graphite',.057,.006)
    h.studs(0,1.261,.064,.629,.291,.017,hero=True)
    for j in [-1,1]:
        pipe_union(h,j*.172,1.258,.07,.088,'brick' if j>0 else 'mint')
    for j in range(4):
        z=1.636+j*.222
        # Each pair of alternating channels returns through a U bend at the outer face.
        flex([(x+k*.468,y+.091,z),(k*2.192,y+.091,z),
              (k*2.265,y+.091,z+.047),(k*2.246,y+.091,z+.101),
              (x+k*.477,y+.091,z+.114)],.039,'copper',10,3)
    g.plate((0,0,2.887),(.741,.658,.347),'graphite',.081,.008)
    g.plate((0,0,3.035),(.779,.719,.144),'titanium',.059,.008)
    f=wall('y',-1,1.649,x,2.927)
    f.plate((0,0,0),(.589,.224,.104),'teal',.021,.003)
    f.stripes(0,0,.054,.492,.104,'saffron',5)
    # Flexible thermal loop from each heat sink to its supply collar.
    flex([(x,-.902,2.862),(x,-.742,3.337),(x,-.541,3.657),
          (x,-.179,3.713),(x,.014,3.59),(x,.084,3.426)],.071,'copper',12,4)
    for i in range(3):
        f=wall('y',1,-.47+i*.108,-x,3.676+.019*i)
        f.disc((0,0,0),.083,.053,'iron',14,.002)
    h=wall('y',-1,1.744,0,1.131)
    if k>0:
        h.plate((0,0,.059),(1.398,.57,.083),'shell',.057,.009)
        h.studs(0,0,.105,1.301,.481,.019)
        h.plate((0,.092,.1),(1.261,.239,.056),'teal',.036,.004)
        h.label('P09',0,.103,.131,.131,'white',gap=.309,weight=.127)
        warning_panel(h.at(0,-.114,.111),'PRESSURE',.731,.126)


def heat_wing(k):
    """Aft-facing dark heat rejectors, with individual ceramic shutters and pipes."""
    x=1.235*k
    g=Basis((x,-.924,4.245),X,V((0,sin(.669),cos(.669)))).at(0,0,0,-k*.15)
    part('ColdRadiators')
    g.plate((0,0,0),(2.059,2.477,.111),'graphite',.059,.009,4)
    g.frame((0,0,.061),(2.083,2.494,.081),(1.914,2.338),
            'iron',.046,.024,.005,3)
    g.frame((0,0,-.061),(2.083,2.494,.081),(1.914,2.338),
            'perlite',.046,.024,.005,3)
    for j in [-1,1]:
        h=g.at(j*.977,0,.088)
        h.plate((0,0,0),(.061,2.425,.046),'satin',.009,.002)
        for p in [-1,1]:
            h.plate((0,p*1.098,.016),(.066,.193,.039),'bay',.005,.001)
            h.stud(0,p*.932,.026,.013)
            g.plate((j*.978,p*1.098,-.104),(.092,.206,.051),'bay',.008,.003)
        # Direct conduction to an exposed axial heat pipe along each wing.
        rod(g.p(j*.627,-1.156,-.105),g.p(j*.627,1.116,-.105),.033,'copper',10)
        for p in [-1,0,1]:
            g.plate((j*.627,.965*p,-.112),(.13,.106,.079),'iron',.014,.002)
    for i in range(14):
        y=(i-6.5)*.163
        for side in [-1,1]:
            p=g.at(side*.469,y,.097)
            h=Basis(p.o,p.u,p.v*.948-p.n*.318)
            h.plate((0,0,0),(.896,.149,.044),'rad',.009,.002,1)
            h.plate((0,-.043,.019),(.878,.017,.015),'iron',.002,.001,1)
            g.plate((.451*side,y,-.065),(.86,.118,.032),'blue',.009,.002,1)
    g.plate((0,0,.143),(.077,2.379,.047),'slate',.013,.003)
    for j in range(10):
        g.stud(0,(j-4.5)*.249,.167,.014)
    g.plate((0,1.19,0),(1.854,.093,.249),'perlite',.019,.006)
    for j in [-1,1]:
        g.plate((j*.638,1.19,0),(.169,.097,.253),'bay',.014,.004)
    f=Basis(g.p(0,0,-.127),-g.u,g.v)
    f.plate((0,0,0),(.176,2.347,.083),'iron',.022,.006)
    f.plate((0,0,.039),(.104,2.057,.036),'slate',.013,.003)
    for j in [-1,1]:
        f.plate((0,j*.948,.062),(.087,.146,.024),'bay',.012,.003)
    for j in [-1,1]:
        bar((k*1.48,-1.202+j*.227,2.909),
            g.p(k*(.311+.184*j),-.617,-.129),.098,.11,'iron',.013,.002)
    for j in [-1,1]:
        # Rear support stays also break up the repeated view from the operator side.
        p=g.p(.631*j,.599,-.13)
        q=(x+j*.591,-.639,3.449)
        rod(p,q,.042,'slate',10)
        rod(q,V(q)*.61+V(p)*.39,.056,'bright',12)
    contact('HeatWing'+('L' if k<0 else 'R'),(x,-.924,4.245),(2.432,2.041,2.42))


def build():
    saddle('Cold')
    drive()
    for k in [-1,1]:
        vessel(k)
        recuperator(k)
        heat_wing(k)
