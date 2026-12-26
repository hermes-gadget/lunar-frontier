"""W03. Mobility service, flight instruments, water recovery and a small nursery."""
from math import pi,tau,sin,cos
from random import Random

from fabricate import Z,Basis,part,rod,hose,flex,sheet
from hatches import pipe_union,instrument
from cabin import cargo_drawer,impeller
from life import cylinder,grow
from quarters import snapshot
from shared import bay,surface,anchor,marker,lamp,hitbox,plate_label,screen,keys,louver


TOP_LEVEL=1.865


def canopy(f,title,trim,colour='task',projection=.444):
    """Subframe suspended over the equipment, lit from the underside."""
    f.plate((0,3.237,projection*.5),(2.083,.306,projection),'blue',.068,.011,5)
    f.plate((0,3.333,projection*.551),(2.067,.119,projection),'linen',.042,.008)
    plate_label(f,title,0,3.217,projection+.008,1.631,.204,'graphite','white',trim)
    f.plate((0,3.087,projection*.686),(1.817,.067,projection*.361),'iron',.023,.006)
    f.plate((0,3.058,projection*.686),(1.71,.041,projection*.286),colour,.018,.004)
    for side in (-1,1):
        f.plate((.928*side,3.213,projection+.009),(.15,.161,.042),'slate',.032,.006)
        for j in [-1,1]:
            f.plate((.928*side,3.213+.027*j,projection+.033),(.105,.021,.013),
                    trim if j<0 else 'aqua',.007,.002,1)


def worktop(side,y,name,title,trim,drawer,light):
    f=bay(side,y)
    f.plate((0,.975,.463),(2.004,.152,.842),'graphite',.037,.008)
    f.plate((0,1.338,.447),(2.091,.712,.887),'blue',.037,.006,5)
    f.plate((0,1.754,.481),(2.119,.149,.968),'titanium',.057,.011,4)
    f.plate((0,1.828,.511),(2.13,.074,1.026),'shell',.036,.009,5)
    f.plate((0,1.738,.959),(1.974,.076,.052),'slate',.027,.006)
    f.plate((-.271,1.739,.987),(1.357,.027,.013),trim,.011,.003)
    f.plate((.736,1.741,.99),(.299,.037,.019),'aqua',.013,.002)
    for k in (-1,1):
        q=.684*k
        for j in range(2):
            cargo_drawer(f,q,1.192+.313*j,.906,.641,.283,
                         drawer[j] if k<0 else '','linen' if not j else 'shadow',trim)
        f.plate((.991*k,2.412,.106),(.122,1.193,.218),'slate',.043,.009)
        f.handhold(.991*k,2.426,.214,.714,.088,.018,'titanium',True)
    louver(f,0,1.363,.899,.619,.578,7,'graphite','iron')
    canopy(f,title,trim)
    hitbox(name+'Counter',(side*3.215,y,1.407),(1.076,2.126,1.014))
    lamp(name,(side*3.085,y,2.973),(side*3.18,y,1.819),light,31,(.472,1.549))
    return f,surface(f,TOP_LEVEL)


def bracket(g,x,y,h):
    g.plate((x,y,.016),(.327,.222,.037),'graphite',.054,.007)
    g.studs(x,y,.037,.243,.143,.014)
    rod(g.p(x,y,.028),g.p(x,y,h),.039,'titanium',16)
    g.disc((x,y,.064),.061,.071,'iron',16)


def studs_around(f,radius,z,count,r=.014):
    for i in range(count):
        a=tau*i/count
        f.stud(radius*cos(a),radius*sin(a),z,r,hero=True)


def service_hub(f):
    """An offset witness marks the rotating face of the drive on a bench mandrel."""
    f.disc((0,0,-.271),.402,.154,'graphite',36,.009)
    f.disc((0,0,-.197),.315,.137,'titanium',32,.011)
    f.disc((0,0,-.12),.189,.133,'brass',32,.007)
    f.disc((0,0,-.049),.106,.202,'bright',24)
    part('WorkshopRotor',f.o)
    f.rim((0,0,-.027),.481,.416,.228,'graphite',60,.009)
    f.rim((0,0,.067),.485,.433,.087,'iron',56,.009)
    f.rim((0,0,.109),.478,.452,.037,'titanium',56,.005)
    f.rim((0,0,.098),.439,.382,.075,'linen',56,.007)
    f.rim((0,0,.051),.382,.334,.036,'brass',40,.004)
    f.rim((0,0,.017),.234,.197,.197,'slate',40,.005)
    for k in range(10):
        h=f.at(0,0,0,tau*k/10)
        v=h.at(.304,.022,.027,.258)
        v.plate((0,0,0),(.226,.065,.112),'iron',.022,.005)
        v.plate((0,0,.057),(.172,.039,.018),'bright',.012,.004)
        h.stud(.411,0,.138,.017,hero=True)
        for j in range(3):
            grip=f.at(0,0,0,tau*(k+j/3)/10)
            grip.plate((.483,0,-.043),(.039,.068,.169),
                       'inez' if (k,j)==(0,0) else 'rubber',.012,.004)
    f.rim((0,0,.076),.227,.142,.146,'shadow',36,.007)
    studs_around(f,.196,.151,10,.017)
    f.rim((0,0,.103),.143,.108,.043,'inez',32,.003)
    f.disc((0,0,.066),.111,.111,'iron',26)
    f.disc((0,0,.117),.073,.056,'brass',8,.003)
    f.disc((0,0,.141),.043,.031,'slate',12)
    f.plate((.407,0,.147),(.103,.056,.022),'inez',.009,.003)
    f.line((.353,-.027),(.353,.027),.161,.014,'white')


