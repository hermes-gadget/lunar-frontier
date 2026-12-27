"""The fixed launch skid, cable store and four-roller fairlead."""
from atelier import *

SPOOL = V((0,-1.54,1.40))
OUTLET = V((0,-.52,1.38))


def feet(a,q):
    a.turn(q,Z,[(0,.375),(.07,.407,'armor'),(.096,.413,'silver'),(.119,.398),
                (.131,.296,'ink'),(.21,.21)],'ink',20)
    a.band(q+Z*.248,Z,.21,.155,'silver',16)
    a.turn(q,Z,[(.246,.188),(.266,.196,'amber'),(.378,.196),(.399,.227),
                (.431,.229)],'orange',12,False)
    if not a.low:
        for bolt in a.circle(q+Z*.13,PLAN,.33,6):
            a.lug(bolt,Z,.024)


def saddle(a,s):
    outward=X*s
    f=side(s)
    # Stamped ceramic outer shell with two split removable service covers.
    shape=[(-2.39,.831),(-2.237,.673),(-.46,.673),(-.138,1.065),
           (-.138,2.233),(-.525,2.647),(-2.118,2.647),(-2.39,2.379)]
    a.prism(outward*1.668,[(y*s,z) for y,z in shape],1.191,'ivory',f,.036)
    a.prism(outward*1.676,[(y*s,z) for y,z in [(-2.38,1.02),(-.49,1.02),
            (-.154,1.38),(-.154,1.51),(-.54,1.17),(-2.38,1.17)]],1.192,'orange',f,.006)
    center=outward*2.264+V((0,-1.303,1.824))
    a.box(center,(1.89,1.13,.061),'ink',.157,.014,f)
    a.bezel(center+outward*.038,1.879,1.129,.067,.061,.167,'mist',f)
    a.bezel(center+outward*.063,1.643,.867,.038,.041,.095,'armor',f)
    for j in range(7):
        lip=center+Z*(.112*(j-3))+outward*.08
        a.box(lip,(1.392,.064,.078),'copper',.019,.005,f)
    if not a.low:
        for t in BOTH:
            a.box(center+outward*.10+Y*t*.44,(.038,.878,.073),'grid',.013,0,f)
            for h in BOTH:a.lug(center+outward*.083+Y*t*.771+Z*h*.476,outward,.031)
        a.pipe([outward*2.311+Y*y+Z*.875 for y in [-2.08,-.496]],.039,'ink')
        for y in [-2.06,-1.575,-1.03,-.539]:
            a.box(outward*2.331+Y*y+Z*.875,(.08,.138,.07),'armor',.02,.006,f)
    x=1.63*s
    top=V((x,-1.275,2.64))
    a.box(top,(.861,1.253,.056),'ink',.103,.012)
    a.box(top+Z*.045,(.757,1.153,.052),'grid',.069,.006)
    for i in range(8):
        a.box(top+Y*(i-3.5)*.135+Z*.088,(.696,.085,.064),'alloy',.02,.006)
    for dz in [0,.125]:
        a.pipe([(x+.45*s,-1.936,2.622),(x+.45*s,-1.936,2.755+dz),
                (x+.45*s,-.578,2.755+dz),(x+.45*s,-.578,2.618)],.028,'orange')
    # Operator station and backlit edge guards on the supply side.
    p=V((x,-2.414,1.746))
    a.box(p,(.982,1.062,.086),'grid',.134,.014,INSIDE)
    a.box(p-Y*.046,(.772,.594,.087),'seal',.061,.014,INSIDE)
    a.box(p-Y*.093,(.704,.531,.023),'ink',.055,0,INSIDE)
    if s<0:
        for i,w in enumerate([.43,.31,.34,.16]):
            a.box(p+V((-.265+w*.5,-.11,.157-i*.089)),(w,.046,.012),'pilot' if i==0 else 'mist',.01,0,INSIDE)
            a.box(p+V((.254,-.11,.157-i*.089)),(.067,.043,.012),'amber',.009,0,INSIDE)
    else:
        # Concentric cable payout gauge opposite the load recorder.
        d=p-Y*.118
        a.band(d,Y,.021,.215,'armor',26)
        a.band(d-Y*.013,Y,.016,.18,'seal',24)
        a.band(d-Y*.022,Y,.018,.054,'pilot',16)
        t=X*.812+Z*.584
        a.beam(d-Y*.03,d-Y*.03+t*.172,.022,.018,'orange',up=Y)
        for k in range(11):
            heading=.06+3.024*k/10
            a.box(d+(X*cos(heading)+Z*sin(heading))*.214-Y*.021,
                  (.021,.027,.018),'mist' if k>2 else 'orange',0,0,INSIDE)
        for sgn in BOTH:
            a.box(d+X*sgn*.278,(.048,.295,.016),'armor',.008,0,INSIDE)
    if not a.low:
        for h in BOTH:
            for t in BOTH:
                a.lug(p+V((t*.421,-.046,h*.427)),-Y,.023)
    for i in range(4):
        a.band(p+V(((i-1.5)*.167,-.069,-.407)),Y,.082,.052,'lamp' if i==0 else 'orange',10)
    a.box(p+Z*.4-Y*.083,(.816,.035,.201),'alloy',.012,.007)
    a.box(p+Z*.387-Y*.082,(.701,.035,.063),'lamp',.009)
    a.box((x,-2.403,1.031),(.791,.19,.052),'orange',.03,.009,INSIDE)
    a.stripe((x,-2.437,1.031),INSIDE,5,.129,.066,.171)
    cover=V((x,-.129,1.899))
    a.box(cover,(.889,.55,.035),'mist',.071,.008,FRONT)
    a.box(cover+Y*.026,(.79,.389,.04),'ivory',.036,.007,FRONT)
    a.box(cover+Y*.056,(.551,.169,.044),'ink',.021,0,FRONT)
    a.stripe(cover+Y*.083,FRONT,4,.111,.062,.137,'hazard')


