"""Fixed cabinet, service lead and evaluated hardware gauges."""
from concentrator import *
from foundations import foot

SPAN=.772
START=-.01
DASH=-.308


def scales(b):
    p=V((DASH,4.684,1.097))
    b.box(p,(1.302,.985,.102),'seal',.079,.013,FRONT)
    b.box(p+Y*.052,(1.269,.95,.063),'ink',.067,.01,FRONT)
    b.bezel(p+Y*.073,1.269,.954,.059,.031,.065,'alloy',FRONT,.006)
    ringposts(b,p+Y*.089,FRONT,1.148,.826,.015,True)
    # The left edge of the luminous bar is the physical zero. Scaling about
    # this origin retains a continuously calibrated reading on the rules.
    for key,name,units,z,col in [('reserve','HeatBar','hot',1.244,'hot'),
                                 ('output','PowerBar','power',.948,'charge')]:
        q=V((START-SPAN*.5,4.765,z))
        b.box(q,(SPAN+.052,.123,.026),'armor',.018,.004,FRONT)
        b.box(q+Y*.013,(SPAN+.012,.086,.017),'black',.009,.002,FRONT)
        b.tag(key,q-Z*.119+Y*.006,SPAN*808/720,.0886,FRONT)
        reserve_panel(b,q,units,-.544,.0,.221,.056,depth=.008)
        led=Module(name,V((START,4.791,z)),b,motion='Active length along -X, scale.x = indicated / full scale.')
        led.box(led.origin-X*SPAN*.5,(SPAN,.055,.009),col,.006,.0017 if key=='reserve' else .0019,FRONT)
    for x,txt,name,col in [( .073,'hold','ParkLamp','park'),(-.304,'track','TrackLamp','charge'),
                           (-.687,'dark','ShadowLamp','hot')]:
        q=V((x,4.761,1.449))
        b.box(q,(.314,.129,.036),'black',.023,.005,FRONT)
        b.box(q+Y*.016+X*.116,(.053,.096,.012),'armor',.011,.002,FRONT)
        b.tag(txt,q+Y*.02-X*.043,.192,.056,FRONT)
        lamp=Module(name,q+Y*.025+X*.116,b,motion='Park, solar lock or shadow telltale.')
        lamp.box(lamp.origin,(.031,.077,.013),col,.006,.002,FRONT)
    for x in (-.793,.187):
        q=V((x,4.761,.699))
        b.box(q,(.128,.051,.022),'titanium',.009,.003,FRONT)
        b.box(q+Y*.018,(.091,.023,.021),'black',.004,.001,FRONT)
    b.tag('stamp',V((DASH,4.772,.703)),.641,.053,FRONT)


def dc():
    b=Module('PowerPort',SOCKET)
    b.socket=('power',SOCKET,Y)
    q=SOCKET
    b.box(q+Z*.043-Y*.162,(.437,.544,.155),'armor',.047,.011,FRONT)
    b.box(q+Z*.043-Y*.087,(.366,.47,.031),'anthracite',.034,.007,FRONT)
    b.turn(q,Y,[(-.094,.127,'seal'),(-.061,.127,'titanium'),(-.054,.115,'orange'),
        (-.012,.113,'orange'),(-.003,.092,'brass'),(0.,.083,'seal'),(-.023,.079,'black'),
        (-.055,.075,'seal')],'seal',16,False)
    for s in SIDES:
        b.shaft(q+X*s*.031-Y*.059,q+X*s*.031-Y*.012,.019,'brass',10)
    b.tag('pwr',q+Z*.186-Y*.068,.23,.053,FRONT)
    ringposts(b,q+Z*.036-Y*.084,FRONT,.347,.446,.012,True)


def cabinet(b):
    for s in SIDES:
        for t in SIDES:
            foot(b,V((s*.794,4.189+t*.403,0.)),.231,.291)
    p=V((0.,4.196,.331))
    b.box(p,(2.141,1.168,.147),'ink',.136,.017)
    b.box(p+Z*.082,(2.176,1.143,.103),'mist',.123,.014)
    b.box(p+Z*.68,(1.998,.918,1.284),'anthracite',.102,.021)
    b.box((0.,4.498,1.084),(2.081,1.274,.396),'ivory',.09,.019,FRONT)
    b.box((0.,4.643,1.699),(2.116,.234,.157),'ink',.052,.012,FRONT)
    b.box((0.,4.697,1.703),(2.078,.221,.112),'bone',.045,.009,FRONT)
    for key,x,w,h in [('wing',.841,.19,.149),('code',.465,.431,.157),('name',-.029,.383,.125)]:
        b.tag(key,(x,4.756,1.701),w,h,FRONT)
    q=V((-.66,4.758,1.699))
    b.box(q,(.618,.175,.021),'ink',.019,.004,FRONT)
    b.tag('nominalw',q+Y*.012,.421,.114,FRONT)
    b.box((0.,4.192,1.697),(2.143,1.027,.169),'ivory',.106,.015)
    b.box((0.,4.154,1.798),(1.789,.69,.071),'mist',.084,.009)
    b.box((0.,4.137,1.841),(1.581,.448,.025),'anthracite',.051,.004)
    b.tag('stamp',(0.,4.132,1.856),1.29,.139,frame(-X,-Y))
    for s in SIDES:
        f=side(s)
        q=V((s*1.022,4.058,1.076))
        b.box(q,(.644,1.183,.122),'ivory',.061,.009,f)
        b.box(q+s*X*.061+Z*.223,(.468,.421,.036),'seal',.047,.006,f)
        b.tag('codew',q+s*X*.081+Z*.26,.363,.146,f)
        b.tag('namew',q+s*X*.081+Z*.109,.266,.076,f)
        vent(b,q+s*X*.071-Z*.244,f,.443,.326,5)
        for j in SIDES:
            b.bolt(q+s*X*.066+Z*.51*j,s*X,.026,'alloy',True)
        b.pipe([(s*1.041,4.506,.612),(s*1.189,4.506,.612),
                (s*1.189,4.506,1.564),(s*1.041,4.506,1.564)],.036,'orange',.106,12)
        for z in (.612,1.564):
            b.shaft((s*.99,4.506,z),(s*1.085,4.506,z),.066,'alloy',14)
    # Vertical converter plates on the back give the inspector another
    # identifier when approaching across the opposite side of the pad.
    q=V((0.,3.713,1.068))
    b.box(q,(1.831,1.187,.134),'ivory',.10,.014,INSIDE)
    b.box(q-Y*.072,(1.74,.879,.036),'ink',.059,.006,INSIDE)
    b.tag('axis',q-Y*.081+Z*.512,.871,.112,INSIDE)
    for s in SIDES:
        vent(b,q+X*s*.499-Y*.101,INSIDE,.634,.696,8)
    b.box(q-Y*.099,(.289,.616,.035),'armor',.036,.006,INSIDE)
    b.tag('wingw',q-Y*.119+Z*.1,.216,.163,INSIDE)
    b.tag('id',q-Y*.119-Z*.151,.251,.08,INSIDE)
    vent(b,V((.634,4.705,1.364)),FRONT,.458,.308,4)
    for s in SIDES:
        b.box((s*.549,4.708,.537),(.834,.105,.044),'ink',.026,.005,FRONT)
        for k in range(7):
            x=s*(.264+.096*k)
            u=V((x,4.736,.537))
            b.beam(u-.039*Z-.023*X*s,u+.039*Z+.023*X*s,.043,.016,'orange',.001,up=Y)
    scales(b)
    dc()