def traction_bench():
    part('WorkshopService')
    y=3.51
    f=bay(1,y)
    f.plate((0,1.988,.143),(2.113,2.162,.298),'blue',.075,.015,6)
    f.plate((0,2.232,.282),(1.938,1.515,.072),'chute',.039,.008)
    f.plate((0,1.174,.442),(2.118,.539,.858),'slate',.054,.009)
    f.plate((0,1.487,.482),(2.143,.106,.986),'titanium',.039,.008)
    for k in [-1,1]:
        cargo_drawer(f,.494*k,1.189,.878,.924,.399,
                     'BEARINGS' if k<0 else 'CUTTERS','linen','inez',.298)
        f.plate((.979*k,2.255,.416),(.112,1.594,.388),'iron',.037,.009)
        f.plate((.984*k,2.267,.616),(.091,1.441,.046),'shadow',.021,.005)
        f.handhold(.977*k,2.161,.636,.617,.114,.018,'orange',True)
        f.plate((.586*k,1.487,.981),(.737,.051,.028),'graphite',.013,.004)
        f.stripes(.586*k,1.487,.997,.681,.041,'saffron',9)
    f.plate((-.243,2.237,.327),(1.207,1.228,.084),'slate',.114,.012)
    f.studs(-.243,2.237,.371,1.061,1.102,.023,hero=True)
    for k in [-1,1]:
        f.plate((-.237+.475*k,2.24,.384),(.113,1.128,.127),'graphite',.031,.007)
        f.plate((-.237+.475*k,2.24,.448),(.053,1.097,.057),'bright',.023,.005)
    f.plate((-.237,2.23,.427),(.964,.728,.141),'iron',.072,.014)
    f.plate((-.228,2.866,.429),(1.132,.112,.258),'shadow',.044,.006)
    f.plate((-.223,2.814,.497),(.763,.024,.101),'soft',.011,.003)
    canopy(f,'TRACTION SERVICE','inez','soft',.793)
    service_hub(f.at(-.229,2.226,.762))
    part('WorkshopService')
    # The test leads have a deep service loop and colour-matched retaining collars.
    f.plate((.659,2.217,.477),(.46,1.348,.384),'blue',.039,.007)
    instrument(f,.661,2.565,.67,4)
    plate_label(f,'TEST',.661,2.21,.679,.326,.109,'graphite','white')
    for i,mt in enumerate(('bay','mint')):
        x=.561+.193*i
        pipe_union(f,x,2.026,.671,.061,mt)
        flex([f.p(x,2.037,.701),f.p(x,1.934,.846),
              f.p(.614+.133*i,1.681,.864),f.p(.461+.046*i,1.597,.772),
              f.p(.305,1.764,.49),f.p(.109,1.903,.451)],.019,mt,10)
    for j in range(5):
        x=-.524+(j-2)*.097
        h=surface(f,1.54)
        h.disc((x,-.808,.043),.037,.083,'titanium',14)
        h.rim((x,-.808,.095),.033,.022,.029,'iron',10)
    anchor('TractionWork',(2.25,y-.661,.9),'stand',[1,0,0])
    marker('TractionPad',f.p(.661,2.564,.77))
    lamp('Traction',(2.707,y,2.943),(3.121,y,1.859),(1,.619,.329),39,(.453,1.688))
    hitbox('TractionRack',(3.213,y,2.047),(1.087,2.126,2.293))


