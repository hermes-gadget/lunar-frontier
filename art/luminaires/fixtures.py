"""External light fittings. Plate centre at the origin, Blender +Y out, +Z up."""
from tooling import *
from math import radians

FAMILY = {
    # Body span, depth of hinge, axis below horizontal, optical stand-off.
    'Cove': (.972, .293, 53., .094),
    'Crown': (.668, .302, 41., .090),
    'Deck': (.447, .161, 57., .051),
    'Distant': (.972, .293, 53., .094),
}
SIDES = (-1,1)


def finishes():
    mat('ceramic','ece7dc',.126,.454)
    mat('ivory','c2c9c4',.226,.437)
    mat('steel','9ea9b0',.705,.367)
    mat('chrome','d9dfe2',.89,.218)
    mat('dark','3a454b',.64,.435)
    mat('black','172027',.291,.545)
    mat('seal','0d151b',.076,.66)
    mat('copper','bb6238',.74,.411)
    mat('orange','f3751d',.249,.397)
    mat('amber','ffb65a',.056,.33,strength=1.8)
    mat('tile','ffe5c1',.03,.17,strength=1.7)
    mat('edge','f7fdff',.04,.24,strength=.7)
    for key,(surface,_) in materials.items():
        surface.name='Yard_'+key


def axis(down, yaw=0.):
    a, c = radians(down), radians(yaw)
    u=V((-cos(c),sin(c),0.))
    v=V((sin(c)*sin(a),cos(c)*sin(a),cos(a)))
    return frame(u,v)


def socket(name):
    _,depth,pitch,lens=FAMILY[name]
    return V((0.,depth,0.))+axis(pitch)[2]*(lens+.039)


def plate(b,w,h,depth,style):
    # Rib lands and a backed compression gasket overlap the mounting surface.
    b.box((0.,.002,0.),(w,h,.026),'seal',.035,.003,FRONT)
    b.box((0.,.023,0.),(w-.014,h-.018,.037),'ivory',.031,.004,FRONT)
    b.box((0.,.05,0.),(w*.61,h*.65,.031),'dark',.015,.002,FRONT)
    for s in SIDES:
        for r in SIDES:
            b.bolt((s*(w*.5-.044),.043,r*(h*.5-.038)),Y,.009,'chrome',True)
    # The two cheeks carry a continuous cross-pin behind the lamp.
    b.shaft((-w*.49,depth,0.),(w*.49,depth,0.),.036,'dark',12)
    for s in SIDES:
        at=X*s*w*.18
        outline=[(.027,-h*.36),(.027,h*.36),(.085,h*.36),
                 (depth+.031,.042),(depth+.043,-.023),(depth+.015,-.055),(.103,-.061)]
        b.prism(at,outline,.038,'ceramic',frame(Y,Z),.004)
        b.prism(at+s*X*.02,[(.061,-.027),(.07,.038),(depth-.066,.019),
                 (depth-.055,-.015)],.006,'black',frame(Y,Z))
        b.shaft(at+Y*depth-X*.032, at+Y*depth+X*.032, .049,'orange',16)
    cable=[(w*.35,.036,.006),(w*.35,depth*.45,.039),
           (w*.23,depth*.52,.099),(w*.085,depth*.42,.076),(w*.07,depth*.86,.039)]
    b.pipe(cable,.010,'black',.035,10)
    b.shaft((w*.35,.026,.006),(w*.35,.076,.006),.023,'steel',12)
    b.shaft((w*.35,.071,.006),(w*.35,.083,.006),.019,'copper',12)
    if style=='Crown':
        b.pipe([(-w*.3,.039,.014),(-w*.33,.161,-.053),(-w*.21,.22,-.088),
                (-.007,.23,-.083),(-.003,.27,-.015)],.011,'orange',.045,8)


def side_hinge(b,p,r,s):
    d=X*s
    b.shaft(p-d*.023,p+d*.015,r,'black',18)
    b.shaft(p+d*.013,p+d*.026,r*.87,'steel',18)
    b.shaft(p+d*.025,p+d*.033,r*.66,'orange',18)
    b.bolt(p+d*.035,d,.018 if r>.048 else .01,'chrome',True)
    for i in (-1,1):
        q=p+d*.028+Z*i*r*.761
        b.bolt(q,d,.004,'black')


def tray(b,p,w,h,depth,f,short=False):
    # Each tile bank is recessed behind a projecting cut-off lip. The
    # optical stripes are integral faces retained in the runtime geometry.
    u,v,n=f
    b.box(p-n*.011,(w,h,depth*1.19),'dark',.031,.005,f)
    b.box(p+n*depth*.33,(w+.002,h+.002,.038),'ceramic',.029,.004,f)
    b.box(p+n*depth*.57,(w-.033,h-.032,.033),'black',.018,.003,f)
    b.bezel(p+n*depth*.76,w-.042,h-.042,.017,.009,.015,'chrome',f,.001)
    b.box(p+n*depth*.77,(w-.065,h-.065,.02),'seal',.013,.001,f)
    count=4 if short else 6
    step=(w-.076)/count
    for i in range(count):
        q=p+u*(i-.5*(count-1))*step
        b.box(q+n*depth*.855,(step-.005,h-.081,.013),'edge',.008,.0014,f)
        b.box(q+n*depth*.941,(step-.011,h-.094,.007),'tile',.006,.001,f)
        b.box(q+n*depth*.98,(.003,h-.108,.004),'edge',0.,0.,f)
    for s in SIDES:
        for r in SIDES:
            q=p+u*s*(w*.5-.019)+v*r*(h*.5-.032)+n*(depth*.33+.019)
            b.bolt(q,n,.005,'dark')
    # Heat is radiated from unpainted copper fins on the rear casing.
    for i in range(7 if short else 11):
        x=(i/(6. if short else 10.)-.5)*(w-.122)
        b.box(p+u*x-n*depth*.865,(.012,h-.045,.062),'copper',.005,.002,f)
    for s in SIDES:
        b.box(p+u*s*(w*.5-.048)-n*depth*.81,(.034,h-.026,.055),'ivory',.011,.002,f)
    b.box(p+v*h*.494+n*.046,(w+.016,.029,.159),'ceramic',.012,.003,f)
    b.box(p+v*(h*.494-.016)+n*.069,(w-.012,.006,.106),'black',.003,0.,f)
    b.box(p+v*(h*.494+.001)+n*.129,(w*.72,.018,.011),'dark',.004,.001,f)
    b.box(p+v*(h*.494+.001)+n*.136,(w*.62,.011,.007),'amber',.004,.001,f)


