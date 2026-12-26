"""Field hardware on the service side of the pressure boundary."""
from math import cos,sin,pi,tau,sqrt,atan2
from fabricate import X,Y,Z,Basis,V,TOP,wall,rod,bar,flex,hose,part
from hatches import pipe_union,crest,lamps


def jack(x,y,side,lock,index):
    """Spherical seat, spreader pad, dust gaiter, ram, screw retainer and yoke."""
    g=TOP.at(x,y)
    foot=.34 if lock else .435
    g.radial((0,0,0),[(foot*.91,0),(foot,.022),(foot,.058),(foot*.78,.070),
                      (foot*.49,.146),(foot*.37,.158)],'titanium',24)
    g.rim((0,0,.067),foot*.962,foot*.881,.033,'iron',24)
    for i in range(8):
        s=tau*i/8
        h=g.at(0,0,0,s)
        rod(h.p(foot*.38,0,.162),h.p(foot*.817,0,.088),.018,'iron',8)
        h.stud(foot*.804,0,.093,.014,finish='bright',base='iron')
    g.radial((0,0,0),[(.124,.142),(.149,.176),(.129,.222),(.101,.236)],'iron',20)
    g.disc((0,0,.389),.082,.338,'bright',28)
    for i in range(4):
        g.disc((0,0,.24+i*.026),.103,.021,'rubber',18)
    g.disc((0,0,.619),.132,.378,'graphite',20)
    g.disc((0,0,.474),.159,.052,'bright',20)
    g.disc((0,0,.731),.148,.111,'bay',24)
    for dy in [-.166,.166]:
        g.plate((0,dy,.733),(.304,.08,.433),'shadow',.042,.013)
        a=(x-side*(.671 if lock else .852),y+dy,.617)
        b=(x,y+dy,.789)
        bar(a,b,.081,.14,'iron',.018,.008)
        # Seat the upper arm in the outer jacket. The floor and liner turn
        # sharply at this station and a deeper brace would enter the cabin.
        bar((x-side*(.379 if lock else .497),a[1],1.093),(x,y+dy,.799),.087,.12,'linen',.015,.007)
        c=V((x,y,.804))
        rod(c+Y*(dy*1.24),c+Y*(dy*1.43),.075,'iron')
        rod(c+Y*(dy*1.42),c+Y*(dy*1.56),.043,'brass',6)
    g.plate((0,0,.955),(.363,.473,.1),'graphite',.049,.013)
    g.plate((0,0,1.038),(.316,.437,.087),'linen',.049,.013)
    g.studs(0,0,1.083,.231,.326,.019,hero=True)
    f=wall('x',side,abs(x)+.156,side*y)
    f.plate((0,.784,.012),(.385,.207,.048),'graphite',.018,.005)
    f.label('J0'+str(index),0,.793,.037,.065,'white',gap=.19)
    f.plate((0,.704,.04),(.284,.021,.011),'saffron',.004,.002)
    for s in [-1,1]:
        a=V((x-side*(.77 if lock else .928),y+s*(.391 if lock else .732),.612))
        b=V((x-side*.076,y+s*.059,.352))
        rod(a,b,.043,'bright')
        rod(a,a.lerp(b,.58),.061,'graphite')
        rod(a.lerp(b,.545),a.lerp(b,.588),.067,'bay')
        rod(a.lerp(b,.503),a.lerp(b,.53),.064,'titanium')
    flex([g.p(.107*side,.072,.582),g.p(.139*side,.188,.502),g.p(.009*side,.263,.356),
          g.p(-.244*side,.191,.397),g.p(-.447*side,.081,.685)],.019,'rubber')