def vice(g):
    """Dovetail, opposed serrated jaws and a cross-handle below the slide."""
    g.plate((0,0,.043),(.39,.381,.086),'iron',.054,.009,4)
    g.studs(0,0,.086,.321,.299,.017,hero=True)
    g.disc((0,0,.103),.168,.073,'graphite',28)
    g.disc((0,0,.137),.153,.054,'bay',24)
    g.plate((0,-.039,.211),(.204,.439,.139),'slate',.037,.009)
    for side in (-1,1):
        g.plate((.064*side,-.027,.279),(.035,.486,.041),'titanium',.013,.003)
        h=g.at(0,.097*side,.302)
        h.plate((0,0,0),(.293,.114,.103),'inez',.031,.006)
        h.plate((0,-side*.022,.066),(.303,.087,.063),'iron',.016,.004)
        for i in range(7):
            h.plate(((i-3)*.038,-side*.063,.066),(.029,.013,.059),'bright',.006,.001,1)
    h=Basis(g.p(0,-.267,.203),g.u,g.n)
    h.disc((0,0,.053),.042,.157,'bright',16)
    h.disc((0,0,.12),.057,.046,'iron',14)
    h=h.at(0,0,.122,.328)
    rod(h.p(-.143,0),h.p(.159,0),.012,'bright',12)
    for x in [-.143,.159]:
        h.disc((x,0,0),.024,.042,'rubber',12)


def scope_plot(g):
    g.label('DRIVE TEST',-.369,.138,.002,.032,'aqua',-1,gap=.241)
    g.label('INEZ',.354,.138,.002,.027,'gold',1)
    for j in range(4):
        y=.071-.066*j
        g.line((-.37,y),(.366,y),.002,.002,'dim')
    for j in range(6):
        x=-.356+.141*j
        g.line((x,-.137),(x,.098),.002,.002,'dim')
    for k in range(2):
        line=[]
        for i in range(94):
            t=i/93
            a=.021+.047*(1-t)
            line.append((-.363+.723*t,.017-.092*k+a*sin(33*t+k*1.63)))
        for a,b in zip(line,line[1:]):
            g.line(a,b,.004+k*.002,.006,'aqua' if not k else 'gold')
    for j in range(4):
        x=.009+.093*j
        g.line((x,-.157),(x+.062,-.157),.006,.011,'crest' if j<3 else 'aqua')


def engineering():
    part('WorkshopMachining')
    y=1.17
    f,g=worktop(1,y,'Machining','INEZ / MOBILITY','inez',('TORQUE','AXLES'),(1,.773,.473))
    vice(g.at(-.701,-.509,.001,-.171))
    bracket(g,0,-.343,.279)
    q=screen(f,0,2.171,.428,.796,.387,.147)
    scope_plot(q)
    keys(g,0,-.861,.001,.513)
    f.plate((.714,2.151,.313),(.411,.596,.237),'slate',.053,.011,4)
    f.plate((.714,2.181,.436),(.364,.491,.059),'shadow',.041,.009)
    plate_label(f,'LOAD',.717,2.336,.474,.279,.109,'blue','white')
    for i in range(2):
        x=.634+i*.16
        pipe_union(f,x,2.17,.468,.053,'orange' if i else 'rubber')
        flex([f.p(x,2.172,.509),f.p(x,2.114,.643),
              f.p(x-.059,1.898,.749),f.p(x-.151,1.883,.829)],.008,
             'bay' if i else 'rubber',8)
        a=g.at(x-.148,-.831,.024,-.401)
        a.plate((.062,0,0),(.167,.033,.027),'graphite',.012,.003)
        rod(a.p(.145,0),a.p(.244,0),.004,'bright',8,0)
    g.plate((.701,-.704,.008),(.492,.446,.018),'grip',.031,.004)
    g.rim((.688,-.618,.054),.103,.063,.064,'brass',26)
    g.rim((.688,-.618,.083),.098,.077,.027,'titanium',24)
    anchor('InezWork',(2.18,y,.9),'stand',[1,0,0])
    marker('InezPad',g.p(0,-.861,.042))
    marker('InezDisplay',q.o)
    marker('Diagnostic',q.o)


def orbit_plot(g):
    """The white flight arc is drawn against a gridded lunar limb."""
    g.label('ASCENT WINDOW',-.559,.155,.002,.033,'lilac',-1,gap=.255,weight=.132)
    g.label('NOOR',.549,.155,.002,.029,'white',1)
    g.line((-.566,.116),(.563,.116),.002,.004,'dim')
    h=g.at(-.288,-.047,.003)
    for j in range(6):
        x=-.24+.103*j
        h.line((x,-.142),(x,.134),.002,.002,'dim')
    for j in range(4):
        y=-.12+.079*j
        h.line((-.27,y),(.279,y),.002,.002,'dim')
    centre=(-.063,-.014)
    h.disc((*centre,.005),.089,.007,'slate',32,.001)
    h.rim((*centre,.009),.09,.084,.003,'shadow',32,.0005)
    for k in range(13):
        p=h.at(*centre,.01,k*2.3999)
        a=.022+.023*(k%3)
        p.disc((a,0,.002),.008+.007*(k%2),.001,'dim',10,0)
    for k in range(3):
        line=[]
        for j in range(49):
            t=j/48
            x=.034+.236*t
            y=-.059+.193*sin(t*2.017)-.014*k
            line.append((x,y))
        for a,b in zip(line,line[1:]):
            h.line(a,b,.016+.001*k,.004,'lilac' if k==1 else 'crest')
    h.disc((.233,.117,.023),.013,.004,'soft',12,0)
    h.line((.207,.117),(.259,.117),.025,.004,'white')
    h.line((.233,.092),(.233,.142),.025,.004,'white')
    for i,(s,mt) in enumerate([('ORBIT','gold'),('PITCH','sky'),('GUIDE','lilac')]):
        y=.065-.088*i
        g.label(s,.083,y,.004,.023,mt,-1)
        g.line((.23,y),(.54,y),.003,.005,'dim')
        for j in range(14):
            x=.239+.023*j
            g.line((x,y-.017),(x,y+.018),.004,.012,mt if j<4+i*3 else 'dim')


