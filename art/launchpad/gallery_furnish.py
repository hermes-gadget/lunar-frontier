"""Interior range controls, paired survey seats and a clear optical sight."""
from math import pi,tau,cos,sin
from fabricate import X,Y,Z,TOP,V,Basis,wall,part,rod,bar,hose,flex
from hatches import pipe_union,crest
from metallurgy import control,arms
from common import status,vent,marker
from hardware import solid,lamp,sign
from cold import stencil


def station():
    part('GalleryDesk')
    p=TOP.at(0,-3.957)
    # The two knee openings start at ±2.113 m. Preserve the heavy apron
    # over the three drawers while keeping its underlip off both operators.
    p.plate((0,0,1.349),(8.642,1.074,.095),'indigo',.104,.009)
    p.plate((0,0,1.241),(4.226,1.074,.151),'indigo',.075,.007)
    solid('RangeApron',p.p(0,0,1.241),(4.226,1.074,.151))
    p.plate((0,0,1.385),(8.612,1.047,.065),'apricot',.093,.009)
    p.plate((0,0,1.412),(8.576,.972,.031),'thermalgrey',.081,.004)
    solid('RangeDesk',p.p(0,0,1.364),(8.62,1.123,.129))
    for k in [-1,1]:
        p.plate((3.835*k,0,1.241),(.966,1.074,.151),'indigo',.071,.008)
        solid('RangeReturn'+str(k),p.p(3.835*k,0,1.241),(.966,1.074,.151))
        h=p.at(2.755*k)
        h.plate((0,.039,1.432),(1.414,.731,.018),'cushion',.072,.003)
        h.line((-.632,.224),(.632,.224),1.443,.011,'linen')
        h.plate((0,.486,1.404),(1.289,.113,.063),'quilt',.019,.004)
        q=TOP.at(2.735*k,-3.528,1.436,pi)
        q.plate((0,0,.033),(.644,.22,.078),'graphite',.041,.006)
        q.plate((0,0,.067),(.611,.19,.037),'slate',.033,.004)
        for j in (-1,0,1):
            a=q.at(j*.203)
            a.plate((0,0,.09),(.174,.167,.033),'indigo',.021,.004)
            a.plate((0,0,.11),(.133,.131,.026),'cushion' if j else 'satin',.031,.004)
            a.line((-.03,.031),(.03,.031),.124,.016,'aqua' if j else 'orange')
    for i,x in enumerate((-3.878,-1.683,0,1.683,3.878)):
        q=p.at(x,-.031)
        q.plate((0,0,.742),(.868,.934,.196),'graphite',.094,.009)
        q.plate((0,0,1.022),(.796,.873,.503),'perlite',.063,.008)
        solid('RangeLeg'+str(i),q.p(0,0,.935),(.865,.962,.584))
        f=wall('y',1,-3.554,-x,1.028)
        if i%2:
            vent(f,0,0,.024,.671,.401,5)
        else:
            for j in [-1,1]:
                a=f.at(0,j*.109,.018)
                a.plate((0,0,0),(.68,.186,.081),'slate',.027,.005)
                a.plate((0,0,.042),(.312,.058,.029),'rubber',.022,.003)
                a.plate((0,.009,.062),(.268,.023,.019),'satin',.007,.002)
                a.stud(-.267,0,.041,.013)
    for k in [-1,1]:
        h=TOP.at(1.241*k,-3.911,1.44)
        h.plate((0,0,.017),(.949,.248,.044),'graphite',.029,.004)
        h.plate((0,0,.111),(.498,.124,.183),'iron',.022,.004)
        f=Basis(h.p(0,0,.359),-X,Z-.16*Y)
        f.plate((0,0,-.041),(1.176,.587,.134),'slate',.071,.008,4)
        f.frame((0,0,.009),(1.136,.548,.069),(1.016,.433),'graphite',.048,.021,.004,4)
        f.plate((0,0,.014),(1.086,.471,.037),'display',.033,.003)
        f.studs(0,0,.047,1.07,.492,.011)
        title='SIGHT' if k<0 else 'RELAY'
        stencil(f,title,-.335,.148,.037,.051,'white')
        f.line((-.443,.083),(.441,.083),.038,.006,'marine')
        f.line((-.081,.141),(.43,.141),.038,.009,'dim')
        if k<0:
            for j in range(5):
                f.line((-.429,-.154+j*.047),(.426,-.154+j*.047),.038,.004,'marine')
            for j in range(13):
                f.line(((j-6)*.071,-.158),((j-6)*.071,.041),.038,.004,'marine')
            for i in range(23):
                x1=i*.036-.413
                y1=-.064+.041*sin(i*.33)+.036*sin(i*1.55)
                y2=-.064+.041*sin((i+1)*.33)+.036*sin((i+1)*1.55)
                f.line((x1,y1),(x1+.036,y2),.042,.009,'crest')
            for j in [-1,1]:
                f.line((.113*j,-.152),(.113*j,.047),.045,.007,'gold')
        else:
            for i in range(3):
                h=f.at((i-1)*.298,-.056,.041)
                h.rim((0,0,0),.088,.079,.008,'dim',22,.001)
                h.rim((0,0,0),.057,.052,.008,'marine',16,.001)
                h.disc((.035,.034,.011),.014,.011,'aqua',9)
                for k2 in [-1,1]:
                    h.line((.061*k2,0),(.109*k2,0),.008,.006,'linen')
        q=TOP.at(1.241*k,-3.652,1.437)
        q.plate((0,0,0),(.764,.24,.031),'indigo',.022,.004)
        for j in range(8):
            a=q.at((j-3.5)*.084)
            a.plate((0,0,.024),(.062,.147,.034),'graphite',.012,.002)
            a.plate((0,0,.043),(.041,.066,.017),'satin' if j!=2 else 'bay',.009,.001)
            a.line((-.019,-.056),(.019,-.056),.044,.011,'aqua' if j in [0,3] else 'dim')
        lamp('Instrument'+str(k),q.p(0,.011,.653),q.p(0,0,.061),'BFEAFF',.308,1.458)


