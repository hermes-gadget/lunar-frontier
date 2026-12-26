"""T12 Needle. Low service cabinet and a high, forked feeder termination."""
from powerkit import *

def plinth():
    b=Module('SocketPlinth')
    b.box((0,0,.41),(3.186,3.114,.376),'ink',.51,.036)
    b.box((0,0,.578),(3.219,3.156,.135),'titanium',.497,.014)
    b.box((0,0,.664),(3.167,3.069,.178),'ink',.453,.019)
    for s in SIDES:
        for t in SIDES:
            p=V((s*1.464,t*1.403,0))
            cleat(b,p.x,p.y,.394,.41,'orange')
            b.box(p+Z*.447,(.713,.744,.206),'armor',.131,.018)
            b.turn(p,Z,[(.521,.273,'ink'),(.594,.267,'ivory'),(.684,.264,'seal'),
                    (.716,.219,'alloy'),(.749,.178,'orange')],'orange',16)
            for j in range(6):
                n=X*cos(j*pi/3)+Y*sin(j*pi/3)
                b.bolt(p+Z*.711+n*.222,Z,.023,'titanium')
            a=p+Z*.708
            end=V((s*1.091,t*.487,1.974))
            strut(b,a,end,.109)
            b.shaft(end-X*.116,end+X*.128,.142,'orange',18)
            b.bolt(end+X*s*.129,X*s,.061,'alloy',True)
        p=V((s*1.615,0,.43))
        b.box(p,(.11,1.843,.261),'armor',.04,.009)
        b.tag('bands',p+X*s*.057,1.13,.123,side(s))
        for t in SIDES: b.bolt(p+Y*t*.774+X*s*.058,X*s,.03,'alloy',True)
    b.box((0,0,1.246),(2.235,2.77,1.215),'ink',.24,.064)
    b.box((0,0,1.817),(2.304,2.79,.217),'mist',.219,.026)
    b.box((0,0,1.976),(2.213,2.689,.14),'ink',.156,.021)
    b.box((0,0,2.113),(2.091,2.337,.213),'ivory',.204,.038)
    for s in SIDES:
        p=V((s*1.125,0,1.232))
        for j in range(7):
            q=p+Y*(j-3)*.152
            b.box(q,(.17,.081,.823),'armor',.017,.014)
            b.box(q+X*s*.08,(.071,.048,.699),'alloy',.01,.006)
        b.box(p+X*s*.137+Z*.331,(.072,1.19,.136),'orange',.025,.008)
        b.box(p+X*s*.137-Z*.331,(.072,1.19,.136),'titanium',.025,.008)
    b.box((0,1.387,1.341),(1.871,.361,1.229),'ink',.099,.019)
    data_panel(b,'pylon',(0,1.672,1.088))
    p=V((0,1.547,1.727))
    b.box(p,(1.803,.348,.093),'ivory',.04,.011,FRONT)
    b.tag('isolator',p+Y*.048,.984,.179,FRONT)
    for s in SIDES:
        grip(b,p+X*s*.69+Y*.052,FRONT,.18)
    p=V((0,-1.433,1.311))
    b.box(p,(2.001,1.003,.117),'bone',.122,.019,INSIDE)
    vent(b,p-Y*.078+X*.454,INSIDE,.768,.617,7)
    q=p-Y*.061-X*.484
    b.tag('pylonid',q+Z*.09,.622,.261,INSIDE)
    b.tag('NEEDLE',q-Z*.142,.501,.096,INSIDE)
    ringposts(b,p-Y*.06,INSIDE,1.821,.776,.022,True)
    for t in SIDES:
        p=V((0,t*1.01,2.227))
        b.box(p,(1.236,.16,.057),'black',.017,.005)
        b.tag('bands',p+Z*.03,1.181,.146,PLAN)
    return b

