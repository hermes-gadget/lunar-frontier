"""Sealed mobile base, link shoes, paired drive hubs and the sliding tool arm."""
from atelier import *

ROOT = Y*3.94
AXLE = .715
RADIUS = .349
CENTRE = .398
LINKS = 32
SPACING = (AXLE*4+tau*RADIUS)/LINKS
HINGE = V((0,-.16,1.24))


def running_gear():
    shoes = Part('Shoes',ROOT-Y*AXLE+Z*(CENTRE+RADIUS))
    hubs = Part('Hubs',ROOT+Y*AXLE+Z*CENTRE)
    for s in BOTH:
        a=X*s
        c=a*1.118
        # Link lugs share the hinge with the next cleat. Positive Z faces outward.
        shoes.box(c,(.512,.149,.058),'grid',.015)
        shoes.box(c+Z*.034,(.462,.048,.03),'armor',.01)
        shoes.band(c+Y*.069,a,.51,.024,'ink',8)
        shoes.band(c+a*.258+Y*.069,a,.027,.019,'silver',8)
        if not shoes.low:
            shoes.box(c-Z*.042,(.074,.077,.065),'black',.015)
            shoes.box(c+a*.242+Z*.03,(.041,.078,.027),'silver',.01)
            shoes.box(c-a*.242+Z*.03,(.041,.078,.027),'silver',.01)
        # The drive hub and idler are visible through the gaps in the links.
        hub=c+a*.238
        hubs.band(c,a,.426,.307,'seal',28)
        hubs.turn(hub,a,[(-.06,.282),(-.015,.308,'silver'),(.001,.279,'ink'),
                         (.013,.23,'orange'),(.031,.194,'amber'),(.019,.132,'black'),
                         (.039,.119,'alloy'),(.059,.082)],'ink',28)
        hubs.band(hub+a*.061,a,.03,.065,'ink',6)
        for i in range(8):
            r=radial(i*tau/8)
            hubs.band(hub+a*.032+r*.157,a,.026,.023,'silver',6)
            if not hubs.low:
                hubs.band(hub+a*.009+r*.251,a,.025,.029,'black',10)
        for i in range(14):
            r=radial(i*tau/14)
            for t in BOTH:
                hubs.box(c+a*.136*t+r*.301,(.094,.054,.051),'titanium',0,0,
                         frame(radial(i*tau/14+pi/2),X))
    return shoes,hubs


def suspension(a,s):
    out=X*s
    plate=out*1.29
    a.box(out*1.09+Z*.36,(.458,1.37,.378),'rubber',.08,.012)
    for j in (-1,0,1):
        p=plate+Y*j*.403+Z*.234
        a.band(p,out,.146,.177,'seal',20)
        a.band(p+out*.065,out,.056,.136,'titanium',16)
        a.band(p+out*.096,out,.064,.084,'ink',12)
        a.lug(p+out*.128,out,.042)
        if j and not a.low:
            a.beam(p+out*.13,p+out*.13+Z*.302-Y*j*.17,.068,.043,'alloy',.005,up=out)
    a.box(plate+Z*.49,(.98,.227,.157),'armor',.072,.016,side(s))
    a.box(plate+out*.084+Z*.49,(.791,.13,.024),'ink',.038,0,side(s))
    a.box(plate+out*.106+Z*.49,(.552,.038,.012),'orange',0,0,side(s))
    for i in BOTH:
        a.lug(plate+out*.088+Y*(i*.411)+Z*.49,out,.035)


def recovery_plate(a):
    # Replaceable wear plate and a recessed two-cheek towing eye.
    p=V((0,.872,.492))
    a.box(p,(1.478,.437,.078),'armor',.084,.01,FRONT)
    a.box(p+Y*.038,(1.289,.316,.037),'ink',.042,.005,FRONT)
    a.box(p+Y*.059,(.525,.309,.032),'grid',.061,.006,FRONT)
    a.band(p+Y*.141,X,.322,.04,'silver',14)
    for s in BOTH:
        q=p+X*s*.117
        a.box(q+Y*.094,(.093,.186,.185),'orange',.03,.007)
        a.lug(q+Y*.14+X*.054*s,X*s,.042,not a.low)
        a.stripe(p+Y*.061+X*s*.449,FRONT,3,.093,.052,.12,'hazard')
        if not a.low:
            for h in BOTH:
                a.lug(p+Y*.04+X*s*.681+Z*h*.112,Y,.025)