def hand_controller(g):
    """Spring lever with a skirt of rubber bellows and a guarded thumb trigger."""
    g.plate((0,0,.024),(.28,.273,.054),'blue',.057,.011)
    g.studs(0,0,.049,.219,.218,.011)
    for i in range(5):
        g.disc((0,0,.057+.023*i),.097-.011*i,.024,'rubber',18,.004)
    rod(g.p(0,0,.105),g.p(0,.013,.201),.029,'titanium',14)
    grip=Basis(g.p(0,.018,.229),g.u,g.n*.961+g.v*.275)
    grip.plate((0,0,0),(.094,.152,.087),'graphite',.037,.013,4)
    grip.plate((0,.068,0),(.137,.108,.091),'iron',.041,.011,4)
    grip.disc((-.025,.072,.049),.024,.018,'noor',14)
    grip.disc((.028,.071,.045),.018,.031,'saffron',12)
    grip.plate((0,-.021,-.052),(.061,.051,.029),'bay',.021,.005)


def guidance():
    part('WorkshopFlight')
    y=1.17
    f,g=worktop(-1,y,'Guidance','NOOR / FLIGHT DYNAMICS','noor',
                 ('OPTICS','SENSORS'),(.654,.723,1))
    for k in [-1,1]:
        bracket(g,k*.437,-.293,.269)
        for j in range(4):
            a=.784+.037*j
            g.plate((k*a,-.411,.047),(.019,.441,.089),'slate',.006,.002)
    panel=screen(f,0,2.165,.445,1.19,.433,.274)
    orbit_plot(panel)
    keys(g,0,-.857,.002,.62)
    hand_controller(g.at(.745,-.799))
    h=g.at(-.68,-.781,.016)
    h.plate((0,0,0),(.433,.392,.051),'blue',.039,.007)
    h.disc((-.031,-.018,.044),.132,.046,'iron',30)
    h.disc((-.031,-.018,.076),.117,.069,'rubber',28)
    h.disc((-.031,-.018,.107),.094,.017,'bright',24)
    h.disc((-.031,-.018,.114),.076,.016,'noor',18)
    h.line((-.046,-.066),(-.015,.032),.125,.015,'white')
    for j in range(3):
        h.disc((.148,.092-.096*j,.043),.026,.024,'aqua' if j==0 else 'titanium',12)
    for k in [-1,1]:
        q=g.at(k*.427,-.807,.021)
        q.plate((0,0,0),(.171,.294,.036),'slate',.021,.006)
        for i in range(4):
            q.plate((0,.036*(2*i-3),.024),(.127,.041,.022),
                    ('lilac','graphite','graphite','gold')[i],.009,.002)
    anchor('NoorWork',(-2.18,y,.9),'stand',[-1,0,0])
    marker('NoorPad',g.p(0,-.857,.043))
    marker('NoorDisplay',panel.o)