def ribs():
    b=Module('Wishbone')
    # A double web leaves the full orange disconnect visible in the opening.
    for s in SIDES:
        for t in SIDES:
            a=V((s*1.041,t*.375,1.827))
            v=V((s*.736,t*.266,5.113))
            b.beam(a,v,.266,.262,'armor',.034,Y)
            b.beam(a+X*s*.116,v+X*s*.137,.117,.324,'ivory',.019,Y)
            b.beam(a+X*s*.179,v+X*s*.188,.032,.089,'mist',.008,Y)
            b.beam(a-X*s*.143,v-X*s*.137,.084,.282,'ink',.017,Y)
            for i in range(3):
                p=a.lerp(v,.227+i*.343)
                b.box(p,(.488,.418,.168),'orange' if i==0 else 'armor',.046,.013)
                b.bolt(p+X*s*.246,X*s,.032,'alloy',True)
            for k in SIDES:
                p=V((s*.768,t*.276,4.511))
                end=V((s*(.847+.709*k),t*.276,5.097))
                b.beam(p,end,.105,.113,'mist',.012,Y)
            for i in range(3):
                p=V((s*.992,t*.371,2.207+i*.084))
                b.box(p,(.474,.45,.063),'seal',.028,.006)
        for i in range(4):
            k=i%2*2-1
            a=V((s*(1.007-.074*i),.352*k,2.363+i*.623))
            c=a+V((-.071*s,-.683*k,.677))
            b.beam(a,c,.102,.088,'titanium',.009,X)
        q=V((s*.717,-.631,2.249))
        b.pipe([q-Z*.184,q+Z*.144,(s*.443,-.532,2.732),(s*.494,-.42,4.963),
          (s*.633,-.208,5.111)],.063,'rubber',.16,12)
        for h in (3.05,3.69,4.56):
            x=(.448+.022*(h-2.73))*s
            y=-.532+.05*(h-2.732)
            b.turn((x,y,h),Z,[(-.056,.084,'armor'),(-.02,.084,'orange'),(.023,.084,'armor'),
                 (.054,.082,'ink')],'ink',14)
    p=V((0,0,2.48))
    b.box(p,(2.032,.749,.471),'ivory',.096,.023)
    b.box(p+Y*.383,(1.665,.342,.049),'ink',.042,.007,FRONT)
    b.tag('high',p+Y*.411-X*.36,.723,.164,FRONT)
    b.box((0,-.348,3.447),(1.661,.222,.409),'ink',.04,.011)
    for s in SIDES:
        b.beam((s*.279,-.292,2.662),(s*.643,-.345,3.339),.147,.093,'ivory',.013,Y)
        b.beam((s*.643,-.319,3.536),(s*.572,-.197,5.137),.108,.08,'titanium',.014,Y)

def bushing(b,p,d,r,length,count):
    d=V(d).normalized()
    p=V(p)
    h=length
    b.turn(p,d,[(0,r*.921,'ink'),(.078*h,r*.927,'titanium'),(.134*h,r*.842,'orange'),
        (.158*h,r*.619,'ivoryGlaze'),(.855*h,r*.603,'seal'),(.883*h,r*.811,'alloy'),
        (.951*h,r*.853,'ink'),(h,r*.716,'brass')],'brass',20)
    step=length*.694/count
    for i in range(count):
        a=p+d*(.159*length+i*step)
        b.turn(a,d,[(0,r*.594,'ivoryGlaze'),(.146*step,r*.96,'ivoryGlaze'),
            (.332*step,r,'ivoryGlaze'),(.458*step,r*.969,'ivoryGlaze'),(.819*step,r*.641,'ivoryGlaze'),
            (step,r*.613,'ivoryGlaze')],'ivoryGlaze',20,True,False)
    return p+d*h

def knife():
    b=Module('Breaker')
    z=3.474
    for s in SIDES:
        q=V((s*.705,-.341,z))
        bushing(b,q,Y,.202,1.014,8)
        cap=q+Y*1.008
        b.box(cap,(.364,.086,.385),'ink',.043,.009)
        b.box(cap+Y*.045,(.282,.048,.272),'bridge',.024,.006)
        b.turn(cap+Y*.069,Y,[(0,.102,'brass'),(.034,.108,'chrome'),(.055,.095,'seal')],'seal',18)
        # The upper edge of the receiver stays open to clear the blade tip.
        for edge in (-Z,X*s):
            b.box(cap+edge*.251+Y*.071,(.058,.328,.065),'orange',.011,.006)
            b.bolt(cap+edge*.251+Y*.237,Y,.028,'ink',True)
            b.beam(cap+edge*.161,cap+edge*.249,.071,.06,'ink',.008,Y)
    sw=actuator('HVSwitch',(.705,.796,z),'Y',67.,'Disconnect blade. Rotate toward Godot −Z to open the feeder.')
    p=sw.origin
    sw.turn(p,Y,[(0,.117,'armor'),(.021,.163,'titanium'),(.089,.153,'orange'),
                (.141,.149,'ink'),(.154,.094,'chrome')],'chrome',24)
    sw.bolt(p+Y*.156,Y,.063,'titanium',True)
    for t in SIDES:
        q=p+Y*.067+Z*t*.059
        sw.beam(q-X*.051,q-X*1.496,.067,.086,'bridge',.012,Y)
        sw.beam(q-X*.301+Y*.033,q-X*1.202+Y*.033,.06,.072,'orange',.008,Y)
        sw.box(q-X*1.421,(.173,.105,.078),'conduct',.011,.008)
    sw.box(p-X*.764+Y*.103,(.677,.112,.236),'orange',.033,.018)
    sw.box(p-X*.764+Y*.159,(.563,.026,.143),'ink',.013,.006)
    sw.tag('feeder',p-X*.764+Y*.173,.461,.097,FRONT)
    for x in (-1.22,-.25): sw.bolt(p+X*x+Y*.123,Y,.043,'titanium',True)
    p=V((.381,.433,2.483))
    b.box(p,(.628,.072,.154),'black',.022,.009)
    indicator('FeederLive',p+Y*.042,FRONT,'pilot',.484,.084)

