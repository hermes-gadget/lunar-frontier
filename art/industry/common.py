"""Shared industrial hardware drawings. Blender Z is up. Metres throughout."""
from math import cos,sin,tau,pi
from fabricate import X,Y,Z,TOP,V,Basis,wall,rod,bar,hose,flex,part
from hatches import pipe_union,crest

MARKERS={}
MOVES={}


def marker(name,p):
    if name in MARKERS:
        raise ValueError('Duplicate socket '+name)
    MARKERS[name]=tuple(p)


def moving(name,p,motion):
    if name in MOVES:
        raise ValueError('Duplicate moving family '+name)
    part(name,p)
    MOVES[name]=motion


def fixed():
    MARKERS.clear()
    MOVES.clear()


def status(f,x,y,z,prefix,width=.53):
    """All illuminated operating strips on a machine share one replaceable node."""
    f.plate((x,y,z),(width,.142,.082),'graphite',.027,.007,2)
    f.plate((x,y,z+.039),(width-.053,.095,.027),'rubber',.018,.004,2)
    for s in (-1,1):
        f.stud(x+s*(width/2-.055),y,z+.061,.012)
    part(prefix+'Status')
    for i in range(3):
        f.plate((x+(i-1)*(width-.175)*.329,y,z+.059),((width-.175)*.277,.054,.027),
                'aqua',.014,.003,2)


def panel_name(f,x,y,z,title,role,w=.73,h=.635):
    g=f.at(x,y,z)
    g.plate((0,0,.005),(w,h,.041),'shell',.059,.007,4)
    size=min(h*.345,w*.732/(len(title)*.839-.167))
    g.label(title,0,.124*h,.028,size,'ink',gap=.167,weight=.147)
    g.label(role,0,-.194*h,.028,min(.102*h,.77*w/(len(role)*.882)),'ink',gap=.284,weight=.13)
    g.plate((0,-.351*h,.025),(w*.729,h*.079,.016),'bay',.008,.002,2)
    g.studs(0,0,.028,w-.083,h-.078,.011,hero=True)


def vent(f,x,y,z,w,h,rows=8,hot=False):
    g=f.at(x,y,z)
    g.plate((0,0,0),(w,h,.053),'graphite',.057,.009,4)
    g.plate((0,0,.023),(w-.069,h-.067,.027),'void',.033,.006)
    step=(h-.121)/rows
    for i in range(rows):
        y0=(i-(rows-1)/2)*step
        slat=Basis(g.p(0,y0,.058),g.u,g.v*.819-g.n*.574)
        slat.plate((0,0,0),(w-.138,step*.641,.019),'iron',.008,.003,1)
        if hot:
            part('PressHeat')
            g.plate((0,y0+step*.337,.038),(w-.146,step*.493,.011),
                    'hot' if i not in (0,rows-1) else 'ember',.004,.002,1)
            part('PressFurnace')
    g.studs(0,0,.031,w-.071,h-.071,.013,hero=True)


def beacon(x,y,z,prefix):
    """Caged work signal, with a separate emission object for state binding."""
    g=TOP.at(x,y,z)
    g.disc((0,0,.045),.164,.101,'graphite',20)
    g.disc((0,0,.106),.131,.047,'iron',20)
    g.disc((0,0,.227),.109,.224,'chute',20)
    g.disc((0,0,.355),.125,.041,'shell',20)
    for j in range(6):
        h=g.at(0,0,0,j*tau/6)
        rod(h.p(.121,0,.099),h.p(.121,0,.346),.009,'iron',8,0)
    part(prefix+'Status')
    for z in [.193,.269]:
        g.disc((0,0,z),.111,.055,'aqua',24)


def pad(x,y,z=.51,r=.361):
    g=TOP.at(x,y)
    g.radial((0,0,0),[(r*.95,0),(r,.023),(r,.065),(r*.64,.121),(r*.47,.132)],
             'titanium',20)
    g.disc((0,0,.063),r*.932,.031,'iron',20)
    g.rim((0,0,.094),r*.846,r*.781,.025,'graphite',18,.002)
    g.disc((0,0,.174),r*.451,.126,'iron',16)
    g.disc((0,0,.32),r*.264,.287,'bright',20)
    g.disc((0,0,z-.097),r*.51,.242,'blue',16)
    g.disc((0,0,z-.181),r*.542,.044,'bay',16)
    for i in range(6):
        a=g.at(0,0,0,tau*i/6)
        a.stud(r*.783,0,.11,.019,hero=True)
    g.plate((0,0,z+.025),(r*1.74,r*1.746,.114),'iron',.052,.013)
    g.studs(0,0,z+.082,r*1.37,r*1.37,.021)


