"""Relay. Tripod, nested survey column and a fully modeled gimballed reflector."""
from fieldkit import *

def tripod():
    m=Module('SurveyTripod')
    for i,(x,y) in enumerate(((-1.176,.766),(1.176,.766),(0,-1.196))):
        p=V((x,y,0))
        cleat(m,x,y,.269,.29,'orange')
        u=V((x,y,0)).normalized()
        v=u.cross(Z)
        q=u*.318+Z*1.441
        a=p+Z*.318
        m.shaft(a-v*.151,a+v*.151,.092,'armor',14)
        for s in (-1,1):
            m.bolt(a+s*v*.148,v*s,.052,'alloy',True)
            m.beam(a+s*v*.088,q+s*v*.123,.073,.093,'ivory',.011,v)
            m.beam(a+s*v*.08,u*.421+Z*.449+s*v*.167,.056,.066,'armor',.009)
        strut(m,a+u*.073,q+u*.097,.078)
        m.pipe([a+v*.14,a+v*.129+Z*.172,q+v*.137+Z*.074,q-u*.126+Z*.187],
               .019,'orange' if i!=1 else 'ink',.107,10)
        m.box(q,(.341,.244,.312),'ink',.049,.019,frame(v,u))
        m.bolt(q+u*.129,u,.053,'chrome',True)
    m.turn((0,0,.168),Z,[(0,.294,'seal'),(.111,.314,'alloy'),(.183,.407,'armor'),(.277,.486,'ink'),(.409,.493,'mist'),
        (.529,.457,'copper'),(.892,.458,'copper'),(1.003,.426,'ink'),(1.077,.455,'titanium'),(1.178,.398,'armor'),
        (1.402,.373,'black'),(1.459,.332,'titanium')],'ink',18,False)
    for i in range(8):
        a=pi*(i+.5)/4
        u=V((cos(a),sin(a),0))
        p=u*.436
        m.shaft(p+Z*.67,p+Z*1.187,.027,'black',10)
        m.bolt(p+Z*.853,u,.042,'alloy')
    m.box((0,.466,.78),(.648,.588,.71),'ink',.102,.018)
    m.box((0,.803,.858),(1.112,1.153,.39),'ivory',.118,.026,FRONT)
    m.box((0,.982,.838),(1.017,.985,.114),'armor',.081,.017,FRONT)
    m.box((0,1.031,.596),(.811,.332,.056),'ink',.053,.009,FRONT)
    m.tag('mastwid',(-.241,1.066,.606),.211,.167,FRONT)
    m.tag('mastw',(.115,1.066,.654),.352,.076,FRONT)
    m.tag('mastwsub',(.115,1.066,.539),.36,.048,FRONT)
    for s in (-1,1):
        m.pipe([(s*.49,.664,.524),(s*.648,.72,.528),(s*.648,.803,1.208),(s*.48,.796,1.212)],.026,'orange')
        for z in (.473,1.184):
            m.bolt((s*.422,1.042,z),Y,.024,'chrome',True)
    couple('PowerPort',(-.235,1.274,1.05),FRONT,'power')
    couple('DataPort',(.235,1.274,1.05),FRONT,'data')
    telltale('StatusLamp',(0,1.066,1.342),FRONT,.382)
    vent(m,(0,-.47,.869),INSIDE,.499,.417,6)

def column():
    b=Module('OuterStage')
    b.turn((0,0,1.416),Z,[(0,.326,'black'),(.203,.351,'titanium'),(.287,.331,'orange'),(.333,.271,'ivory'),
        (.952,.267,'ink'),(1.037,.292,'armor'),(1.125,.318,'ink'),(1.194,.252,'alloy')],'armor',20,False)
    for sx in (-1,1):
        for sy in (-1,1):
            b.shaft((sx*.183,sy*.183,1.663),(sx*.183,sy*.183,2.489),.039,'titanium',12)
        b.pipe([(sx*.264,0,1.296),(sx*.327,0,1.397),(sx*.326,0,2.261),(sx*.251,0,2.421)],.024,'black',.132)
        b.box((sx*.285,0,2.468),(.117,.292,.241),'ink',.029,.011)
        b.bolt((sx*.351,0,2.466),X*sx,.051,'alloy',True)
    b.box((0,.267,2.044),(.314,.392,.086),'ink',.055,.011,FRONT)
    b.tag('wingw',(0,.319,2.048),.224,.17,FRONT)
    # Each exposed ram is thinner than the previous sheath.
    mid=Module('MiddleStage',(0,0,2.41),motion={'axis':'Y','deployed_offset_m':0,'stowed_offset_m':-.947,'stage':'late'})
    p=mid.origin
    mid.turn(p,Z,[(0,.216,'titanium'),(.245,.211,'alloy'),(.981,.211,'orange'),
          (1.029,.211,'alloy'),(1.165,.213,'armor'),(1.209,.241,'black'),(1.277,.241,'chrome')],'alloy',20,False)
    for k in range(6):
        a=k*pi/3
        u=V((cos(a),sin(a),0))
        mid.shaft(p+u*.215+Z*.11,p+u*.215+Z*1.199,.014,'ink',8)
        mid.bolt(p+u*.22+Z*1.228,u,.024,'alloy')
    top=Module('TopStage',(0,0,3.502),mid,motion={'axis':'Y','deployed_offset_m':0,'stowed_offset_m':-.89,'stage':'early'})
    p=top.origin
    top.turn(p,Z,[(0,.147,'alloy'),(.32,.148,'ivory'),(.73,.149,'ink'),(.81,.156,'titanium'),
        (.872,.182,'orange'),(.909,.182,'armor'),(.971,.244,'titanium'),(1.041,.273,'ink'),(1.107,.275,'black')],'armor',24)
    for k in range(4):
        a=k*pi/2
        u=V((cos(a),sin(a),0))
        top.shaft(p+u*.149+Z*.188,p+u*.149+Z*.893,.019,'titanium',10)
    # The mount's lower bearing is a true yaw pivot.
    g=Module('Azimuth',(0,0,4.583),top,motion={'axis':'Y','deployed_deg':0,'stowed_deg':0,'range_deg':[-180,180]})
    g.turn(g.origin,Z,[(0,.312,'armor'),(.07,.318,'ink'),(.126,.37,'ivory'),(.221,.368,'armor'),(.266,.334,'titanium')],'alloy',20,False)
    for s in (-1,1):
        g.prism((s*.212,-.153,4.984),[(-.339,-.191),(.337,-.281),(.219,.227),(.068,.29),(-.297,.159)],
                .109,'mist',side(1),.016)
        g.shaft((s*.117,-.129,5.086),(s*.332,-.129,5.086),.141,'ink',20)
        g.bolt((s*.339,-.129,5.086),X*s,.081,'alloy',True)
    # Offset ranging pod, shade and mast-top reference targets.
    g.beam((0,-.166,4.841),(-1.155,-.323,4.843),.176,.137,'armor',.014)
    g.box((-1.151,-.337,4.899),(.342,.403,.349),'ivory',.064,.015)
    g.box((-1.147,-.536,4.894),(.29,.279,.118),'black',.057,.009,INSIDE)
    for s in (-1,1):
        g.turn((-1.147+.061*s,-.578,4.922),-Y,[(0,.056),(.048,.057,'titanium'),(.066,.044,'glass'),(.072,.041)],'glass',14)
    g.pipe([(-.297,-.173,4.795),(-.334,-.497,4.827),(-1.079,-.518,4.848)],.018,'orange')
    return g

