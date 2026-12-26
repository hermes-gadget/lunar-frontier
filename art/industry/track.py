"""Rack, adjustable pedestal and the magnetic four-wheel shuttle."""
from math import pi,tau,cos,sin
from fabricate import X,Y,Z,V,TOP,Basis,wall,rod,bar,hose,part
from common import marker,moving,crest,status


def arrow(g,x,y,z,length,width,color):
    w=width/2
    g.ink([(x-w,y-length*.5),(x,y),
           (x+w,y-length*.5),(x+w,y),(x,y+length*.5),(x-w,y)],z,color)


def rail_run(g,length,freestanding):
    """Extrude each steel rail in a single run. Gauge 0.82, head width 0.137."""
    # A flat steel head carries the tyre. Guide flanges run to either side.
    for side in [-1,1]:
        axis=g.at(side*.41)
        f=Basis(axis.o,axis.u,axis.n)
        profile=[(-.075,.839),(.075,.839),(.079,.856),(.063,.877),
                 (.027,.887),(.019,.963),(.048,.979),(.067,.985),
                 (.067,1.026),(.058,1.036),(-.058,1.036),(-.067,1.026),
                 (-.067,.985),(-.048,.979),(-.019,.963),(-.027,.887),
                 (-.063,.877),(-.079,.856)]
        f.patch(profile,0,length,'iron')
        f.patch([(-.069,1.025),(.069,1.025),(.069,1.044),(.057,1.05),
                 (-.057,1.05),(-.069,1.044)],0,length,'bright')
        g.plate((side*.179,0,.911),(.061,length,.135),'graphite',.009,.004,1)
        g.plate((side*.179,0,.985),(.033,length-.011,.021),'copper',.005,.002,1)
        g.plate((side*.489,0,.841),(.047,length-.019,.069),'slate',.011,.003,1)
        for y in [-(length/2-.114),length/2-.114]:
            axis.plate((0,y,.939),(.069,.202,.062),'titanium',.009,.003,1)
            axis.plate((0,y,.907),(.093,.061,.033),'bay',.007,.002,1)
    g.plate((0,0,.807),(.375,length,.139),'chute',.017,.004,1)
    g.plate((0,0,.906),(.302,length,.084),'slate',.011,.004,1)
    count=5 if freestanding else 11
    spacing=length/count
    for i in range(count):
        y=(i-(count-1)/2)*spacing
        g.plate((0,y,.794),(1.026,.128,.109),'iron',.024,.005,2)
        g.plate((0,y,.961),(.275,spacing-.041,.031),'graphite',.02,.004,2)
        if i%2==0:
            for k in [-1,1]:
                arrow(g,0,y+k*.061,.978,.086,.182,'orange')
        else:
            g.plate((0,y,.982),(.072,.176,.019),'titanium',.014,.003,1)
            g.plate((0,y,.992),(.032,.112,.009),'rubber',.009,.001,1)
        for s in (-1,1):
            axis=g.at(.328*s,y)
            axis.plate((0,0,.862),(.087,.119,.054),'titanium',.016,.003,1)
            axis.stud(0,0,.89,.019,hero=True)
            if not freestanding:
                g.plate((s*.37,y,.688),(.177,.204,.147),'graphite',.021,.004,1)
    for s in [-1,1]:
        f=Basis(g.p(.507*s,0,0),g.v*s,g.n)
        n=2 if freestanding else 4
        for i in range(n):
            y=(i-(n-1)/2)*length/n
            f.plate((y,.841,.002),(.497,.112,.041),'blue',.016,.003,1)
            f.plate((y,.842,.023),(.238,.048,.014),'bay',.009,.002,1)
            f.stripes(y,.842,.032,.189,.039,'white',4)
            for j in (-1,1):
                f.stud(y+j*.192,.844,.023,.013)


def rail():
    part('RailSpan')
    rail_run(TOP,2,True)
    moving('RailSupport',(0,0,.746),'Optional local Y extension about crown to fit terrain. Keep span at Y 1.05.')
    TOP.plate((0,0,.681),(.793,.411,.141),'blue',.044,.009)
    TOP.plate((0,0,.615),(.544,.266,.05),'titanium',.033,.006)
    TOP.plate((0,0,.571),(.337,.278,.066),'graphite',.021,.006)
    TOP.plate((0,0,.337),(.173,.194,.499),'iron',.017,.006)
    TOP.plate((0,0,.471),(.238,.221,.186),'linen',.021,.005)
    TOP.plate((0,0,.431),(.241,.228,.043),'bay',.009,.003)
    TOP.plate((0,0,.0565),(.907,.404,.113),'graphite',.069,.012,3)
    TOP.plate((0,0,.116),(.846,.374,.058),'shadow',.046,.006)
    TOP.studs(0,0,.148,.682,.244,.026,hero=True)
    for s in (-1,1):
        bar((s*.321,0,.145),(s*.07,0,.423),.089,.077,'slate',.012,.003)
        rod((s*.319,0,.134),(s*.319,0,.638),.024,'iron',12)
        rod((s*.319,0,.137),(s*.319,0,.297),.039,'bright',12)
    marker('RailStart',(0,-1,1.05))
    marker('RailEnd',(0,1,1.05))