def machine_base(prefix,width,depth,bus_label=True):
    """Cross-braced saddle with ground anchors and an embedded through track."""
    import track
    part(prefix+'Saddle')
    w=width-.248
    d=depth-.219
    for side in (-1,1):
        for end in (-1,1):
            x=side*(width*.5-.473)
            y=end*(depth*.5-.428)
            pad(x,y)
            for k in (-1,1):
                arm=.309 if prefix=='Digger' and end>0 else .73
                rod((x,y+k*.159,.242),(x-side*arm,y+k*.159,.564),.044,'iron',12)
                rod((x,y+k*.159,.242),(x-side*arm*.448,y+k*.159,.386),.059,'graphite',12)
        if prefix=='Digger' and side>0:
            spans=[(-2.011,.708),(-.386,.426),(2.043,.628)]
        else:
            spans=[(0,w)]
        for x,span in spans:
            TOP.plate((x,side*(d*.5-.473),.597),(span,.856,.177),'blue',.077,.017)
            TOP.plate((x,side*(d*.5-.473),.667),(span-.109,.801,.061),'linen',.043,.008)
        if len(spans)>1:
            # Local guards protect the supports, leaving the drill and rotor
            # contact patches exposed to the operator at normal eye height.
            f=wall('y',1,d*.5+.002)
            for x,span in spans:
                f.plate((-x,.606,0),(span-.033,.239,.116),'graphite',.026,.007)
                f.plate((-x,.616,.057),(span-.119,.154,.037),'orange',.018,.005)
                f.stripes(-x,.612,.078,span-.149,.118,'ink',4 if span<.5 else 7)
                for s in [-1,1]:
                    f.stud(-x+s*(span/2-.051),.619,.062,.017,hero=True)
            continue
        TOP.plate((0,side*(d*.5-.057),.589),(w-.092,.122,.144),'iron',.024,.006)
        f=wall('y',side,d*.5+.002)
        for j in range(7):
            x=(j-3)*.648
            f.plate((x,.595,.016),(.569,.141,.057),'graphite',.022,.005,2)
            f.plate((x,.594,.045),(.309,.047,.011),'orange' if j%3==0 else 'slate',.009,.002,1)
            for k in (-1,1):
                f.stud(x+k*.232,.594,.049,.013,hero=True)
        f=wall('x',side,w*.5)
        f.plate((0,.555,0),(d-.147,.24,.174),'blue',.054,.011)
        f.plate((0,.556,.082),(1.613,.148,.037),'chute',.026,.007)
        f.stripes(0,.557,.102,1.452,.112,'orange',14,lean=.32*side)
    for x in [-1.864,-.877,.877,1.864]:
        trim=.786 if prefix=='Digger' and abs(x)<1 else 0
        TOP.plate((x,-trim/2,.524),(.298,d-.361-trim,.206),'graphite',.046,.011)
        TOP.plate((x,-trim/2,.631),(.198,d-.416-trim,.078),'iron',.031,.006)
    # Rotate the canonical +Y path so the material flow is now along +X.
    track.rail_run(TOP.at(0,0,0,-pi/2),5,False)
    marker('RailLeft',(-2.5,0,1.05))
    marker('RailRight',(2.5,0,1.05))
    marker('RailStation',(0,0,1.05))
    marker('LoadPad',(0,0,1.35))
    marker('PowerPort',(1.91,-(d*.5+.088),.961))
    f=wall('y',-1,d*.5-.116)
    f.plate((1.91,.962,0),(.632,.582,.183),'graphite',.057,.013)
    f.plate((1.91,.962,.103),(.539,.434,.078),'shell',.048,.008)
    for i in (-1,1):
        pipe_union(f,1.91+i*.108,.956,.148,.066,'mint' if i<0 else 'bay')
    if bus_label:f.label('BUS',1.91,1.103,.146,.039,'ink')
    f.studs(1.91,.964,.145,.459,.329,.013,hero=True)


def fence(a,b,z,mat='orange'):
    a=V((a[0],a[1],z))
    b=V((b[0],b[1],z))
    v=(b-a).normalized()
    for p in (a,b):
        rod(p-Z*.039,p+Z*.801,.027,mat,12)
        rod(p-Z*.029,p+Z*.104,.055,'iron',14)
        rod(p+Z*.413,p+Z*.463,.037,'graphite',12)
    hose([a+Z*.712,a+Z*.811,a+Z*.863+v*.026,a+Z*.891+v*.08,
          b+Z*.891-v*.08,b+Z*.863-v*.026,b+Z*.811,b+Z*.712],.037,mat,14)
    rod(a+Z*.438,b+Z*.438,.021,mat,10)
    for k in (.26,.73):
        p=a.lerp(b,k)
        rod(p+Z*.891-v*.068,p+Z*.891+v*.068,.039,'white',14)


def cable(a,b,r=.046,m='rubber'):
    a,b=V(a),V(b)
    span=(b-a).length
    pts=[a,a.lerp(b,.192)-Z*.157*span,(a+b)*.5-Z*.212*span,a.lerp(b,.8)-Z*.173*span,b]
    flex(pts,r,m,12,5)
    for x,y in [(a,pts[1]),(b,pts[3])]:
        rod(x,x.lerp(y,.274),r+.017,'iron',12)
