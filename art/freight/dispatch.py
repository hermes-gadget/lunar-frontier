"""A04 road exchange. The Tern presents one bay to the parallel through line."""
from math import pi
from fabricate import X,Y,Z,TOP,wall,part,bar,rod,flex,Basis
from common import marker,status,beacon,vent,panel_name
from hatches import pipe_union
from metallurgy import contact,operator,control,warning_panel,lamps_on
from track import rail_run,arrow
from cold import stencil
import rig

WEST=-4.223
EAST=4.304
GATES=5.558


def deck():
    """Flush hardstanding with forward chevrons, two nose marks and jack witness marks."""
    part('Apron')
    lane=rig.LANE_X
    TOP.plate((0,0,.002),(8.987,12,.004),'graphite',.096,0,3)
    for i in range(8):
        x=(i-3.5)*1.119
        for j in range(10):
            y=(j-4.5)*1.198
            TOP.plate((x,y,.005),(1.108,1.186,.004),'parking' if i<6 else 'slate',.024,0,1)
            for k in [-1,1]:
                TOP.disc((x+k*.498,y+k*.531,.007),.017,.003,'chute',6,0)
    for k in [-1,1]:
        x=lane+2.348*k
        TOP.line((x,-5.81),(x,5.81),.009,.072,'lane')
        TOP.line((x+.071*k,-5.81),(x+.071*k,5.81),.009,.027,'white')
        for i in range(13):
            y=(i-6)*.89
            TOP.line((x-.233*k,y-.249),(x-.233*k,y+.249),.009,.064,'white')
        for j in [-1,1]:
            h=TOP.at(lane+k*2.779,1.74*j)
            h.disc((0,0,.008),.366,.003,'graphite',16,0)
            h.rim((0,0,.011),.278,.243,.002,'lane',16,0)
            h.line((-.153,0),(.153,0),.012,.021,'white')
            h.line((0,-.153),(0,.153),.012,.021,'white')
        for i in [-1,0,1]:
            y=4.699+i*.327
            arrow(TOP,lane+1.674*k,y,.012,.254,.571,'white')
            arrow(TOP,lane+1.674*k,y-9.626,.012,.254,.571,'lane')
        # Sensor index for both chassis lengths on the same centre datum.
        for y,m in [(3.779,'lane'),(2.638,'white')]:
            TOP.line((lane+k*.696,y),(lane+k*2.025,y),.012,.083,m)
            TOP.line((lane+k*.696,y-.121),(lane+k*.696,y+.123),.012,.069,m)
    h=TOP.at(lane,0)
    h.label('A04',0,-4.722,.012,.558,'white',gap=.231,weight=.144)
    h.label('DEPART',0,4.728,.012,.369,'white',gap=.241,weight=.139)
    h.label('H8',0,3.782,.012,.247,'lane',gap=.309,weight=.141)
    h.label('S6',0,2.638,.012,.247,'white',gap=.309,weight=.141)
    for k in [-1,1]:
        h.line((0,k*.803),(0,k*2.301),.011,.047,'white')
    h.rim((0,0,.009),.628,.571,.004,'white',28,0)
    h.rim((0,0,.011),.411,.366,.003,'lane',24,0)
    h.line((-.211,0),(.211,0),.012,.049,'white')
    h.line((0,-.211),(0,.211),.012,.049,'white')
    h=TOP.at(1.905,0,0,pi*.5)
    h.line((-5.801,-.191),(5.801,-.191),.012,.039,'lane')
    h.line((-5.801,.191),(5.801,.191),.012,.039,'lane')
    for k in [-1,1]:
        h.stripes(4.29*k,0,.013,2.941,.287,'lane',11)
    h.label('KEEP CLEAR',0,0,.013,.221,'lane',gap=.218,weight=.144)
    for k in [-1,1]:
        for j in [-1,1]:
            g=TOP.at((2.145 if k>0 else -3.718),j*5.779)
            g.plate((0,0,.045),(.44,.279,.081),'graphite',.054,.006)
            g.plate((0,0,.081),(.326,.147,.037),'rubber',.031,.003)
            control('DispatchGuide','Steady cyan guide lamps when the approach is open.')
            g.plate((0,0,.102),(.266,.108,.038),'guide',.021,.004)
            part('Apron')