def optics():
    """The player can see the real sky through the passive scope from ScopeEye."""
    p=TOP.at(0,-3.821,1.43)
    part('RangeStand')
    p.plate((0,0,.041),(.713,.589,.073),'graphite',.082,.009)
    p.studs(0,0,.079,.592,.473,.021)
    p.disc((0,0,.097),.238,.094,'iron',28,.004)
    p.disc((0,0,.157),.226,.054,'satin',28,.004)
    p.disc((0,0,.195),.167,.083,'indigo',24,.004)
    p.plate((0,0,.31),(.266,.234,.219),'slate',.041,.005)
    f=wall('y',1,-3.613,0,1.66)
    f.plate((0,0,0),(.682,.201,.081),'indigo',.028,.005)
    f.plate((0,0,.036),(.433,.118,.026),'graphite',.016,.003)
    stencil(f,'RANGE',0,.004,.052,.055,'white')
    for j in [-1,1]:
        f.disc((.278*j,0,.038),.048,.051,'iron',14,.003)
        f.disc((.278*j,0,.064),.037,.032,'orange' if j<0 else 'aqua',16,.002)
    for k in [-1,1]:
        q=TOP.at(.401*k,-3.811)
        bar(p.p(0,0,.337),q.p(0,0,1.932),.093,.087,'iron',.012,.004)
        q.plate((0,0,2.097),(.096,.157,.414),'indigo',.033,.004)
        g=wall('x',k,.391,-k*3.811,2.302)
        g.disc((0,0,0),.124,.168,'iron',22,.005)
        g.disc((0,0,.068),.114,.067,'perlite',20,.004)
        g.disc((0,0,.111),.083,.039,'bay',20,.004)
        g.disc((0,0,.14),.059,.037,'satin',18,.003)
        g.stud(0,0,.164,.022)
        q.handhold(0,-.126,1.491,.313,.087,.018,'bay')
    control('GalleryOptic','Physical scope rim, visible in normal view. Optional in optical tracking view.')
    f=wall('y',1,-3.806,0,2.305)
    f.rim((0,0,0),.34,.306,.433,'indigo',44,.006)
    f.rim((0,0,.181),.378,.291,.086,'iron',44,.007)
    f.rim((0,0,.229),.369,.298,.042,'perlite',44,.004)
    f.rim((0,0,.252),.326,.294,.028,'rubber',44,.004)
    f.rim((0,0,-.182),.356,.301,.075,'slate',40,.005)
    f.rim((0,0,-.17),.359,.329,.037,'bay',40,.002)
    for i in range(36):
        g=f.at(0,0,0,tau*i/36)
        g.plate((.348,0,.251),(.031 if i%3==0 else .015,.009,.008),
                'orange' if i%9==0 else 'graphite',.002,.001,1)
    for i in range(8):
        g=f.at(0,0,0,tau*(i+.5)/8)
        g.stud(.351,0,.256,.012,hero=True)
    # A bridge over the lens supports the acquisition sight without occlusion.
    f.plate((0,.344,0),(.181,.068,.306),'graphite',.033,.005)
    f.plate((0,.372,.054),(.139,.049,.226),'orange',.023,.003)
    f.plate((0,.378,.174),(.078,.021,.022),'aqua',.006,.002)
    solid('Scope',(0,-3.851,2.034),(1.104,.671,1.275))
    marker('OpticalAxis',(0,-3.806,2.305))