def runner(side,lock):
    ys=(-1.147,1.089) if lock else (-3.949,0,3.949)
    w=2.155 if lock else 3.21
    for k,y in enumerate(ys):
        jack(side*w,y,side,lock,k+1+len(ys)*(1 if side<0 else 0))
    y0,y1=(1.134,-1.276) if lock else (4.134,-4.134)
    l=y0-y1
    x=2.023 if lock else 3.038
    f=wall('x',side,x)
    f.plate(((y0+y1)*.5*side,1.225,0),(l,.264,.194),'iron',.024,.009)
    f.plate(((y0+y1)*.5*side,1.228,.12),(l-.019,.207,.092),'chute',.026,.011)
    for i,mat in enumerate(['thermal','bright']):
        a=x+.205
        r=.049 if not i else .036
        z=1.165+i*.112
        pts=[(side*(x-.212),y1-.192,z),(side*x,y1-.20,z),(side*(a-.048),y1-.145,z),
             (side*a,y1-.071,z),(side*a,y1+.053,z),(side*a,y0-.073,z),
             (side*a,y0+.085,z),(side*(a-.065),y0+.159,z),(side*x,y0+.19,z),
             (side*(x-.227),y0+.183,z)]
        hose(pts,r,mat,18)
        bars=5 if lock else 13
        for k in range(bars):
            y=y1+.068+(l-.136)*k/(bars-1)
            rod((side*a,y-.029,z),(side*a,y+.029,z),r*1.126,'titanium',16)
            if not i:
                f.plate((side*y,1.224,.224),(.09,.285,.094),'graphite',.021,.006)
                for z1 in (1.153,1.29):
                    f.stud(side*y,z1,.275,.012,hero=True)
    if not lock:
        for dy in (-2.005,2.005):
            f.plate((dy,1.28,.219),(.612,.227,.157),'linen',.038,.009)
            f.plate((dy,1.28,.314),(.475,.158,.06),'rubber',.029,.006)
            for j in range(3):
                pipe_union(f,dy-.133+.133*j,1.28,.348,.045,'blue' if j!=1 else 'bay')
            # Plugs and line tags leave a visible maintenance break along the sill.
            f.label('A',dy-.27,1.293,.306,.044,'ink')
            f.label('B',dy+.27,1.293,.306,.044,'ink')


def roof(lock):
    height=4.018 if lock else 4.40
    part('LockRoof' if lock else 'HabRadiators')
    b=TOP.at(0,0,height)
    # Ribbed heat rejection plates. Face out to black sky rather than at the dust.
    for side in [-1,1]:
        span=1.087 if lock else 1.32
        center=.498 if lock else .742
        ys=(-.16,) if lock else (-3.51,-1.17,1.17,3.51)
        for n,y in enumerate(ys):
            g=b.at(center*side,y)
            w=.78 if lock else 1.224
            l=2.3 if lock else 1.988
            g.plate((0,0,.049),(w,l,.087),'graphite',.087,.012)
            g.frame((0,0,.092),(w-.011,l-.015,.058),(w-.19,l-.178),'shadow',.067,.027,.011)
            g.plate((0,0,.093),(w-.141,l-.135,.033),'chute',.04,.006)
            for i in range(23 if not lock else 15):
                k=i-(11 if not lock else 7)
                g.plate((k*(w-.253)/(22 if not lock else 14),0,.117),(.029,l-.22,.032),
                        'slate' if not n%2 else 'iron',.007,.003,1)
            for i in [-1,1]:
                g.plate((0,i*l*.19,.13),(w-.114,.024,.019),'titanium',.008,.004)
                g.plate((i*(w/2-.068),0,.128),(.034,l-.234,.023),'thermal',.007,.004)
            g.studs(0,0,.123,w-.12,l-.124,.019)
            g.label('HT '+str(n+1),0,-l/2+.051,.124,.042,'ink')
        if not lock:
            for i,y in enumerate((-3.516,-1.172,1.172,3.516)):
                g=b.at(side*1.62,y)
                g.handhold(0,0,.04,1.513,.131,.024,'orange',vertical=True)
                for j in [-.718,.718]:
                    g.plate((0,j,.032),(.215,.294,.06),'graphite',.029,.005)
                    g.studs(0,j,.064,.163,.191,.012)
                for j in (-.235,.235):
                    g.plate((0,j,.115),(.065,.041,.118),'titanium',.015,.005)
    if not lock:
        for x,col in [(-.067,'rubber'),(.067,'thermal')]:
            rod((x,-4.415,height+.129),(x,4.416,height+.129),.038,col)
        for i,y in enumerate((-4.344,-2.34,-1.14,0,1.14,2.34,4.344)):
            b.plate((0,y,.133),(.29,.116,.108),'iron',.026,.012)
            b.studs(0,y,.189,.18,.063,.013)


def side_lock(side):
    f=wall('x',side,2.044)
    # Replaceable sorbent flask with scalloped necks at the boarding end.
    center=side*.943
    x=side*2.257
    g=TOP.at(x,.943)
    g.radial((0,0,0),[(.069,1.469),(.073,1.539),(.132,1.571),(.158,1.62),
              (.171,1.68),(.171,2.74),(.16,2.805),(.125,2.865),(.07,2.896),(.064,2.949)],
             'linen',26)
    for h0 in [1.7,2.734]:
        g.disc((0,0,h0),.183,.074,'graphite',24)
        g.disc((0,0,h0+.043),.181,.017,'bright',24)
        f.plate((center,h0,.161),(.298,.119,.199),'iron',.035,.01)
    g.disc((0,0,2.491),.174,.261,'bay',26)
    g.disc((0,0,2.957),.077,.079,'titanium',12)
    flex([(x,.943,2.977),(x,.89,3.121),(x,.602,3.181),(x,.411,3.098),
          (side*2.024,.392,3.072)],.034,'rubber')
    flex([(x,.943,1.477),(x,.88,1.404),(x,.61,1.41),(side*2.12,.519,1.266)],.029,'bright')
    f.plate((center,2.225,.389),(.196,.251,.02),'graphite',.013,.003)
    f.label('O2',center,2.235,.402,.071,'white')
    f.handhold(-1.398*side,2.194,.019,1.28,.124,.024,vertical=True)