def rail():
    part('ApronTrack')
    x=rig.RAIL_X
    g=TOP.at(x)
    rail_run(g,12,False)
    for k in [-1,1]:
        g.plate((k*.348,0,.592),(.17,11.794,.158),'blue',.027,.005)
        g.plate((k*.348,0,.669),(.211,11.813,.064),'satin',.012,.003)
    for i in range(7):
        h=g.at(0,(i-3)*1.865)
        h.plate((0,0,.071),(1.082,.39,.127),'slate',.039,.005)
        h.plate((0,0,.122),(.895,.307,.099),'perlite',.044,.005)
        h.plate((0,0,.421),(.207,.187,.564),'iron',.026,.004)
        h.plate((0,0,.635),(1.057,.217,.169),'graphite',.021,.005)
        h.plate((0,0,.679),(1.078,.213,.073),'bay',.02,.002)
        for j in [-1,1]:
            bar(h.p(j*.431,0,.612),h.p(.083*j,0,.208),.086,.082,'blue',.006,.002)
            h.stud(j*.368,.064,.176,.022)
    for k in [-1,1]:
        # Low side sill stays under the H8 lift table even when fully deployed.
        h=TOP.at(2.563,k*2.741)
        h.plate((0,0,.122),(.313,5.297,.212),'graphite',.051,.006)
        h.plate((0,0,.211),(.277,5.204,.118),'perlite',.048,.006)
        for i in range(7):
            a=h.at(0,(i-3)*.736)
            a.plate((0,0,.278),(.183,.469,.063),'blue',.027,.004)
            a.plate((0,0,.313),(.121,.308,.019),'bay',.009,.002)
        # Approach identity plates sit at the inner side, away from the moving sled.
        p=TOP.at(2.604,k*5.476)
        p.plate((0,0,.523),(.367,.417,.965),'iron',.079,.012,4)
        p.plate((0,0,.881),(.371,.427,.107),'orange',.047,.004)
        p.plate((0,0,1.034),(.416,.627,.213),'blue',.051,.007)
        p.plate((0,0,1.137),(.331,.543,.061),'rubber',.032,.005)
        for i in [-1,0,1]:
            arrow(p,0,i*.159,1.169,.143,.216,'aqua')
        f=wall('y',k,5.679,-k*2.604)
        f.plate((0,.676,0),(.397,.307,.103),'graphite',.031,.006)
        f.plate((0,.676,.056),(.362,.231,.031),'linen',.027,.004)
        f.label('IN' if k<0 else 'OUT',0,.683,.074,.102,'ink',gap=.169,weight=.163)
    # A datum box alongside the transfer station carries the sled stop.
    p=TOP.at(2.592,-rig.STATION_Z)
    p.plate((0,0,.803),(.397,1.114,1.187),'slate',.079,.011)
    p.plate((0,0,1.363),(.411,1.149,.263),'perlite',.056,.009)
    p.plate((0,0,1.472),(.42,1.08,.086),'cerulean',.043,.005)
    h=wall('x',-1,-2.41,rig.STATION_Z,1.015)
    h.plate((0,0,0),(.949,.527,.063),'blue',.053,.006)
    h.studs(0,0,.034,.844,.447,.017)
    h.label('PICKUP',0,.094,.037,.129,'white',gap=.241,weight=.145)
    status(h,0,-.099,.039,'Dispatch',.579)
    part('ApronTrack')
    h=wall('x',1,2.765,-rig.STATION_Z,1.229)
    for k in [-1,1]:
        h.disc((.327*k,0,0),.092,.081,'graphite',16,.003)
        h.disc((.327*k,0,.042),.061,.017,'lens',14,.002)
    contact('TrackBed',(x,0,.528),(1.127,12,1.04))
    contact('Sill',(2.548,0,.159),(.371,11.133,.319))
    contact('SledStop',(2.592,-rig.STATION_Z,.806),(.406,1.147,1.464))
    for i,k in enumerate([-1,1]):
        contact('RailSign'+str(i),(2.604,k*5.476,.607),(.418,.545,1.11))