def seats():
    part('RangeSeats')
    for k in [-1,1]:
        p=TOP.at(2.735*k,-3.027)
        p.disc((0,0,.677),.335,.064,'iron',24,.004)
        p.disc((0,0,.734),.276,.097,'slate',22,.004)
        p.disc((0,0,.838),.092,.144,'satin',16,.004)
        p.disc((0,0,.917),.119,.084,'graphite',16,.004)
        arms(p,.303,.716,10,.015)
        p.plate((0,0,.976),(.637,.589,.099),'graphite',.086,.009,5)
        p.plate((0,0,1.037),(.592,.521,.128),'cushion',.125,.028,6)
        p.plate((0,-.014,1.064),(.544,.471,.083),'cushion',.147,.024,6)
        back=Basis(p.p(0,.404,1.365),-X,Z+Y*.141)
        back.plate((0,0,0),(.647,.846,.131),'indigo',.153,.026,6)
        back.plate((0,-.023,-.072),(.603,.739,.109),'cushion',.136,.027,6)
        back.plate((0,.236,.069),(.431,.192,.042),'perlite',.037,.004)
        stencil(back,'SIGHT' if k<0 else 'RELAY',0,.236,.094,.066,'ink')
        back.handhold(0,.061,.08,.293,.078,.018,'orange')
        back.plate((0,-.194,.07),(.193,.281,.064),'iron',.021,.003)
        back.studs(0,-.186,.103,.124,.178,.015)
        for s in [-1,1]:
            q=p.at(s*.306,.117)
            q.plate((0,0,1.166),(.066,.123,.359),'slate',.021,.005)
            q.plate((0,-.119,1.338),(.107,.411,.058),'graphite',.041,.009)
            q.plate((0,-.121,1.373),(.096,.404,.039),'cushion',.036,.007)
            bar(p.p(s*.188,.217,.962),p.p(s*.188,.407,1.083),.053,.063,'iron',.011,.002)
        solid('RangeSeat'+str(k),p.p(0,.102,1.248),(.754,.993,1.191))
        role='Sight' if k<0 else 'Relay'
        marker('Seat'+role,p.p(0,0,1.106))
        marker('Eye'+role,p.p(0,0,1.91))
        marker('Work'+role,p.p(0,-.501,1.56))
        marker('Approach'+role,p.p(-k*.969,.189,.64))


def arc(f,x,y,rx,ry,t0,t1,z,w,m,n=31):
    """A thin plotted arc in the plane of an instrument or screen."""
    for i in range(n):
        a=t0+(t1-t0)*i/n
        b=t0+(t1-t0)*(i+1)/n
        f.line((x+rx*cos(a),y+ry*sin(a)),(x+rx*cos(b),y+ry*sin(b)),z,w,m)