def telescope(g):
    """Two trunnions hold an optical tracker on a sealed azimuth bearing."""
    g.plate((0,0,.031),(.639,.518,.067),'titanium',.047,.009,5)
    g.studs(0,0,.064,.533,.391,.019,hero=True)
    g.disc((0,0,.104),.242,.105,'iron',36,.009)
    g.rim((0,0,.136),.245,.213,.044,'noor',36,.003)
    g.disc((0,0,.178),.216,.066,'blue',28,.007)
    for s in [-1,1]:
        h=Basis(g.p(s*.202,0,.272),g.v*s,g.n)
        h.plate((0,0,0),(.249,.306,.061),'slate',.074,.013,4)
        h.plate((0,.047,.031),(.142,.227,.041),'linen',.051,.009,5)
        h.disc((0,.116,-.032),.05,.077,'titanium',18)
        h.disc((0,.116,.064),.092,.093,'blue',20,.007)
        h.disc((0,.116,.108),.078,.024,'bright',20,.002)
        h.disc((0,.116,.117),.031,.021,'noor',14)
    # Local +Y in the tabletop basis looks through the aperture.
    h=Basis(g.p(0,0,.388),-g.u,g.n*.985-g.v*.174)
    h.radial((0,0,0),[(.063,-.279),(.092,-.23),(.129,-.123),(.152,-.101),
              (.151,.26),(.158,.271),(.158,.344)],'shell',36)
    h.rim((0,0,.345),.17,.133,.152,'graphite',38,.006)
    h.disc((0,0,.351),.128,.011,'seal',34,.003)
    h.rim((0,0,.411),.174,.144,.032,'titanium',36,.004)
    h.disc((0,0,.116),.152,.098,'iron',32,.005)
    h.disc((0,0,.087),.156,.028,'noor',32)
    h.disc((0,0,-.109),.141,.048,'iron',30)
    h.disc((0,0,-.219),.109,.038,'graphite',26)
    h.disc((0,0,-.277),.068,.139,'iron',24)
    h.disc((0,0,-.333),.083,.047,'rubber',26,.004)
    h.disc((0,0,-.356),.046,.013,'visor',22)
    for k in [-1,1]:
        h.plate((0,.154,.096*k),(.045,.093,.024),'graphite',.012,.002)
    h.disc((0,.201,0),.036,.342,'blue',18)
    h.disc((0,.201,.174),.041,.044,'iron',16)
    h.disc((0,.201,-.176),.031,.037,'rubber',16)
    flex([h.p(-.073,.03,-.215),h.p(-.14,-.11,-.283),g.p(.184,-.269,.13),
          g.p(.327,-.206,.019),g.p(.36,.102,.011)],.011,'rubber',10)


def observation():
    part('WorkshopControl')
    y=3.51
    f,g=worktop(-1,y,'Optics','OPTICAL TRACKING','noor',('LENSES','ARCHIVE'),(.657,.822,1))
    telescope(g.at(.447,-.539))
    h=g.at(-.449,-.546,.001)
    h.plate((0,0,.034),(.865,.704,.067),'blue',.081,.007,5)
    h.plate((0,0,.063),(.796,.634,.023),'sky',.039,.006)
    for j,kind in enumerate(['orbit','eclipse']):
        snapshot(h,-.182+.366*j,.018,.081,.292,.091-.203*j,kind)
    for j in range(6):
        h.plate((.146-.061*j,-.321,.089),(.048,.029,.022),
                'lilac' if not j else 'iron',.007,.003)
    q=f.at(-.441,1.937,.214)
    plate_label(q,'PLATE ARCHIVE',0,0,0,.654,.093,'graphite','white','noor')
    q.plate((0,0,-.043),(.727,.146,.071),'slate',.023,.005)
    anchor('OpticsWork',(-2.18,y+.447,.9),'stand',[-1,0,0])
    marker('OpticsPad',g.p(.447,-.884,.388))


def pressure_gauge(f,x,y,z,trim,tilt=0):
    g=f.at(x,y,z)
    g.disc((0,0,0),.119,.039,'iron',28,.004)
    g.rim((0,0,.014),.118,.101,.027,'bright',32,.002)
    g.disc((0,0,.018),.101,.011,'shell',24)
    for j in range(17):
        h=g.at(0,0,.026,.036+.296*j-pi*.25)
        h.line((.062 if j%4==0 else .073,0),(.093,0),0,.006,'ink' if j>3 else trim)
    g.line((-.021*cos(tilt),-.021*sin(tilt)),(.079*cos(tilt),.079*sin(tilt)),.029,.009,'rescue')
    g.disc((0,0,.031),.014,.011,'graphite',12)