def cove():
    b=Batch('Cove')
    w,d,pitch,lens=FAMILY[b.name]
    plate(b,.443,.238,d,b.name)
    for s in SIDES:
        p=V((s*.232,d,0.))
        tray(b,p,.438,.223,lens,axis(pitch,s*5.))
        # A sealed, pinned side hinge and an ivory end stop.
        b.box((s*.449,d,.0),(.036,.164,.189),'ivory',.016,.003)
        side_hinge(b,V((s*.453,d,.0)),.062,s)
    b.box((0.,d,-.014),(.081,.145,.179),'black',.016,.003)
    b.box((0.,d+.076,.0),(.068,.017,.113),'orange',.008,.001)
    for z in (-.027,.0,.027):
        b.box((0.,d+.087,z),(.048,.009,.008),'dark',.003)
    return b


def crown():
    b=Batch('Crown')
    w,d,pitch,lens=FAMILY[b.name]
    plate(b,.263,.245,d,b.name)
    b.box((0.,d-.076,.0),(.536,.063,.078),'black',.014,.003)
    for s in SIDES:
        p=V((s*.163,d,0.))
        f=axis(pitch,s*11.)
        u,v,n=f
        b.turn(p,n,[(-.126,.061,'dark'),(-.087,.123,'copper'),(-.054,.123,'dark'),
            (-.049,.138,'black'),(-.021,.144,'ivory'),(.027,.144,'ceramic'),
            (.046,.141,'orange'),(.047,.129,'black'),(.071,.122,'steel'),
            (.071,.101,'dark'),(.048,.091,'chrome'),(.061,.076,'tile'),
            (.067,.045,'edge'),(.07,.022,'tile')],'tile',24,False)
        for i in range(6):
            a=i*pi/3.
            b.bolt(p+(u*cos(a)+v*sin(a))*.113+n*.071,n,.005,'steel')
        for i in range(5):
            q=p-n*(.032+i*.013)
            b.shaft(q,q+n*.004,.135,'copper',24)
        b.box(p+v*.141+n*.011,(.255,.035,.232),'ceramic',.016,.004,f)
        b.box(p+v*.125+n*.058,(.214,.008,.121),'black',.003,.001,f)
        b.box(p+v*.14+n*.13,(.169,.014,.008),'amber',.005,0.,f)
        side_hinge(b,V((s*.298,d,.0)),.057,s)
    b.box((0.,d,.012),(.088,.149,.269),'orange',.023,.003)
    b.box((0.,d+.08,.05),(.041,.023,.067),'dark',.005,.002)
    b.box((0.,d+.093,.05),(.024,.009,.053),'edge',.005,.001)
    return b


def deck():
    b=Batch('Deck')
    w,d,pitch,lens=FAMILY[b.name]
    b.box((0.,.005,0.),(.264,.154,.029),'black',.024,.003,FRONT)
    b.box((0.,.025,0.),(.253,.14,.024),'ivory',.018,.002,FRONT)
    b.box((0.,.097,.0),(.167,.167,.087),'dark',.016,.003)
    for s in SIDES:
        b.bolt((s*.103,.039,0.),Y,.007,'steel',True)
    f=axis(pitch)
    tray(b,V((0.,d,0.)),.361,.152,lens,f,True)
    for s in SIDES:
        side_hinge(b,V((s*.179,d,.0)),.042,s)
    return b


def distant():
    b=Batch('Distant')
    b.box((0.,.102,0.),(.248,.224,.116),'dark')
    p=V((0.,.293,0.))
    f=axis(53.)
    u,v,n=f
    b.box(p,(.933,.232,.171),'ivory',.041,0.,f)
    b.box(p+n*.079,(.907,.191,.032),'dark',.017,0.,f)
    for s in SIDES:
        b.box(p+u*.226*s+n*.098,(.381,.139,.019),'tile',0.,0.,f)
    b.box(p+v*.12+n*.052,(.966,.036,.141),'ceramic',0.,0.,f)
    # Wider, forward-facing witness return keeps the same two signals
    # readable at about a pixel when viewed from the valley rim.
    b.box((0.,.448,.002),(.931,.039,.088),'dark')
    for s in SIDES:
        b.box((s*.225,.472,.002),(.402,.021,.078),'amber')
    return b


def build():
    return [cove(),crown(),deck(),distant()]