def trajectory():
    """Orbital transfer diagram with three mechanical selector switches."""
    part('RangeFlight')
    f=wall('y',-1,-.554,-3.236,2.04)
    f.plate((0,0,.032),(2.05,1.225,.137),'slate',.124,.011,5)
    f.plate((0,0,.076),(2.014,1.199,.098),'indigo',.108,.008,5)
    f.frame((0,0,.134),(1.955,1.122,.078),(1.826,.985),'graphite',.097,.037,.004,5)
    f.plate((0,0,.128),(1.858,1.038,.039),'display',.031,.003)
    f.studs(0,0,.172,1.887,1.041,.014)
    b=f.at(0,0,.151)
    for i in range(-8,9):
        b.line((i*.105,-.381),(i*.105,.349),0,.003,'marine')
    for i in range(-3,4):
        b.line((-.848,i*.105),(.848,i*.105),0,.003,'marine')
    stencil(b,'ASCENT',-.678,.419,.003,.067,'white')
    b.line((-.439,.419),(.641,.419),.003,.009,'crest')
    stencil(b,'G01',.764,.419,.003,.048,'crest')
    # The cratered hemisphere and the vehicle path use separate ink layers.
    b.disc((-.495,-.115,.006),.229,.006,'shadow',32)
    for x,y,r in [(-.583,.002,.053),(-.491,-.078,.068),(-.591,-.237,.047),
                  (-.661,-.082,.026),(-.368,-.22,.035),(-.42,-.165,.016),
                  (-.42,.024,.032),(-.344,-.095,.019),(-.511,-.24,.029)]:
        b.disc((x,y,.011),r,.003,'marine',14)
        arc(b,x,y,r,r,-.283,.938,.014,.008,'linen',7)
    arc(b,-.495,-.115,.229,.229,.371*pi,1.91*pi,.015,.008,'linen',44)
    arc(b,-.495,-.115,.319,.319,-.118*pi,1.27*pi,.016,.005,'crest',44)
    for i in range(13):
        a=pi*(i*.085+.1)
        b.line((.31*cos(a)-.495,.31*sin(a)-.115),
               (.33*cos(a)-.495,.33*sin(a)-.115),.016,.007,'crest')
    h=b.at(.039,.011,.016,-.045)
    arc(h,0,-.105,.719,.341,-.167*pi,.681*pi,.001,.009,'gold',44)
    p0=(-.307,.022)
    for i in range(13):
        t=i/12
        p=(-.307-.133*t+.044*t*t,.022+.229*t-.033*t*t)
        if i:
            b.line(last,p,.017,.009,'gold')
        last=p
    b.line(last,(.039+.719*cos(.681*pi)+.217*.045,
                 -.094+.341*sin(.681*pi)-.719*cos(.681*pi)*.045),.017,.009,'gold')
    for i,(x,y) in enumerate([p0,(-.4,.218),(.199,.231),(.747,-.184)]):
        b.disc((x,y,.019),.029,.006,'display',13)
        b.rim((x,y,.024),.029,.021,.005,'gold',13)
        b.disc((x,y,.027),.012,.004,'aqua' if i==0 else 'gold',9)
        stencil(b,'0'+str(i+1),x+.074,y+.035,.025,.039,'white')
    for j,(code,label) in enumerate([('01','LIFT'),('02','ROLL'),('03','CUTOFF'),('04','ORBIT')]):
        y=.046-j*.114
        b.line((-.032,y-.039),(.509,y-.039),.022,.004,'dim')
        stencil(b,code,.017,y,.022,.051,'gold')
        stencil(b,label,.281,y,.022,.051,'white')
    for j in range(13):
        b.line((-.793+j*.132,-.434),(-.685+j*.132,-.434),.016,.012,'dim')
    f.plate((0,-.753,.047),(1.611,.204,.207),'indigo',.054,.008)
    for j,label in enumerate(('POWER','RANGE','RELAY')):
        q=f.at((j-1)*.493,-.751,.152)
        q.disc((-.127,0,.003),.069,.023,'iron',16,.002)
        q.disc((-.127,0,.026),.057,.041,'rubber',16,.003)
        q.at(-.127,0,.05,j*.729-.694).plate((0,.026,0),(.012,.046,.009),'white',.003,.001)
        stencil(q,label,.077,0,.004,.044,'white')
    solid('FlightScreen',f.p(0,-.097,.072),(2.05,.214,1.547))