def crown():
    b=Module('Crosshead')
    q=V((0,0,5.177))
    b.box(q,(3.567,.954,.343),'ink',.15,.026)
    b.box(q+Z*.131,(3.642,.976,.146),'ivory',.139,.021)
    b.box(q+Z*.199,(3.588,.928,.084),'armor',.134,.01)
    for s in SIDES:
        p=q+X*s*1.563
        b.box(p,(.288,1.007,.47),'orange',.081,.014)
        for t in SIDES:
            q2=p+Y*.507*t
            b.bolt(q2,Y*t,.063,'ink',True)
        for t in SIDES:
            q2=V((s*.977,t*.497,5.143))
            b.box(q2,(.606,.056,.227),'mist',.027,.006)
            b.tag('bands',q2+Y*t*.03,.474,.084,FRONT if t>0 else INSIDE)
        p=V((s*1.352,0,5.335))
        bushing(b,p,Z,.245,.867,6)
        u=p+Z*.861
        annulus(b,u-Z*.023,Z,.336,.027,.036,'alloy',24)
        for j in range(4):
            v=X*cos(j*pi/2)+Y*sin(j*pi/2)
            b.shaft(u+v*.132,u+v*.321-Z*.023,.019,'alloy',8)
        b.box(u+Z*.092,(.294,.354,.232),'armor',.043,.023)
        b.turn(u+Z*.095,X*s,[(-.203,.091,'ink'),(-.113,.104,'titanium'),(.184,.14,'brass'),
           (.317,.133,'black'),(.359,.128,'armor')],'armor',18)
        p=V((s*1.893,0,6.291))
        end=Module('FeederLeft' if s<0 else 'FeederRight',p)
        end.socket=('hv_side',p,X*s)
        end.turn(p,X*s,[(-.226,.122,'ink'),(-.174,.14,'orange'),(-.112,.142,'titanium'),
          (-.071,.146,'black'),(-.046,.119,'chrome'),(-.019,.109,'brass'),
          (0,.084,'black'),(-.026,.071,'black')],'black',20)
        for t in SIDES: end.bolt(p-X*s*.083+Y*t*.123,Y*t,.027,'ink',True)
    q=V((0,0,5.395))
    bushing(b,q,Z,.309,1.416,9)
    a=q+Z*1.218
    annulus(b,a,Z,.418,.041,.053,'alloy',28)
    for j in range(6):
        v=V((sin(j*pi/3),cos(j*pi/3),0))
        b.shaft(a+v*.218+Z*.093,a+v*.404,.024,'chrome',8)
    q=V((0,0,7.026))
    m=Module('FeederPort',q)
    m.socket=('hv_overhead',q,Z)
    m.turn(q,Z,[(-.296,.141,'ink'),(-.236,.23,'titanium'),(-.183,.239,'orange'),
      (-.09,.224,'black'),(-.067,.198,'chrome'),(-.049,.172,'brass'),
      (-.019,.144,'conduct'),(0,.093,'black'),(-.063,.079,'ink')],'ink',24)
    for t in SIDES:
        p=V((0,t*.492,5.166))
        b.box(p,(.929,.122,.364),'ivory',.062,.012)
        b.tag('pylonid',p+Y*t*.063+X*.119,.463,.179,FRONT if t>0 else INSIDE)
        b.tag('wingb',p+Y*t*.063-X*.269,.18,.145,FRONT if t>0 else INSIDE)
    for s in SIDES:
        p=V((s*1.712,0,5.424))
        b.turn(p,Z,[(-.062,.111,'ink'),(.016,.112,'armor'),(.042,.093,'amber'),
                    (.124,.093,'ink'),(.139,.096,'chrome')],'chrome',14)

def build():
    plinth()
    ribs()
    knife()
    crown()
