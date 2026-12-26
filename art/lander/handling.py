"""Handling crane, independent hoist and two removable freight canisters."""
from tooling import *

def can(n,y):
    b=Batch('CargoA' if n==0 else 'CargoB',(3.56,y,2.707))
    p=b.origin
    b.scale=V((.847,.788,1.))
    b.box(p+Z*.882,(1.728,1.906,1.741),'ink',.212,.027)
    b.box(p+Z*.09,(1.887,2.009,.167),'armor',.249,.017)
    b.box(p+Z*1.731,(1.887,2.009,.167),'ivory',.249,.017)
    for i in (-1,1):
        for j in (-1,1):
            v=X*i*.687+Y*j*.916
            b.box(p+v+Z*.941,(.162,.166,1.716),'titanium',.034,.015)
            for h in (.245,1.636):
                b.box(p+v+Z*h,(.183,.191,.29),'orange',.045,.016)
                b.bolt(p+v+Z*h+Y*j*.097,Y*j,.047,'ink',True)
        b.box(p+Y*i*.999+Z*.902,(1.248,1.267,.159),'ivory' if not n else 'mist',.097,.017,INSIDE)
        b.box(p+Y*i*1.066+Z*.881,(.896,.824,.113),'armor',.119,.013,INSIDE)
        for j in (-1,1):
            b.box(p+Y*i*1.129+Z*.904+X*j*.271,(.121,.557,.149),'ink',.025,.013,INSIDE)
            b.pipe([p+Y*i*1.189+Z*z+X*j*.271+Y*i*v for z,v in [(.747,0),(.747,.109),(1.078,.109),(1.078,0)]],.026,'orange',.046)
        f=side(i)
        b.box(p+X*i*.875+Z*.914,(1.49,1.282,.121),'copper' if n else 'mist',.111,.021,f)
        b.box(p+X*i*.945+Z*.929,(1.226,.997,.093),'ivory',.136,.017,f)
        b.tag('wingb',p+X*i*.996+Z*1.082+Y*i*.201,.49,.381,f)
        b.tag('rig',p+X*i*.996+Z*.686+Y*i*.171,.546,.221,f)
        b.tag('stow' if n else 'power',p+X*i*.996+Z*1.338,.743,.141,f)
        for j in (-1,1):
            q=p+X*i*.996+Y*j*.487
            b.bolt(q+Z*.588,X*i,.031,'armor',True)
            b.bolt(q+Z*1.233,X*i,.031,'armor',True)
        b.box(p+X*i*1.001-Y*i*.299+Z*.936,(.139,.753,.047),'orange',.016,.007,f)
        b.box(p+X*i*.603+Z*1.82,(.169,1.699,.077),'ink',.035,.006)
    b.box(p+Z*1.862,(.61,.712,.13),'armor',.094,.016)
    b.box(p+Z*1.946,(.391,.377,.084),'orange',.054,.011)
    b.shaft(p+Z*1.971,p+Z*2.041,.144,'seal',16)

def crane():
    base=Batch('CranePedestal')
    a=V((3.56,-.105,5.5))
    e=V((3.56,-4.045,6.246))
    tip=V((3.56,-2.175,6.891))
    base.turn(a,Z,[(-2.833,.891,'titanium'),(-2.701,.863,'ink'),(-2.601,.77,'armor'),
        (-2.383,.706,'ink'),(-2.313,.571,'alloy'),(-1.041,.557,'orange'),
        (-.919,.603,'ink'),(-.86,.603,'armor'),(-.622,.733,'titanium'),(-.501,.733,'ink'),
        (-.452,.63,'orange'),(-.377,.63,'alloy'),(-.34,.592,'armor')],'armor',20,False)
    for i in range(9):
        u=X*cos(i*2*pi/9)+Y*sin(i*2*pi/9)
        base.beam(a+u*.695-Z*2.629,a+u*.579-Z*.955,.116,.152,'armor',.011,u)
        base.bolt(a+u*.677-Z*.48,Z,.039,'chrome')
    y=Batch('CraneYaw',a)
    y.shaft(a-Z*.342,a-Z*.226,.628,'armor',20)
    y.box(a-Z*.109,(1.249,1.157,.304),'ink',.161,.029)
    for s in (-1,1):
        y.prism(a+X*s*.513,[(-.549,-.28),(.444,-.28),(.449,-.054),(.176,.316),(-.207,.316),(-.552,.112)],
                .207,'orange',side(1),.022)
        y.shaft(a+X*s*.569,a+X*s*.676,.249,'titanium',20)
        y.bolt(a+X*s*.689,X*s,.149,'alloy',True)
    main=Batch('CraneBoom',a,y)
    # Twin girders let the returning hoist cable descend between the rails.
    v=(e-a).normalized()
    span=(e-a).length
    f=frame(v,X)
    for s in (-1,1):
        c=(a+e)/2+X*s*.329
        main.box(c,(span+.157,.143,.401),'orange',.064,.023,f)
        out=frame(-v*s,f[2])
        main.box(c+X*.068*s,(span-.51,.237,.069),'ink',.092,.012,out)
        for i in range(6):
            q=c+X*.101*s+v*(i-2.5)*.519
            main.box(q,(.397,.166,.032),'armor',.037,.009,out)
            for k in (-1,1):
                main.bolt(q+v*.138*k+X*.021*s,X*s,.026,'alloy')
        for q in (e,a):
            main.shaft(q+X*s*.198,q+X*s*.421,.265,'titanium',20)
            main.bolt(q+X*s*.449,X*s,.132,'alloy',True)
        main.pipe([a+v*.321+X*.336*s,a+v*.492+X*.337*s+f[2]*.288,
                   a+v*3.601+X*.337*s+f[2]*.288,e+X*.337*s+f[2]*.224],.032,'black',.103)
    main.box(e-v*.627+f[2]*.004,(.421,.782,.319),'titanium',.063,.014,f)
    main.box(a+v*.606+f[2]*.009,(.426,.736,.306),'armor',.049,.014,f)
    jib=Batch('CraneJib',e,main)
    v=(tip-e).normalized()
    f=frame(v,-X)
    c=(e+tip)/2
    span=(tip-e).length
    jib.box(c,(span+.176,.394,.379),'ivory',.098,.026,f)
    jib.box(c+f[2]*.197,(span-.195,.217,.036),'orange',.017,.008,f)
    for s in (-1,1):
        out=frame(v*s,f[2])
        jib.box(c+X*.205*s,(span-.256,.249,.06),'ink',.066,.011,out)
        jib.tag('lift',c+X*.238*s,.839,.174,out)
        jib.bolt(c+X*.241*s-v*.711,X*s,.046,'chrome',True)
    jib.shaft(tip-X*.232,tip+X*.232,.263,'orange',20)
    jib.shaft(tip-X*.258,tip+X*.258,.181,'armor',16)
    for s in (-1,1):
        jib.bolt(tip+X*.264*s,X*s,.104,'chrome',True)
    cable=Batch('HoistCable',tip,jib)
    hook=Batch('HoistHead',tip-Z*1.902,jib)
    for s in (-1,1):
        cable.shaft(tip+X*.119*s,hook.origin+X*.119*s,.017,'alloy',10)
    hook.box(hook.origin,(.356,.326,.317),'orange',.057,.019)
    hook.shaft(hook.origin-Z*.193,hook.origin-Z*.099,.112,'titanium',16)
    hook.shaft(hook.origin-Z*.276,hook.origin-Z*.163,.093,'black',16)

def payload():
    can(0,-2.175)
    can(1,-4.493)
    crane()