def stowage():
    """An emergency drawer and individual stowage in a rail-mounted cabinet."""
    part('RangeStores')
    f=wall('y',-1,-.551,3.235,1.697)
    f.plate((0,0,.168),(1.984,1.959,.383),'indigo',.121,.014,4)
    f.plate((0,0,.345),(1.912,1.898,.108),'iron',.087,.008)
    f.plate((0,0,.388),(1.876,1.858,.059),'graphite',.074,.006)
    q=f.at(0,.487,.408)
    q.plate((0,0,0),(1.825,.843,.067),'perlite',.081,.007)
    q.plate((0,0,.042),(1.681,.692,.047),'thermalgrey',.061,.006)
    q.plate((-.527,0,.072),(.492,.49,.056),'bay',.031,.003)
    q.line((-.699,0),(-.355,0),.101,.113,'white')
    q.line((-.527,-.167),(-.527,.167),.102,.113,'white')
    stencil(q,'RESERVE',.233,.133,.068,.109,'ink')
    q.handhold(.243,-.105,.074,.59,.129,.023,'graphite')
    q.studs(0,0,.047,1.753,.77,.019)
    for j,(name,mark) in enumerate([('INEZ','rangeamber'),('SAM','rangejade'),('NOOR','rangeviolet')]):
        q=f.at((j-1)*.608,-.438,.431)
        q.plate((0,0,0),(.571,.899,.147),'slate',.093,.016,5)
        q.plate((0,-.008,.055),(.54,.857,.173),'cushion',.101,.025,5)
        for k in [-1,1]:
            q.plate((k*.172,0,.122),(.071,.794,.061),'rubber',.027,.009)
            q.plate((k*.172,.159,.151),(.095,.104,.046),'satin',.011,.003)
            q.plate((k*.172,.157,.174),(.067,.056,.017),'graphite',.008,.002)
            q.line((k*.172-.031,.149),(k*.172+.031,.149),.184,.013,mark)
        q.plate((0,-.127,.138),(.394,.222,.088),'graphite',.043,.005)
        q.plate((0,-.08,.182),(.316,.045,.014),mark,.011,.002)
        stencil(q,name,0,-.169,.187,.061,'white')
        q.handhold(0,.149,.152,.186,.101,.017,'graphite')
    solid('Stores',f.p(0,0,.323),(1.984,.692,1.959))


def flight_notes():
    """A retained bottle, thermos cups, flight checklist and capped grease pencil."""
    part('RangeNotes')
    a=TOP.at(-3.819,-3.881,1.428)
    a.disc((0,0,.011),.102,.024,'rubber',20,.003)
    a.disc((0,0,.154),.071,.271,'satin',20,.007)
    a.disc((0,0,.143),.073,.153,'bay',20,.002)
    a.disc((0,0,.277),.062,.062,'iron',20,.009)
    a.disc((0,0,.318),.063,.049,'graphite',20,.005)
    a.plate((0,0,.349),(.079,.043,.019),'orange',.014,.003)
    for k in [-1,1]:
        a=TOP.at(k*3.632,-3.64,1.429,pi*.17*k)
        a.disc((0,0,.006),.089,.014,'rubber',16,.002)
        a.disc((0,0,.092),.063,.167,'linen',18,.007)
        a.disc((0,0,.107),.065,.057,'rangeviolet' if k<0 else 'rangeamber',18,.002)
        a.disc((0,0,.178),.067,.016,'indigo',18,.003)
        a.disc((0,0,.189),.061,.017,'slate',18,.002)
        a.plate((0,.036,.197),(.04,.019,.004),'rubber',.008,.001)
        side=Basis(a.p(),a.v,Z)
        side.handhold(0,.101,.05,.088,.067,.009,'linen',True)
    b=TOP.at(-2.798,-3.911,1.441,pi+.151)
    b.plate((0,0,.008),(.297,.391,.017),'indigo',.016,.002)
    b.plate((0,-.001,.019),(.257,.352,.011),'white',.004,.001)
    b.plate((0,.168,.024),(.163,.043,.019),'satin',.011,.002)
    stencil(b,'FLIGHT',-.04,.111,.026,.024,'ink')
    b.line((-.106,.081),(.112,.081),.027,.005,'bay')
    for i in range(8):
        y=.051-i*.027
        b.line((-.068,y),(.086-.057*(i%3==2),y),.026,.005,'slate')
        b.frame((-.098,y,.027),(.017,.017,.003),(.011,.011),'ink',.002,.001,0,1)
        if i<5:
            b.line((-.107,y-.009),(-.086,y+.008),.029,.004,'marine')
    a=b.at(.189,0,.011,-.182)
    rod(a.p(0,-.103),a.p(0,.103),.009,'orange',8,.001)
    rod(a.p(0,.071),a.p(0,.111),.012,'indigo',10,.001)
    rod(a.p(0,-.107),a.p(0,-.086),.01,'iron',8,.001)
    # A single recessed tally slate at the relay seat.
    a=TOP.at(2.582,-3.93,1.441,pi-.191)
    a.plate((0,0,.019),(.393,.281,.039),'iron',.024,.003)
    a.plate((0,0,.035),(.371,.258,.019),'rubber',.018,.003)
    a.plate((0,.007,.043),(.31,.209,.009),'display',.014,.002)
    stencil(a,'RELAY',-.061,.066,.049,.026,'crest')
    for j in range(4):
        a.line((-.116,.023-j*.029),(.118-j*.017,.023-j*.029),.049,.006,'dim')


