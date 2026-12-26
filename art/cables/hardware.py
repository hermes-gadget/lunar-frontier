"""Field socket irons. Blender +Y points from panel into cable. All dimensions in metres."""
from math import tau, sin, cos
from tooling import Batch, mat, frame, V, X, Y, Z, PLAN, FRONT
O=V((0.,0.,0.))
LR=(-1,1)
PITCH=.212
STYLE={
    'seal': ('1c2127',.11,.76), 'black': ('111820',.24,.63),
    'graphite': ('38424c',.33,.59), 'rib': ('2d353d',.098,.79),
    'alloy': ('afb6b4',.78,.36), 'steel': ('65747a',.72,.38),
    'brass': ('ebb176',.77,.275), 'copper': ('bd7547',.86,.363),
    'ivory': ('eceade',.15,.32), 'sun': ('f4892e',.29,.382),
    'oxide': ('a8421a',.31,.51), 'orange': ('e8601a',.285,.436),
    'closed': ('59f7ec',.15,.32,1), 'open': ('ff9933',.17,.34,2),
    'contact': ('8cb4b4',.27,.28,3),
}


def palette():
    for key,values in STYLE.items():
        mat(key,*values[:3])


def pin(b,p,n,r):
    b.turn(p,n,[(-r*.16,1.25*r,'seal'),(r*.12,1.25*r,'steel'),(r*.19,r)],'steel',10)
    b.turn(p,n,[(0.,r),(.45*r,r,'alloy'),(.59*r,.83*r),(.59*r,.43*r,'black'),(.3*r,.39*r,'black')],'alloy',6,False)


def vanes(b,centre,axis,diameter,length,n):
    for i in range(n):
        t=tau*i/n
        u=X*cos(t)-Z*sin(t)
        v=axis.cross(u)
        b.box(centre+v*(diameter*.5),(.011,length,.004),'graphite',.002,0,frame(u,axis))


def receiver():
    """Front dock. Its keyed flange stays fixed even as the spherical gland slews."""
    b=Batch('Receiver')
    b.turn(O,Y,[(-.019,.061,'graphite'),(-.001,.066,'steel'),(.003,.075,'black'),
        (.009,.079,'brass'),(.015,.079,'copper'),(.019,.076,'seal'),(.024,.074,'steel'),
        (.031,.082,'ivory'),(.058,.082,'alloy'),(.062,.076,'black'),
        (.073,.073,'sun'),(.079,.073,'graphite'),(.111,.067,'seal'),(.124,.058)],'seal',22)
    for s in LR:
        normal=X*s
        p=Y*.044+normal*.078
        b.box(p,(.033,.045,.014),'alloy',.006,.001,frame(Y*s,Z))
        pin(b,p+normal*.007,normal,.01)
    for s in LR:
        b.box(Z*.082*s+Y*.045,(.023,.02,.004),'orange',.002,0,PLAN)
    vanes(b,Y*.095,Y,.14,.022,12)


def saddle():
    """High feeder clamp. Rear collar, fork webs, copper bypass and split hinge pins."""
    b=Batch('Saddle')
    b.turn(O,Y,[(-.026,.069,'black'),(-.014,.077,'steel'),(.006,.092,'copper'),
        (.016,.093,'brass'),(.02,.095,'black'),(.023,.115,'alloy'),(.037,.117,'graphite'),
        (.086,.117,'alloy'),(.092,.112,'black'),(.096,.10,'orange'),(.124,.10,'oxide'),
        (.128,.093,'steel'),(.158,.094,'black'),(.165,.086,'alloy'),(.198,.078)],'graphite',28)
    for s in LR:
        # Split cheek plates sit clear of the ceramic underside.
        n=X*s
        f=frame(Y,s*Z)
        p=n*.097
        path=[(.025,-.049),(.042,-.081),(.079,-.086),(.139,-.094),(.241,-.065),
              (.259,-.026),(.249,.049),(.19,.065),(.097,.079),(.048,.07),(.027,.043)]
        b.prism(p,[(y,z*s) for y,z in path],.033,'ivory',f,.004)
        skin=[(.092,.045),(.121,-.063),(.203,-.05),(.225,-.013),(.215,.021)]
        b.prism(p+n*.0177,[(y,z*s) for y,z in skin],.004,'seal',f,.0012)
        b.beam(p+n*.021+Y*.125-Z*.046,p+n*.021+Y*.197+Z*.008,.013,.006,'orange',.001,up=n)
        for y,z,r in [(.06,.023,.023),(.072,-.043,.012),(.216,-.017,.023)]:
            q=p+n*.023+Y*y+Z*z
            b.turn(q,n,[(-.018,r*1.22,'seal'),(.004,r*1.22,'steel'),(.008,r,'steel')],'alloy',14)
            pin(b,q+n*.01,n,r*.72)
        # Retaining braid locked into the rear compression band and forward bail.
        p=n*.062
        b.pipe([p+Y*.056-Z*.079,p+Y*.056-Z*.135,p+Y*.152-Z*.161,
                p+Y*.235-Z*.121,p+Y*.235-Z*.055],.011,'copper',.02,10)
        b.turn(p+Y*.058-Z*.113,-Z,[(-.03,.02,'steel'),(.002,.018,'black'),(.011,.016)],'black',12)
        b.turn(p+Y*.235-Z*.107,-Z,[(-.03,.019,'black'),(.001,.018,'steel'),(.011,.015)],'steel',12)
        b.turn(p+Y*.059+Z*.085,Z,[(0.,.023),(.028,.023,'orange'),(.033,.019)],'graphite',14)
        pin(b,p+Y*.059+Z*.119,Z,.012)
    b.box((0,.061,.121),(.176,.062,.023),'orange',.012,.003)
    b.box((0,.061,.1345),(.058,.042,.004),'graphite',.007)
    # Insulator and latch alignment index.
    for s in LR:
        b.beam((.019*s,.049,.137),(0,.073,.137),.007,.003,'ivory',0)
    b.box((0,.219,-.096),(.199,.055,.029),'orange',.008,.004)
    b.box((0,.222,-.113),(.115,.026,.005),'seal',.004)