def launch(a,s):
    x=1.914*s
    for y in [-2.01,2.01]:feet(a,V((x,y,0)))
    a.box((x,0,.515),(.651,4.634,.278),'ink',.123,.022)
    a.box((x,0,.662),(.676,4.66,.109),'mist',.114,.012)
    a.box((x,.961,.766),(.562,2.679,.149),'ivory',.065,.011)
    a.box((x,1.578,.765),(.581,.307,.171),'orange',.052,.006)
    a.box((x,1.995,.981),(.604,.576,.441),'grid',.101,.018)
    q=V((x,2.283,.98))
    a.box(q,(.512,.314,.064),'seal',.053,.014,FRONT)
    a.box(q+Y*.043,(.428,.178,.033),'lamp',.033,.007,FRONT)
    start=V((x,1.83,1.08))
    stop=V((x,-.233,2.14))
    a.band(start,X,.689,.178,'ink',18)
    a.lug(start+X*s*.349,X*s,.076)
    a.band(stop,X,.466,.171,'ink',18)
    a.shaft(start,stop,.105,'silver',18)
    a.shaft(start.lerp(stop,.076),start.lerp(stop,.564),.139,'orange',16)
    for f in (.104,.475,.56,.904):
        a.band(start.lerp(stop,f),(stop-start).normalized(),.056,.151,'ink',16)
    if not a.low:
        a.pipe([(x-.22*s,1.902,.843),(x-.22*s,1.728,1.16),
                (x-.22*s,-.138,2.172),(x-.22*s,-.38,2.172)],.036,'copper')
        for i in range(6):
            a.box((x+s*.327,.071+i*.286,.507),(.195,.118,.024),'armor',.016,0,side(s))
    for i in [-1,1]:
        a.box((x+i*.244,1.911,1.18),(.047,.433,.064),'alloy',.021)


def fairlead(a):
    # Two horizontal rollers and two outboard guides frame the feed and return.
    p=OUTLET-Y*.137
    for s in BOTH:
        q=p+Z*s*.144
        a.band(q,X,.909,.081,'alloy',16)
        for x in (-.282,0,.282):
            a.band(q+X*x,X,.045,.096,'amber' if x==0 else 'ink',12)
        a.band(p+X*s*.252+Y*.119,Z,.386,.061,'copper',16)
        a.box(p+X*s*.363,(.127,.614,.328),'orange',.046,.008)
        a.lug(p+X*s*.434,X*s,.049)
        a.beam(p+X*s*.332,p+X*s*.793-Z*.72,.145,.124,'titanium')
        a.beam(p+X*s*.352,p+X*s*.843+Z*.75,.131,.181,'grid')
        for t in BOTH:
            a.box(p+X*s*.283+Z*.218*t+Y*.096,(.166,.352,.061),'grid',.018,.004)
            a.lug(p+X*s*.249+Z*.251*t+Y*.111,Z*t,.042)


def winch():
    a=Part('Reel',SPOOL)
    a.band(O,X,2.273,.593,'ink',32)
    n=12 if a.low else 21
    for i in range(n):
        a.band(X*(1.684*(i/(n-1)-.5)),X,1.588/n,.671,'copper' if i%4 else 'rubber',28)
    for s in BOTH:
        a.turn(X*s*.87,X*s,[(0,.651),(.038,.735,'amber'),(.091,.735,'orange'),
                             (.108,.64),(.124,.5,'grid'),(.202,.391)],'orange',32)
    for j in range(5):
        t=tau*j/5
        a.box(radial(t)*.681,(1.774,.099,.048),'seal',0,0,frame(X,radial(t-pi*.5)))
    return a


def build():
    a=Part('Cradle')
    for s in BOTH:
        saddle(a,s)
        launch(a,s)
    a.box((0,-1.454,.525),(4.333,1.83,.252),'grid',.162,.021)
    a.box((0,-1.425,.637),(2.681,1.93,.096),'ink',.068,.008)
    a.box((0,-1.406,2.468),(2.85,1.841,.416),'ivory',.168,.024)
    a.box((0,-1.39,2.726),(1.96,1.053,.162),'mist',.11,.018)
    a.box((0,-1.402,2.825),(1.61,.836,.067),'ivory',.087,.008)
    for s in BOTH:
        a.box((s*.647,-1.402,2.836),(.119,.851,.067),'orange',.025,.007)
    for y in [-2.346,-.475]:
        a.box((0,y,2.451),(2.129,.439,.08),'seal',.074,.01,FRONT)
        a.box((0,y,2.451),(2.045,.376,.101),'ink',.064,.007,FRONT)
    a.band((0,-1.4,2.893),Z,.17,.203,'grid',18)
    a.band((0,-1.4,3.083),Z,.255,.159,'amber',20)
    a.band((0,-1.4,3.208),Z,.052,.168,'ink',20)
    lamp=Part('Beacon')
    lamp.band((0,-1.4,3.1),Z,.122,.16,'lamp',20)
    fairlead(a)
    return [a,winch(),lamp]