def dish(base):
    # The focus assembly moves as a unit around the bearing behind the reflector.
    b=Module('Elevation',(0,-.129,5.086),base,rest=(radians(24),0,0),
             motion={'axis':'X','deployed_deg':24,'stowed_deg':77,'range_deg':[12,77]})
    p=b.origin+Y*.352
    b.turn(b.origin,Y,[(-.183,.127,'ink'),(-.071,.161,'titanium'),(.113,.184,'armor'),(.227,.274,'orange'),(.302,.269,'ink')],'armor',24)
    # The outer and inner pressure-free skins follow a paraboloid. Return around
    # the lip, then back to the focus plate to avoid an open one-sided surface.
    curve=[(.286*(r/1.02)**2-.045,r,'mist') for r in [.114+.071*i for i in range(13)]]
    curve.extend([(.239,.993,'ink'),(.265,1.023,'orange'),(.319,1.036,'bone'),(.338,1.021,'alloy'),(.338,.984,'ink'),(.31,.966,'ivory')])
    curve.extend([(.286*(r/1.02)**2+.021,r,'bone') for r in [.114+.071*i for i in reversed(range(13))]])
    b.turn(p,Y,curve,'bone',56)
    for j in range(12):
        a=pi*j/6
        u=V((cos(a),0,sin(a)))
        f=frame(u,Y)
        skin=[(r,.286*(r/1.02)**2-.047) for r in (.218,.443,.654,.824,.962)]
        profile=skin+[(r,h-(.032+.096*(1-r))) for r,h in reversed(skin)]
        b.prism(p,profile,.023,'armor',f,.004)
        # Collar clamps are small raised segments, never printed onto the dish.
        q=p+u*1.029+Y*.289
        b.box(q,(.043,.089,.128),'orange' if j%3==0 else 'mist',.008,.004,f)
        b.bolt(q+Y*.048,Y,.016,'alloy')
    for j in range(3):
        a=(j*2/3+.5)*pi
        u=V((cos(a),0,sin(a)))
        q=p+u*.848+Y*.211
        r=p+u*.082+Y*.802
        b.shaft(q,r,.022,'titanium',12)
        b.shaft(q,q+(r-q)*.167,.034,'ink',12)
        b.shaft(r,r+(q-r)*.146,.031,'alloy',12)
        b.turn(q,Y,[(-.017,.049),(.032,.057,'orange'),(.047,.029,'black')],'armor',12)
    b.turn(p,Y,[(0,.144,'titanium'),(.072,.154,'black'),(.099,.137,'alloy'),(.191,.084,'copper'),(.267,.069,'black')],'ink',20)
    b.turn(p,Y,[(.579,.166,'ink'),(.609,.173,'brass'),(.648,.122,'copper'),(.696,.091,'ink'),(.792,.109,'alloy'),
                 (.855,.166,'armor'),(.908,.157,'orange'),(.944,.141,'ink'),(.958,.09,'glass')],'armor',20)
    b.shaft(p+Y*.952,p+Y*.979,.053,'pilot',14)
    for i in range(4):
        b.shaft(p+Y*(.636+i*.034),p+Y*(.645+i*.034),.143-i*.011,'brass',18)

def build():
    tripod()
    mount=column()
    from telemetry import fit_receiver
    fit_receiver(mount)
    dish(mount)
    return [3,3]