def recovery():
    """Serviceable twin bottle, vent and condenser assembly under a high manifold."""
    part('WorkshopWater')
    y=-3.51
    f=bay(1,y)
    f.plate((0,2.008,.183),(2.11,2.21,.374),'slate',.079,.015,6)
    f.plate((0,2.067,.377),(1.991,2.038,.068),'graphite',.063,.009)
    f.plate((0,1.113,.458),(2.13,.412,.915),'blue',.047,.009)
    f.plate((0,1.333,.467),(2.111,.112,.936),'titanium',.029,.006)
    for k in [-1,1]:
        x=.981*k
        f.plate((x,2.242,.521),(.113,1.692,.446),'iron',.024,.006)
        f.plate((x,2.241,.757),(.106,1.568,.077),'linen',.019,.004)
        f.handhold(x,2.158,.773,.591,.086,.019,'mint',True)
        louver(f,.495*k,1.124,.913,.915,.306,4,'slate')
    canopy(f,'AIR AND WATER','sam','aqua',.771)
    for i,(mat,band,title) in enumerate([('frost','mint','O2'),('seaglass','earth','H2O')]):
        x=-.697+i*.422
        a=cylinder(f,x,.664,1.422,2.562,.179,mat,band)
        g=surface(f,1.388)
        g.disc((x,-.664,.028),.162,.058,'iron',22)
        g.disc((x,-.664,.061),.142,.041,'slate',22)
        f.plate((x,1.976,.841),(.271,.217,.071),'blue',.041,.006)
        f.label(title,x,1.978,.878,.081,'white',gap=.317,weight=.129)
        f.plate((x,1.824,.838),(.17,.031,.027),band,.012,.004)
        f.plate((x,2.824,.488),(.334,.332,.173),'slate',.049,.008)
        pressure_gauge(f,x,2.824,.588,band,1.56+i*.561)
        flex([a,f.p(x,2.73,.661),f.p(x+.157,2.814,.673),
              f.p(x+.171,2.962,.611),f.p(x+.16,3.115,.582)],.021,band,10)
    # The recirculating blower and two interchangeable cartridge housings.
    f.plate((.468,2.57,.522),(.826,.924,.249),'blue',.067,.014)
    impeller(f,.47,2.626,.657,.343)
    f.studs(.463,2.569,.651,.71,.816,.017,hero=True)
    f.plate((.47,2.187,.671),(.712,.099,.126),'shadow',.027,.005)
    f.label('SCRUBBER',.463,2.189,.736,.041,'ink',gap=.269)
    for i in range(2):
        x=.219+.236*i
        q=surface(f,1.419).at(x,-.617)
        q.disc((0,0,.293),.11,.606,'titanium' if i else 'brass',20,.011)
        for j in range(6):
            q.rim((0,0,.119+.071*j),.112,.093,.034,'bright',16)
        for j in (-1,1):
            q.disc((0,0,.299+.273*j),.117,.089,'blue',18,.005)
        q.disc((0,0,.632),.044,.117,'iron',14)
    f.plate((.739,1.764,.56),(.331,.564,.271),'blue',.041,.008)
    instrument(f,.739,1.764,.694,3)
    for i in range(3):
        y0=2.117-.061*i
        flex([f.p(.651,y0,.547),f.p(.797,y0,.591),f.p(.854,y0-.054,.713+.052*i),
              f.p(.863,1.458,.716+.052*i),f.p(.761,1.377,.695+.052*i)],.019,
             'mint' if i==1 else 'iron',10)
    anchor('RecoveryWork',(2.25,y-.563,.9),'stand',[1,0,0])
    marker('RecoveryPad',f.p(.739,1.766,.793))
    lamp('Recovery',(2.744,y,2.946),(3.144,y,1.771),(.449,1,.889),29,(.44,1.717))
    hitbox('ClimateRack',(3.207,y,2.036),(1.078,2.12,2.27))


def microscope(g):
    g.plate((0,0,.046),(.449,.486,.086),'slate',.079,.012,5)
    g.plate((0,0,.094),(.392,.414,.054),'shadow',.052,.009,4)
    q=Basis(g.p(0,.133,.125),g.u,g.n)
    q.plate((0,.199,0),(.183,.457,.137),'blue',.051,.008)
    q.plate((0,.282,.046),(.121,.307,.091),'iron',.039,.006)
    for k in (-1,1):
        h=Basis(q.p(.106*k,.21,.041),g.v*k,g.n)
        h.disc((0,0,0),.069,.116,'titanium',20)
        h.disc((0,0,.052),.076,.063,'rubber',18)
        h.disc((0,0,.079),.046,.03,'mint',18)
    g.disc((0,-.068,.124),.086,.026,'task',20)
    g.plate((0,-.061,.211),(.35,.222,.04),'graphite',.023,.005)
    g.plate((0,-.059,.232),(.233,.096,.013),'bright',.006,.002)
    g.disc((0,-.064,.239),.034,.005,'greenhouse',16)
    g.plate((0,.033,.553),(.197,.32,.159),'linen',.054,.013,5)
    g.disc((0,-.067,.468),.134,.08,'blue',20)
    for j in range(3):
        h=g.at(0,-.065,0,tau*j/3)
        h.disc((.079,0,.381),.037,.139,'bright',12)
        h.disc((.079,0,.329),.041,.023,['sam','orange','noor'][j],12)
        h.disc((.079,0,.308),.024,.031,'iron',12)
    for k in [-1,1]:
        h=Basis(g.p(k*.059,-.033,.601),g.u,g.v+g.n*.515)
        h.disc((0,0,.094),.045,.192,'iron',16)
        h.disc((0,0,.162),.052,.076,'rubber',16)
        h.disc((0,0,.201),.038,.013,'visor',14)