def headset():
    part('RangeHeadset')
    f=wall('x',-1,-4.344,1.331,2.209)
    f.plate((0,0,.03),(.439,.613,.076),'indigo',.038,.007)
    f.plate((0,.09,.073),(.343,.328,.027),'graphite',.041,.004)
    f.plate((0,.131,.161),(.079,.054,.25),'satin',.015,.003)
    f.plate((0,.163,.263),(.081,.089,.048),'iron',.011,.003)
    f.studs(0,0,.071,.367,.52,.011)
    stencil(f,'RELAY',0,-.228,.071,.041,'white')
    for i in [-1,1]:
        path=[f.p(.172*cos(pi*j/16),-.011+.191*sin(pi*j/16),.195+i*.022) for j in range(17)]
        hose(path,.008,'iron',8)
    path=[f.p(.166*cos(pi*j/16),-.008+.186*sin(pi*j/16),.195) for j in range(2,15)]
    hose(path,.019,'rubber',10)
    for k in [-1,1]:
        g=Basis(f.p(.157*k,-.081,.196),-k*f.n,Z)
        g.disc((0,0,-.017),.086,.051,'rubber',20,.012)
        g.disc((0,0,.013),.083,.039,'indigo',18,.006)
        g.disc((0,0,.03),.065,.023,'orange',18,.004)
        g.disc((0,0,.042),.033,.017,'graphite',18,.003)
        f.plate((k*.172,-.034,.196),(.041,.099,.057),'iron',.013,.003)
    flex([f.p(-.181,-.074,.202),f.p(-.191,-.096,.317),f.p(-.122,-.137,.37),
          f.p(-.022,-.165,.402)],.006,'graphite',8,5)
    rod(f.p(-.047,-.156,.394),f.p(.01,-.166,.407),.015,'rubber',12,.004)
    # The handset cable has a short strain-relieving spiral.
    points=[f.p(.181,-.093,.19),f.p(.213,-.177,.18)]
    for j in range(69):
        a=tau*j/7
        points.append(f.p(.223+.016*cos(a),-.193-.0041*j,.162+.016*sin(a)))
    points+=[f.p(.204,-.539,.153),f.p(.15,-.571,.137),f.p(.066,-.568,.089),f.p(.02,-.523,.041)]
    hose(points,.0036,'rubber',7)
    f.plate((0,-.521,.03),(.162,.137,.093),'iron',.029,.005)
    f.disc((.021,-.529,.086),.032,.051,'rubber',13,.004)
    solid('Handset',f.p(0,-.114,.182),(.385,.505,.946))


def keepsake():
    """A printed, hand-plotted souvenir fitted to the left bulkhead."""
    part('RangePrint')
    f=wall('x',1,-4.351,-1.289,2.213)
    f.plate((0,0,.026),(1.023,1.169,.066),'quilt',.052,.004)
    f.plate((0,0,.059),(.978,1.114,.026),'linen',.021,.002)
    f.plate((0,.04,.072),(.864,.902,.014),'display',.011,.001)
    f.studs(0,0,.061,.936,1.064,.011,hero=True)
    # A cut-paper crescent, two volcanic ridges and a sun just above the horizon.
    f.disc((-.124,.085,.083),.302,.006,'rangeviolet',40,.001)
    f.disc((-.038,.138,.089),.281,.005,'display',40,.001)
    f.disc((.263,-.114,.092),.061,.004,'orange',24,.001)
    for i in range(6):
        u,v=[(.291,.264),(-.321,.367),(.066,.086),(.326,.121),(-.173,.233),(-.392,.262)][i]
        f.line((u-.014,v),(u+.014,v),.094,.004,'white')
        f.line((u,v-.014),(u,v+.014),.094,.004,'white')
    for j,shade in enumerate(('apricot','bay','graphite')):
        row=[(-.431+i*.862/14,-.162-.079*j+.049*cos(i*.81+j)+.024*sin(i*1.74+j)) for i in range(15)]
        f.ink([(-.431,-.409),(.431,-.409)]+row[::-1],.096+j*.002,shade)
    for j,shade in enumerate(('rangeamber','rangejade','rangeviolet')):
        arc(f,-.113,.078,.314+j*.024,.314+j*.024,.067,1.757,.104,.013,shade,17)
    stencil(f,'NOOR / ORBIT',0,-.484,.078,.045,'ink')


def build():
    station()
    optics()
    seats()
    trajectory()
    stowage()
    flight_notes()
    headset()
    keepsake()