def body():
    a=Part('Crawler',ROOT)
    a.box((0,0,.515),(1.82,1.755,.613),'ink',.174,.029)
    recovery_plate(a)
    a.box((0,0,.772),(1.982,1.745,.149),'armor',.2,.014)
    a.box((0,0,.867),(2.636,1.807,.182),'orange',.219,.025)
    a.box((0,-.105,.967),(2.16,1.528,.18),'ivory',.23,.017)
    a.band((0,-.16,1.039),Z,.138,.52,'ink',32)
    a.band((0,-.16,1.097),Z,.053,.475,'silver',36)
    a.turn(HINGE,Z,[(-.12,.464),(-.075,.455,'amber'),(-.03,.367),(-.015,.34)],'orange',28)
    a.band(HINGE,X,.724,.131,'titanium',20)
    for s in BOTH:
        suspension(a,s)
        out=X*s
        h=out*.39+HINGE
        a.band(h,out,.169,.18,'armor',20)
        a.band(h+out*.077,out,.081,.142,'ink',16)
        a.lug(h+out*.11,out,.078)
        cover=out*.904-Y*.174
        a.box(cover+Z*1.121,(.607,1.304,.333),'ivory',.135,.026)
        a.box(cover+Z*1.287,(.399,.762,.053),'grid',.082,.007)
        for i in range(6):
            a.box(cover+Y*(i-2.5)*.108+Z*1.319,(.302,.05,.045),'titanium',.015)
        cap=out*1.215-Y*.19+Z*1.115
        a.box(cap,(.819,.229,.031),'ink',.047,.005,side(s))
        a.stripe(cap+Y*.21+out*.018,side(s),3,.082,.043,.131,'amber')
        a.box(cap-Y*.134+out*.019,(.245,.052,.024),'pilot',.015,0,side(s))
        a.box(out*.935+Y*.49+Z*1.14,(.442,.31,.283),'grid',.068,.014)
        a.box(out*.935+Y*.652+Z*1.14,(.334,.173,.055),'seal',.056,.009,FRONT)
        for t in BOTH:
            a.band(out*(.936+t*.079)+Y*.69+Z*1.14,Y,.042,.061,'lamp',12)
        a.band((s*.12,-.758,1.16),Y,.285,.107,'ink',16)
        a.band((s*.12,-.86,1.16),Y,.085,.116,'alloy',16)
        # The side work strip overhangs the return track.
        a.box(out*1.319+Z*.878,(.94,.076,.035),'seal',.016,0,side(s))
        for i in BOTH:
            a.box(out*1.34+Y*i*.392+Z*.88,(.11,.055,.017),'lamp',.01,0,side(s))
        if a.low:continue
        a.pipe([(s*.558,-.17,1.07),(s*.52,-.65,1.12),(s*.31,-.83,1.17),
                (s*.12,-.67,1.17)],.039,'copper')
        for x in [.69,1.1]:
            for y in [-.59,.29]:
                a.lug((out*x+Y*y+Z*1.285),Z,.026)
    return a


def arm():
    # Positive Y points along the extension axis of each sliding stage.
    reach=(Y*1.42+Z*.44).length
    a=Part('Boom',ROOT+HINGE)
    a.box((0,.277,0),(.571,.576,.304),'ink',.061,.019)
    a.box((0,.246,.133),(.424,.41,.079),'ivory',.053,.014)
    a.box((0,.22,.18),(.316,.23,.021),'orange',.031)
    a.stripe((0,.22,.197),PLAN,3,.074,.048,.179)
    b=Part('Rams',ROOT+HINGE+Y*(reach-.607))
    b.box((0,.486,.006),(.437,.327,.218),'armor',.029,.013)
    for s in BOTH:
        x=X*.192*s
        a.band(x+Y*.29+Z*.008,Y,.564,.125,'orange',20)
        a.band(x+Y*.537,Y,.11,.133,'ink',16)
        a.band(x+Y*.568,Y,.092,.128,'copper',16)
        a.band(x+Y*.603,Y,.039,.126,'silver',16)
        a.pipe([x+Y*.041+Z*.12,x+Y*.079+Z*.21,x+Y*.464+Z*.21,
                x+Y*.49+Z*.109],.027,'copper')
        b.band(x+Y*.305,Y,.61,.083,'silver',16)
        b.band(x+Y*.52,Y,.133,.1,'titanium',16)
    return a,b


def cables():
    feed=Part('Feed')
    feed.band(O,Z,1.,.048,'orange',14)
    return_line=Part('Scavenge')
    return_line.band(O,Z,1.,.061,'rubber',14)
    return feed,return_line


def build():
    return [body(),*running_gear(),*arm(),*cables()]