def sample_chart(g):
    g.label('SPECTRUM',-.264,.127,.004,.027,'sky',-1,gap=.23)
    g.line((-.264,.097),(.266,.097),.004,.004,'dim')
    for i in range(41):
        v=.016+.149/(1+((i-19)*.368)**2)+.039/(1+((i-8)*.461)**2)
        x=(i-20)*.0126
        g.line((x,-.117),(x,-.117+v),.006,.009,['lilac','sky','aqua','leaflight','dawn'][i//9])
    g.line((-.273,-.125),(.274,-.125),.006,.005,'white')


def assays():
    part('WorkshopSamples')
    y=-1.17
    f,g=worktop(1,y,'Analysis','WATER ANALYSIS','sam',
                ('FILTERS','SAMPLES'),(.619,.861,1))
    microscope(g.at(-.649,-.539,0,-.279))
    bracket(g,.182,-.393,.289)
    panel=screen(f,.182,2.146,.491,.609,.349,.222)
    sample_chart(panel)
    keys(g,.171,-.852,.002,.484,3)
    # Stoppered assay tubes, each seated through the top shelf of the rack.
    tray=g.at(.701,-.649,.004,.06)
    for z in (.013,.148):
        tray.plate((0,0,z),(.451,.453,.026),'titanium' if z>.05 else 'blue',.038,.006)
    for k in [-1,1]:
        tray.plate((.196*k,0,.091),(.029,.398,.156),'slate',.011,.003)
    for j in range(3):
        for i in range(3):
            a=tray.at((i-1)*.109,(j-1)*.124)
            h=.263+.016*cos(i+j)
            a.disc((0,0,h/2+.023),.038,h,'seaglass' if j else 'pale',14)
            a.disc((0,0,.19),.039,.036,'shell',12)
            a.disc((0,0,h+.027),.044,.032,['mint','greenhouse','ocean'][j],12)
    anchor('AssayWork',(2.18,y-.171,.9),'stand',[1,0,0])
    marker('AssayPad',g.p(.171,-.852,.041))
    marker('AnalysisDisplay',panel.o)


def leaflet(g,length,width,tip,curl,tilt,colour):
    """Serrated leaflet. Model both faces so its reverse reads through a window."""
    def point(t,w):
        v=w*width*(.022+sin(t*pi)**.856)*(.891+.109*cos(t*pi*10))
        y=length*.105*sin(pi*t)*curl+v
        z=tip*t+.036*sin(pi*t*.926)-.0031*cos(8*t)+.36*abs(v)+tilt*v
        return g.p(length*t,y,z)
    rows=[[point(i/10,v) for v in [-1,0,1]] for i in range(11)]
    sheet(rows,colour,True)
    sheet(rows,'greenhouse')
    hose([point(i/10,0)+Z*.0009 for i in range(9)],.00127,'twig',4)


def cluster(g,rng,ripe):
    """Tiny fruits over a curled pedicel and a star-shaped calyx."""
    for j in range(3):
        h=g.at(0,0,0,tau*j/3+rng.uniform(-.18,.18))
        r=rng.uniform(.024,.042)
        p=h.at(rng.uniform(.042,.055),0,-rng.uniform(.052,.096))
        hose([h.o,h.p(.017,0,.009),h.p(.039,0,.002),p.o],.0032,'twig',6)
        p.radial((0,0,0),[(.23*r,-1.64*r),(.69*r,-1.457*r),(.964*r,-1.041*r),
                 (r,-.713*r),(.894*r,-.296*r),(.583*r,-.067*r),(.258*r,0)],
                 ('tomato' if j!=2 else 'peach') if ripe else ('sage' if j else 'saffron'),12)
        for k in range(5):
            f=p.at(0,0,.001,tau*k/5)
            f.ink([(0,-.26*r),(.97*r,0),(0,.21*r)],0,'leaf')


def tomato(g,seed):
    rng=Random(seed)
    n=10
    h=rng.uniform(.823,1.013)
    g.rim((0,0,.012),.094,.066,.029,'slate',18)
    g.disc((0,0,.012),.069,.016,'grip',16)
    def stem(t):
        return g.p(.029*sin(18*t),.027*sin(11*t),h*t)
    def pos(t):
        return g.at(.029*sin(18*t),.027*sin(11*t),h*t)
    hose([stem(i/26) for i in range(27)],.008,'twig',8)
    rod(g.p(0,0,.036),g.p(0,0,1.248),.0029,'quilt',6,0)
    for i in range(n):
        a=2.41*i+.431*seed
        t=(i+.891)/(n+.183)
        branch=pos(t).at(0,0,0,a+rng.uniform(-.132,.132))
        size=rng.uniform(.9,1.27)*(1-.236*t)
        hose([branch.o,branch.p(.045*size,0,.027),branch.p(.106*size,0,.05)],.004,'twig',5)
        for k in [-1,0,1]:
            f=branch.at((.105 if k==0 else .056)*size,0,.049 if k==0 else .031,
                        k*rng.uniform(.837,1.109))
            leaflet(f,rng.uniform(.119,.169)*size,rng.uniform(.041,.058)*size,
                    rng.uniform(-.094,.023)+.057*t,rng.uniform(-.58,.58),
                    rng.uniform(-1,1),'leaf' if i<5 else 'sage')
        if i in (1,4,7):
            cluster(branch.at(.05,0,.033,a),rng,i!=7)


def bed_display(f):
    q=screen(f,0,1.799,1.004,.594,.232,.61)
    q.label('ROOT RETURN',-.253,.064,.003,.024,'leaflight',-1,gap=.281)
    q.label('SAM',.258,.064,.003,.021,'white',1)
    for i in range(20):
        x=(i-9.5)*.026
        q.line((x,-.067),(x,-.013+.012*sin(.672*i)),.005,.019,
               'crest' if i<15 else 'aqua')
    q.line((-.26,-.086),(.26,-.086),.008,.004,'dim')
    marker('SamPad',q.p(0,-.032,.011))
    marker('SamDisplay',q.o)


def bed(tall=False):
    part('WorkshopGarden')
    y=-3.51 if tall else -1.17
    name='Canopy' if tall else 'Nursery'
    f=bay(-1,y)
    f.plate((0,1.189,.453),(2.059,.579,.844),'blue',.069,.014,5)
    f.plate((0,1.444,.486),(2.108,.217,.954),'shadow',.047,.009)
    f.plate((0,1.527,.501),(2.118,.037,.979),'sam',.017,.006)
    f.plate((0,1.623,.504),(2.093,.143,.994),'iron',.071,.011)
    f.plate((0,1.682,.483),(1.941,.071,.904),'linen',.037,.007)
    f.plate((0,1.716,.478),(1.832,.027,.832),'graphite',.011,.004)
    for k in [-1,1]:
        cargo_drawer(f,.498*k,1.147,.886,.938,.37,
                     ('TRAY' if k>0 else 'MEDIA') if tall else ('WATER' if k>0 else 'FEED'),
                     'linen','sam',.253)
        f.plate((.945*k,2.319,.517),(.096,1.494,.187),'blue',.021,.006)
        f.plate((.948*k,2.327,.621),(.051,1.337,.043),'titanium',.011,.003)
        f.handhold(.949*k,2.121,.634,.418,.098,.014,'sam',True)
        f.plate((.732*k,1.604,1.007),(.431,.087,.044),'graphite',.029,.006)
        f.plate((.738*k,1.606,1.032),(.339,.027,.016),'leaflight',.012,.003)
        pipe_union(f,.802*k,1.431,.971,.053,'mint')
        flex([f.p(.801*k,1.434,1.011),f.p(.919*k,1.334,1.086),
              f.p(1.068*k,1.375,.982),f.p(1.052*k,1.711,.903),
              f.p(.949*k,1.82,.862),f.p(.844*k,1.709,.823)],.018,'sam',9)
    canopy(f,'TOMATO / 02' if tall else 'SAM / NURSERY','sam',
           'lilac' if tall else 'garden',.931)
    f.plate((0,3.034,.422),(1.898,.109,.727),'iron',.042,.008)
    for i in range(5):
        f.plate((0,2.981,.143+i*.137),(1.761,.047,.097),
                'lilac' if i%2 else 'garden',.021,.005)
    g=surface(f,1.731)
    if tall:
        for j,x in enumerate((-.669,-.271,.271,.669)):
            tomato(g.at(x,-.499+.073*sin(j*3.82)),1031+j*863)
        plate_label(f,'FRUIT',0,1.441,.974,.571,.109,'blue','white','sam')
        anchor('CanopyWork',(-2.18,y+.644,.9),'stand',[-1,0,0])
        marker('CanopyPad',f.p(.644,1.671,.991))
    else:
        for i in range(2):
            for j in range(4):
                x=(j-1.5)*.442
                h=g.at(x+.026*sin(j*6+i),-.254-i*.397,.002)
                grow(h,7439+127*i+982*j)
        f.plate((0,1.665,.958),(.768,.282,.162),'blue',.07,.009)
        bed_display(f)
        anchor('SamWork',(-2.18,y,.9),'stand',[-1,0,0])
    lamp(name,(-3.161,y,2.896),(-3.124,y,1.736),
         (1,.535,.892) if tall else (.924,.848,1),37,(.638,1.738))
    hitbox(name+'Box',(-3.171,y,1.373),(1.13,2.161,.949))


def build():
    traction_bench()
    engineering()
    guidance()
    observation()
    assays()
    recovery()
    bed()
    bed(True)