def tower(k,j):
    x=EAST if k>0 else WEST
    y=GATES*j
    g=TOP.at(x,y)
    part('ApronGates')
    w=.351 if k>0 else .477
    g.plate((0,0,.095),(w,.854,.178),'iron',.051,.013,4)
    g.plate((0,0,.172),(w-.007,.809,.114),'perlite',.052,.006)
    g.studs(0,0,.234,w-.075,.721,.019,hero=True)
    g.plate((0,0,.651),(w-.041,.573,.909),'blue',.048,.008)
    g.plate((0,0,.919),(w-.019,.646,.237),'perlite',.039,.006)
    g.plate((0,0,1.064),(w-.026,.638,.124),'bay',.036,.005)
    g.plate((0,0,3.421),(w-.113,.408,4.843),'slate',.032,.007)
    g.plate((0,0,5.497),(w-.031,.541,.692),'graphite',.046,.008)
    for side in [-1,1]:
        g.plate((0,.206*side,3.361),(w-.059,.092,4.636),'perlite',.017,.005)
        g.plate((0,.253*side,3.477),(w-.136,.014,3.264),'teal',.006,.002)
        g.plate((0,.257*side,1.591),(w-.171,.031,.403),'bay',.006,.002)
    # External cable trays and a spring-protected service window.
    h=wall('x',k,abs(x)+w*.5-.069,k*y)
    h.plate((0,3.244,.014),(.302,4.149,.051),'graphite',.019,.004)
    for i in range(7):
        h.plate((0,1.57+i*.551,.041),(.291,.482,.022),'slate',.018,.003)
    for s in [-1,1]:
        rod(g.p(s*(w*.5-.079),.116,1.194),g.p(s*(w*.5-.079),.116,5.143),
            .024,'copper',10)
    bar(g.p(0,-j*.184,1.669),g.p(0,-j*1.416,.118),.161,.149,'blue',.013,.004)
    bar(g.p(0,-j*.844,.836),g.p(0,-j*1.353,.181),.19,.178,'iron',.027,.004)
    g.plate((0,-j*1.414,.113),(w-.027,.61,.174),'iron',.029,.004)
    g.plate((0,-j*1.414,.179),(w-.057,.537,.097),'bay',.024,.003)
    bar(g.p(0,-j*.215,4.572),g.p(0,-j*1.593,5.73),.116,.131,'perlite',.016,.004)
    f=wall('y',j,abs(y)+.262,-j*x,2.113)
    f.plate((0,0,0),(.26,.853,.127),'graphite',.037,.006)
    f.plate((0,0,.059),(.189,.781,.043),'rubber',.03,.003)
    for s in [-1,1]:
        f.stud(0,s*.346,.081,.014)
    control('DispatchGuide','Steady cyan guide lamps when the approach is open.')
    for i in range(3):
        f.plate((0,(i-1)*.184,.097),(.119,.151,.04),'guide',.026,.004)
    contact(('East' if k>0 else 'West')+('Out' if j>0 else 'In'),
            (x,y-j*.024,2.859),(w,.857,5.706))
    contact(('BraceE' if k>0 else 'BraceW')+('Out' if j>0 else 'In'),
            (x,y-j*.951,.808),(.218,1.399,1.539))