def ramp():
    """4 m run at rise/run 0.225, in the airlock's local coordinates."""
    part('LockRamp')
    length=sqrt(4**2+.9**2)
    f=Basis((0,1.80,.90),X,(0,4,-.9))
    f.plate((0,length/2,-.077),(2.229,length,.144),'iron',.079,.016)
    f.plate((0,length/2,-.041),(1.93,length-.097,.074),'chute',.055,.012)
    for side in (-1,1):
        for x,mt in ((.953,'saffron'),(1.032,'linen')):
            w=.037 if x<1 else .108
            f.plate((x*side,length*.5,-.011),(w,length-.124,.043),mt,.014,.006)
        for i in range(26):
            y=.14+i*(length-.28)/25
            f.stud(1.036*side,y,.012,.014,hero=i%3==0)
    for i in range(29):
        y=.126+i*(length-.252)/28
        f.plate((0,y,-.011),(1.836,.112,.032),'slate',.022,.006)
        for j in range(6):
            x=(j-2.5)*.289
            f.plate((x,y,.006),(.239,.034,.005),'rubber',.016,.001,2)
        f.plate((0,y+.045,.006),(1.793,.019,.009),'bright',.006,.001,1)
        if i%7==0:
            for s in [-1,1]:
                f.plate((.802*s,y,.012),(.151,.055,.011),'soft',.009,.002)
    for y in [.062,length-.059]:
        f.plate((0,y,.007),(2.153,.094,.027),'graphite',.012,.004)
        f.stripes(0,y,.021,2.025,.079,'orange',21)
    for side in [-1,1]:
        part('RampRailPort' if side<0 else 'RampRailStarboard')
        x=1.111*side
        for j in range(5):
            y=.209+j*(length-.43)/4
            o=f.p(x,y,-.034)
            f.plate((x,y,-.079),(.211,.214,.126),'graphite',.029,.008)
            for s in [-1,1]:
                f.stud(x-.069*side,y+s*.057,-.012,.014)
            rod(o,o+Z*1.037,.032,'orange')
            rod(o-Z*.044,o+Z*.17,.063,'iron',16)
            rod(o+Z*.149,o+Z*.195,.055,'bright',16)
            for z in [.503,.969]:
                rod(o+Z*z,o+Z*(z+.080),.042,'graphite',14)
            if j==0:
                rod(o+Z*.323,o+Z*.389,.037,'soft',16)
        # Rounded ends curve down into the uprights. Avoid sharp ends near a suit.
        pts=[f.p(x,.209,.01)+Z*.73,f.p(x,.209,.01)+Z*.932,f.p(x,.223,.01)+Z*.999,
             f.p(x,.264,.01)+Z*1.04,f.p(x,.331,.01)+Z*1.056,
             f.p(x,length-.352,.01)+Z*1.056,f.p(x,length-.27,.01)+Z*1.035,
             f.p(x,length-.228,.01)+Z*.982,f.p(x,length-.221,.01)+Z*.937,
             f.p(x,length-.221,.01)+Z*.742]
        hose(pts,.042,'orange',18)
        rod(f.p(x,.215,.0)+Z*.513,f.p(x,length-.211,.0)+Z*.513,.022,'orange')
        for y in (.455,1.748,2.327,3.517):
            rod(f.p(x,y,.01)+Z*1.056,f.p(x,y+.136,.01)+Z*1.056,.044,'linen',18)
        part('RampTruss')
        for i in range(3):
            a=f.p(x,.23+i*1.116,-.119)
            b=f.p(x,1.346+i*1.116,-.119)
            c=V((a.x,a.y,.047))
            d=V((b.x,b.y,.047))
            bar(a,c,.093,.104,'iron')
            bar(c,b,.052,.067,'shadow')
            bar(c,d,.069,.088,'graphite')
            TOP.plate(c,(.261,.236,.089),'titanium',.026,.008)
        rod((x,1.85,.757),(x+.158*side,1.85,.757),.149,'graphite')
        rod((x+.131*side,1.85,.757),(x+.176*side,1.85,.757),.116,'bright')
        rod((x+.161*side,1.85,.757),(x+.183*side,1.85,.757),.074,'bay',8)


def finish_yard(lock):
    part('LockLandingGear' if lock else 'HabLandingGear')
    for s in [-1,1]:
        runner(s,lock)
        if lock:
            side_lock(s)
    roof(lock)
    if lock:
        ramp()