def bridge():
    """One section of rail between adjacent glands. Copper rails shoulder the branch tray."""
    b=Batch('Bridge')
    b.box((0,-.047,0),(PITCH,.055,.093),'graphite',.006,.004)
    for s in LR:
        b.box((0,-.043,.049*s),(PITCH,.06,.009),'steel',.002,.001)
        b.box((0,-.036,.055*s),(PITCH,.033,.004),'ivory',.001)
        b.shaft((-.102,-.014,.025*s),(.102,-.014,.025*s),.01,'copper',10)
    for i in range(-1,2):
        b.box((i*.012,-.009,0),(.006,.006,.012),'orange',.001)
    b.box((0,-.075,0),(.025,.012,.088),'black',.003,.001)
    for s in LR:
        b.box((0,-.045,.057*s),(.019,.061,.007),'sun',.002,.001)
        b.bolt((0,-.045,.061*s),Z*s,.006)


def heel():
    """Fixed spherical seat in the end of the tray."""
    b=Batch('Heel')
    b.box((0,-.052,0),(.16,.156,.055),'graphite',.031,.003,FRONT)
    b.box((0,-.023,0),(.151,.148,.014),'ivory',.03,.002,FRONT)
    b.turn(O,Y,[(-.026,.072,'black'),(-.01,.073,'brass'),(-.006,.073,'graphite'),
                 (.006,.068,'alloy'),(.017,.064,'black'),(.019,.059)],'seal',20)
    for s in LR:
        for t in LR:
            pin(b,(.053*s,-.016,.054*t),Y,.0067)
        b.box((.076*s,-.047,0),(.015,.047,.062),'orange',.006,.002)
        b.bolt((.084*s,-.051,0),X*s,.01)
    b.box((0,-.037,.076),(.058,.028,.008),'black',.003,.001)


def contact_window(b,n):
    """Mechanical contact strip. Bright horizontal bridge or raised diagonal blade."""
    u=Y
    v=n.cross(u)
    f=frame(u,v)
    centre=Y*.085+n*.069
    b.box(centre,(.105,.05,.015),'alloy',.007,.0012,f)
    p=centre+n*.0083
    b.box(p,(.101,.046,.004),'black',.005,.001,f)
    p+=n*.0025
    # The open throw appears above the bridge. Its pads remain readable in shade.
    for s in LR:
        b.box(p+u*.037*s-v*.009,(.014,.014,.002),'contact',.002,0,f)
    b.box(p-v*.009,(.059,.008,.0024),'closed',.001,0,f)
    delta=(u*.048+v*.025).normalized()
    b.box(p+v*.003,(.058,.008,.0016),'open',.001,0,frame(delta,n.cross(delta)))


def boot():
    """Rotating gland and replaceable corrugated jacket. Cable leaves at +.231."""
    b=Batch('Boot')
    b.turn(O,Y,[(-.036,.047,'black'),(-.019,.062,'graphite'),(.003,.067,'steel'),
         (.021,.069,'black'),(.027,.067,'brass'),(.033,.068,'black'),(.037,.065,'steel'),
         (.128,.065,'black'),(.134,.067,'orange'),(.145,.068,'sun'),(.151,.066,'steel'),
         (.155,.059,'seal'),(.168,.054,'rib'),(.223,.051,'rib'),(.231,.047)],'seal',20)
    for s in LR:
        b.turn(Y*.016+X*.061*s,X*s,[(-.01,.019,'black'),(.006,.018,'orange'),
                    (.012,.018,'oxide'),(.016,.015)],'alloy',12)
        pin(b,Y*.016+X*.077*s,X*s,.009)
    for n in [Z,-Z,X,-X]:
        contact_window(b,n)
    for i in range(4):
        y=.164+.016*i
        r=.059-.0018*i
        b.turn(Y*y,Y,[(-.005,.051,'black'),(-.004,r,'graphite'),(.002,r,'rib'),
             (.004,r-.002,'black'),(.006,.051)],'seal',16,caps=False)
    for s in LR:
        for t in LR:
            n=(X*s+Z*t).normalized()
            b.box(n*.067+Y*.085,(.025,.088,.009),'orange',.004,.002,frame(n.cross(Y),n.cross(n.cross(Y))))
            b.bolt(n*.072+Y*.051,n,.006)
            b.bolt(n*.072+Y*.12,n,.006)


def design():
    palette()
    receiver()
    saddle()
    bridge()
    heel()
    boot()