def portal(j):
    y=j*GATES
    part('ApronGates')
    g=TOP.at(0,y)
    g.plate((0,0,5.414),(8.606,.41,.437),'blue',.083,.009,4)
    g.plate((0,0,5.619),(8.596,.459,.112),'iron',.051,.008)
    g.plate((0,0,5.221),(8.621,.488,.151),'slate',.043,.006)
    for k in [-1,1]:
        bar((k*4.226,y,4.281),(k*3.22,y,5.239),.219,.276,'perlite',.033,.009)
        bar((k*4.226,y,4.281),(k*3.925,y,4.566),.246,.318,'teal',.036,.007)
        h=TOP.at(k*3.151,y,5.068)
        h.plate((0,0,0),(.917,.397,.247),'graphite',.059,.009)
        h.plate((0,0,-.136),(.742,.329,.077),'iron',.049,.006)
        h.plate((0,0,-.166),(.673,.249,.059),'rubber',.027,.004)
        control('DispatchGuide','Steady cyan guide lamps when the approach is open.')
        h.plate((0,0,-.201),(.511,.194,.034),'guide',.029,.004)
        part('ApronGates')
    f=wall('y',j,GATES+.207)
    f.plate((0,5.429,.014),(8.629,.476,.161),'perlite',.063,.012,5)
    for k in [-1,1]:
        h=f.at(3.139*k,5.42,.087)
        h.plate((0,0,0),(2.043,.343,.072),'graphite',.059,.009)
        h.stripes(0,0,.038,1.814,.227,'orange',9)
        for s in [-1,1]:
            h.stud(.953*s,0,.041,.021,hero=True)
    h=f.at(0,5.421,.097)
    h.plate((0,0,0),(4.01,.741,.171),'graphite',.099,.014,5)
    h.plate((0,0,.067),(3.912,.656,.071),'teal',.091,.008,5)
    h.studs(0,0,.107,3.741,.488,.021,hero=True)
    stencil(h,'A04 / DISPATCH',0,.04,.109,.232,'white',.259,.137)
    h.plate((0,-.198,.104),(1.929,.104,.032),'rubber',.017,.003)
    h.plate((0,-.204,.122),(1.738,.058,.016),'saffron',.011,.002)
    # Overhead traffic signal appears above the driver on both approaches.
    h=f.at(-j*rig.LANE_X,4.832,-.216)
    h.plate((0,0,0),(1.569,.31,.273),'blue',.049,.009)
    for k in [-1,1]:
        h.plate((k*.579,.219,-.029),(.131,.473,.099),'iron',.024,.003)
    h.plate((0,0,.139),(1.453,.216,.058),'chute',.031,.006)
    control('DispatchGuide','Steady cyan guide lamps when the approach is open.')
    for i in range(3):
        h.plate(((i-1)*.139,0,.174),(.103,.126,.029),'aqua',.012,.002)
    control('DispatchActive','Amber hold lights during slewing or transfer.')
    for k in [-1,1]:
        h.plate((k*.462,0,.174),(.338,.128,.029),'gold',.016,.002)
    part('ApronGates')
    contact('Portal'+('Out' if j>0 else 'In'),(0,y,5.294),(8.584,.569,.899))


def runway(k):
    """The bridge runs along two continuous rails, each supported by a box truss."""
    part('ApronRunway')
    x=EAST if k>0 else WEST
    g=TOP.at(x)
    g.plate((0,0,5.502),(.286,11.489,.431),'blue',.053,.008)
    g.plate((0,0,5.311),(.314,11.492,.162),'graphite',.033,.007)
    g.plate((0,0,5.681),(.31,11.642,.123),'perlite',.039,.006)
    g.plate((0,0,5.762),(.153,11.621,.118),'iron',.019,.003)
    g.plate((0,0,5.817),(.194,11.635,.059),'bright',.014,.003)
    h=wall('x',k,abs(x)+.132)
    for i in range(9):
        p=h.at((i-4)*1.122,5.509)
        p.plate((0,0,0),(1.036,.349,.073),'perlite',.044,.007)
        p.plate((0,0,.033),(.847,.209,.032),'slate',.029,.005)
        for j in [-1,1]:
            p.stud(j*.457,0,.037,.019)
        if i in (1,4,7):
            stencil(p,'A04',0,.004,.052,.127,'white',gap=.241)
        else:
            p.stripes(0,0,.052,.703,.107,'lane',7)
    # Behind the lower flange a separate enclosed copper bus feeds the bogies.
    g.plate((-.109*k,0,5.261),(.087,10.294,.083),'rubber',.013,.002)
    g.plate((-.143*k,0,5.243),(.031,10.309,.048),'copper',.006,.002)
    for s in [-1,1]:
        h=TOP.at(x,s*5.449,5.864)
        h.plate((0,0,.049),(.316,.478,.184),'graphite',.052,.006)
        h.plate((0,0,.129),(.283,.403,.121),'perlite',.039,.005)
        h.plate((0,-.189*s,.092),(.23,.114,.181),'orange',.021,.003)
    if k>0:
        beacon(x,-5.448,6.06,'Dispatch')
        marker('StatusLamp',(x,-5.448,6.294))
        lamps_on('Dispatch')
    contact('Runway'+('R' if k>0 else 'L'),(x,0,5.549),(.375,11.365,.602))