def axle(y,name):
    z=1.145
    moving(name,(0,y,z),'Local X roll = −distance / 0.095 radians for travel toward −Z.')
    rod((-.503,y,z),(.503,y,z),.039,'iron',14)
    for s in [-1,1]:
        f=wall('x',s,.41,s*y,z)
        f.radial((0,0,0),[(.063,-.096),(.084,-.086),(.107,-.082),(.109,-.073),
                 (.095,-.061),(.095,.061),(.109,.073),(.107,.082),(.072,.087),
                 (.065,.092)],'titanium',26)
        f.rim((0,0,0),.0951,.089,.091,'rubber',24)
        f.disc((0,0,.089),.061,.039,'iron',18)
        f.disc((0,0,.117),.042,.028,'orange',12)
        f.stud(0,0,.134,.024,hero=True)
        for i in range(6):
            a=i*tau/6
            f.disc((.049*cos(a),.049*sin(a),.108),.007,.009,'bright',8,0)


def sled():
    part('ShuttleCradle')
    TOP.plate((0,0,1.229),(.624,1.389,.142),'blue',.089,.014,5)
    TOP.plate((0,0,1.302),(.933,1.41,.083),'iron',.055,.011)
    TOP.plate((0,0,1.334),(.782,1.129,.032),'graphite',.035,.006)
    # An amber double arrow and corner marks are exposed on the empty return.
    for s in (-1,1):
        arrow(TOP,0,.113*s,1.353,.209,.367,'saffron')
        for k in (-1,1):
            TOP.plate((.322*s,.429*k,1.348),(.036,.136,.006),'orange',.008,.001)
        TOP.plate((s*.461,0,1.369),(.166,1.294,.208),'graphite',.052,.009)
        TOP.plate((s*.465,0,1.456),(.178,1.132,.179),'shell',.039,.009)
        TOP.plate((s*.47,0,1.544),(.107,.736,.041),'blue',.027,.007)
        TOP.plate((s*.471,0,1.561),(.048,.564,.019),'aqua',.011,.003)
        g=wall('x',s,.548)
        g.plate((0,1.381,0),(.737,.215,.053),'bay',.036,.006)
        g.plate((0,1.381,.029),(.507,.151,.019),'shell',.022,.005)
        g.label('LIFT',.028,1.389,.041,.067,'ink',gap=.253,weight=.147)
        crest(g,-.157,1.388,.042,.085,'bay')
        g.studs(0,1.382,.031,.64,.126,.013)
        g.plate((0,1.225,-.019),(.661,.143,.083),'blue',.027,.006)
        for j in range(9):
            g.plate(((j-4)*.064,1.232,.022),(.028,.089,.017),'iron',.007,.002,1)
        for k in (-1,1):
            y=k*.482
            g.plate((y,1.401,-.009),(.156,.201,.081),'slate',.033,.006)
            g.plate((y,1.396,.036),(.117,.139,.023),'chute',.022,.004)
            g.plate((y,1.397,.054),(.037,.093,.032),'bright',.008,.002,1)
            rod((s*.298,y,1.149),(s*.298,y,1.293),.043,'iron',14)
            rod((s*.298,y,1.201),(s*.298,y,1.283),.057,'graphite',12)
        front=wall('y',s,.658)
        front.plate((0,1.373,0),(.96,.235,.16),'linen',.045,.011)
        front.plate((0,1.374,.075),(.842,.148,.054),'graphite',.033,.006)
        front.plate((0,1.503,0),(.749,.049,.175),'orange',.015,.004)
        front.plate((0,1.279,.089),(.579,.076,.079),'iron',.019,.005)
        front.label('T01',0,1.387,.104,.064,'white',gap=.293,weight=.139)
        for i in (-1,1):
            front.plate((i*.287,1.381,.102),(.149,.048,.027),'task' if s==1 else 'gold',.009,.003)
            front.stud(i*.39,1.381,.108,.012)
            front.handhold(i*.404,1.502,.034,.128,.083,.012,'iron')
    axle(.482,'SledFrontRoller')
    axle(-.482,'SledRearRoller')
    marker('LoadPad',(0,0,1.35))
    marker('TrackContact',(0,0,1.05))