def console():
    """Roadside supervisor enclosure. Keep the Kestrel's port boarding lane open."""
    part('DispatchControl')
    y=-3.411
    h=TOP.at(-3.92,y)
    h.plate((0,0,.131),(.931,1.693,.237),'iron',.087,.014,5)
    h.plate((0,0,.268),(.821,1.545,.128),'perlite',.067,.008)
    h.studs(0,0,.339,.703,1.431,.026,hero=True)
    h.plate((0,0,1.202),(.751,1.506,1.886),'blue',.099,.013,5)
    h.plate((0,0,1.368),(.793,1.451,1.359),'perlite',.103,.013,5)
    h.plate((0,0,2.036),(.838,1.622,.158),'slate',.058,.008)
    h.plate((0,0,2.154),(.906,1.683,.191),'perlite',.069,.012)
    h.plate((0,0,2.251),(.849,1.516,.061),'teal',.041,.005)
    for i in range(8):
        h.plate((0,(i-3.5)*.163,2.283),(.633,.097,.073),'graphite',.012,.003)
    f=wall('x',-1,4.179,-y)
    operator(f.at(0,1.494,.06),'Dispatch','EXCHANGE','teal',('ROAD','RAIL'),(9,6))
    part('DispatchControl')
    # Faceplate, replaceable breaker, emergency stop and live charge coupling.
    for i in [-1,1]:
        q=f.at(.552*i,1.432,.148)
        q.plate((0,0,0),(.197,.887,.107),'blue',.044,.006)
        q.handhold(0,.038,.058,.403,.077,.019,'orange',True)
    q=f.at(-.254,.748,.148)
    q.plate((0,0,0),(.716,.492,.119),'graphite',.057,.009)
    vent(q,-.109,.049,.061,.382,.286,4)
    q.disc((.202,.022,.067),.102,.064,'saffron',22,.006)
    q.disc((.202,.022,.103),.077,.059,'carmine',16,.005)
    q.label('HALT',.202,-.137,.061,.048,'white',gap=.261,weight=.151)
    # The power connector sits on the aisle end facing +Z.
    f=wall('y',-1,4.129,-3.92)
    f.plate((0,.787,.033),(.637,.513,.154),'graphite',.071,.01)
    f.plate((0,.792,.107),(.571,.421,.053),'perlite',.041,.005)
    for k in [-1,1]:
        pipe_union(f,k*.128,.733,.139,.077,'teal' if k<0 else 'bay')
    f.label('BUS',0,.901,.141,.058,'ink',weight=.144)
    marker('PowerPort',f.p(0,.733,.196))
    panel_name(f,0,1.561,.078,'A04','DISPATCH',.632,.678)
    f=wall('x',1,-3.55,y,1.417)
    f.plate((0,0,0),(1.195,1.063,.074),'blue',.083,.011,4)
    f.plate((0,.098,.04),(1.113,.693,.06),'graphite',.041,.006)
    stencil(f,'A04',0,.202,.074,.219,'white')
    f.label('ALIGN',0,-.099,.073,.089,'lane',gap=.351,weight=.141)
    status(f,0,-.367,.067,'Dispatch',.811)
    part('DispatchControl')
    # Supply bundle is external and enters the nearest upright above the sill.
    for k in [-1,1]:
        x=-4.177+k*.081
        flex([(x,-4.022,.338),(x,-4.269,.176),(x,-4.617,.136),
              (x,-5.09,.163),(x,-5.247,.318),(x,-5.311,.548)],.052,
             'rubber' if k<0 else 'orange',10,4)
    contact('Supervisor',(-3.961,y,1.177),(.924,1.726,2.348))


def build():
    import gantry
    for key,p in rig.SOCKETS.items():
        marker(key,rig.blender(p))
    deck()
    rail()
    for j in [-1,1]:
        for k in [-1,1]:
            tower(k,j)
        portal(j)
    for k in [-1,1]:
        runway(k)
    console()
    gantry.build()
