"""Cabin pressure vessel, boarding lock, deck and equipment."""
from tooling import *

def hull():
    c=Batch('PressureVessel')
    # The pressure vessel, collars, facade and backing plates have real voids.
    c.rim((0,.54,3.85),arch(4.87,3.66,.83,.59),arch(4.38,3.26,.68,.54),8.33,'ink',INSIDE,.018)
    for i,y in enumerate((-3.24,-1.42,.49,2.4,4.51)):
        c.rim((0,y,3.85),arch(4.44,3.3,.70,.55),arch(4.04,2.99,.62,.39),.195,'armor',INSIDE,.015)
        c.rim((0,y,3.855),arch(4.14,3.10,.68,.39),arch(3.97,2.936,.59,.38),.111,'mist',INSIDE,.014)
        for s in (-1,1):
            for h in (2.86,3.11,4.32,4.62):
                c.bolt((1.986*s,y,h),-X*s,.027,'titanium',True)
    for r,y in enumerate((-2.33,-.465,1.445,3.455)):
        L=[1.605,1.7,1.7,1.90][r]
        c.rim((0,y,3.85),arch(4.42,3.32,.68,.54),arch(4.27,3.14,.67,.47),L,'ceramic',INSIDE,.016)
        for s in (-1,1):
            c.box((s*2.117,y,3.31),(L-.016,1.31,.065),'mist',.11,.016,side(-s))
            c.box((s*2.088,y,4.386),(L-.016,.63,.097),'ivory',.083,.022,side(-s))
            c.box((s*1.52,y,5.14),(.21,L-.045,.18),'ink',.052,.019)
            # Cove lighting recessed in oblique closeout panels.
            f=frame(X*.707+Z*(-.707*s),Y)
            f=frame(-f[0],f[1])
            p=V((s*1.758,y,4.997))
            c.box(p,(.745,L-.011,.077),'ivory',.08,.018,f)
            c.box(p+f[2]*.045,(.225,L-.245,.076),'ink',.072,.013,f)
            c.box(p+f[2]*.079,(.122,L-.34,.024),'lamp' if r%2==0 else 'tube',.032,.007,f)
            for k in (-1,1):
                c.box(local(p,f,.0,k*(L*.5-.205),.105),(.222,.042,.03),'armor',.01,.005,f)
                for t in (-1,1):
                    c.bolt(local(p,f,.29*t,k*(L*.5-.11),.045),f[2],.017,'armor')
            for j in range(8):
                c.box(local(p,f,s*.235,(j-3.5)*.115,.042),(.102,.03,.012),'black',.01,.004,f)
    # Overhead acoustic baffles and central exposed cable basket.
    g=Batch('Overhead')
    for s in (-1,1):
        for j in range(8):
            y=-2.765+j*.96
            g.box((.864*s,y,5.326),(.955,.932,.123),'ivory',.064,.025)
            g.box((.906*s,y,5.261),(.68,.72,.019),'mist',.061,.005)
            if j%3==1:
                g.box((.906*s,y,5.242),(.49,.54,.038),'ink',.065,.006)
                for i in range(9):
                    g.box((.906*s,y+(i-4)*.05,5.216),(.416,.017,.04),'armor',.005,.004)
            else:
                for k in (-1,1):
                    g.box((.906*s,y+.274*k,5.245),(.39,.023,.025),'armor',.007)
                    g.bolt((.6*s,y+k*.32,5.25),-Z,.015,'armor')
        g.shaft((s*.37,-3.01,5.184),(s*.37,3.429,5.184),.036,'alloy',16)
        g.box((s*.371,.177,5.24),(.058,6.499,.10),'ink',.01,.007)
    for j in range(7):
        x=(j-3)*.101
        g.shaft((x,-3.14,5.26),(x,3.434,5.26),.044 if j%2 else .035,
                ['black','mist','ink','orange','black','alloy','black'][j],12)
    for j in range(10):
        y=-2.972+j*.702
        g.box((0,y,5.191),(.765,.082,.074),'armor',.018,.012)
        g.box((0,y,5.15),(.41,.072,.013),'ink',.013,.004)
    for y in (-1.4,2.40):
        g.box((0,y,5.14),(.92,.387,.13),'ivory',.085,.024)
        g.box((0,y,5.07),(.713,.252,.046),'black',.042,.008)
        for s in (-1,1):
            g.box((s*.164,y,5.045),(.28,.158,.024),'lamp',.041,.006)
    deck=Batch('FlightDeck')
    deck.box((0,.602,2.305),(3.60,8.072,.12),'ink',.04,.012)
    for i in range(10):
        y=-2.968+i*.883
        deck.box((0,min(y,4.806),2.363),(1.443,.862 if i!=9 else .68,.066),'grid',.074,.009)
        for s in (-1,1):
            deck.box((s*1.33,y,2.363),(.846,.862,.066),'armor',.069,.009)
            deck.box((s*1.322,y,2.393),(.604,.658,.012),'grid',.062,.003)
            for t in (-1,1):
                deck.bolt((.613*s,y+.32*t,2.397),Z,.016,'alloy',True)
            # Captive tie-down tracks and dished lugs.
            deck.box((.807*s,y,2.374),(.139,.866,.048),'titanium',.012,.007)
            deck.box((.807*s,y,2.395),(.053,.836,.009),'seal',.008,.002)
            for k in range(5):
                deck.shaft((.807*s,y+(k-2)*.157,2.392),(.807*s,y+(k-2)*.157,2.401),.043,'seal',12)
            deck.box((s*.745,y,2.397),(.016,.819,.008),'orange',.003)
            deck.box((s*.663,y,2.399),(.029,.281,.005),'ceramic',.005)
            if i%2:
                deck.box((s*1.046,y,2.4),(.042,.317,.006),'tube',.007)
    deck.tag('upw',(0,3.367,2.400),.79,.096,PLAN)
    # Split chevrons point to EVA even when floor marker lamps are off.
    for y in (.57,2.34,4.24):
        for s in (-1,1):
            deck.prism((0,y,2.397),[(.04*s,.12),(.34*s,-.04),(.34*s,-.12),(.04*s,.037)],.004,'orange')
    for s in (-1,1):
        deck.box((s*1.043,5.,2.401),(.037,.68,.007),'orange',.008,.002)
    # Rear dogged service bulkhead and inspection port.
    c.prism((0,-3.388,3.85),arch(4.43,3.28,.68,.5),.302,'armor',FRONT,.025)
    c.prism((0,-3.19,3.70),arch(2.39,2.77,.52,.31),.17,'seal',FRONT,.025)
    c.bezel((0,-3.093,3.70),2.39,2.77,.096,.143,.46,'ivory',FRONT,.018)
    c.prism((0,-3.054,3.65),arch(1.945,2.38,.37),.092,'mist',FRONT,.02)
    for z,r,m in ((-3.003,.443,'ink'),(-2.97,.394,'alloy'),(-2.932,.367,'seal'),(-2.928,.31,'glass')):
        c.shaft((0,z-.037,4.021),(0,z,4.021),r,m,40)
    for j in range(16):
        a=j*pi/8
        c.bolt((.38*cos(a),-2.962,4.021+.38*sin(a)),Y,.018,'chrome',True)
    c.tag('aft',(0,-3.,3.34),1.03,.177,FRONT)
    for s in (-1,1):
        c.pipe([(s*.668,-3.02,3.39),(s*.668,-2.829,3.39),(s*.668,-2.829,4.294),(s*.668,-3.02,4.294)],.033,'orange')
        for z in (3.19,4.01,4.50):
            c.box((1.035*s,-3.012,z),(.23,.14,.096),'ink',.018,.009,FRONT)
            c.bolt((1.03*s,-2.962,z),Y,.046,'chrome',True)
        c.box((s*1.556,-3.085,3.621),(.56,1.68,.22),'ivory',.101,.016,FRONT)
        c.tag('port' if s<0 else 'star',(s*1.56,-2.970,4.21),.379,.08,FRONT)

def lock():
    p=Batch('EgressFrame')
    # Pocket for two leaves. Opening runs from deck level to z 4.95.
    for s in (-1,1):
        f=INSIDE if s<0 else FRONT
        y=5.05+s*.26
        p.rim((0,y,3.696),arch(4.93,3.772,.705,.484),arch(2.39,2.641,.315,.13),.16,'ivory',f,.024)
        p.rim((0,y+s*.063,3.666),arch(2.992,3.04,.49,.262),arch(2.265,2.606,.302,.121),.185,'ink',f,.018)
        p.rim((0,y+s*.151,3.69),arch(2.96,2.948,.475,.239),arch(2.63,2.706,.355,.17),.082,'mist',f,.013)
        p.rim((0,y+s*.186,3.69),arch(2.604,2.702,.346,.168),arch(2.515,2.637,.331,.152),.021,'orange',f,.004)
        p.rim((0,y+s*.111,3.666),arch(2.405,2.686,.32,.14),arch(2.266,2.606,.303,.12),.14,'titanium',f,.011)
        yt=y+s*.206
        for t in (-1,1):
            x=t*1.411
            for i in range(7):
                p.bolt((x,yt,2.774+i*.303),f[2],.025,'chrome',True)
            # Outer handle and deep recess.
            x=t*(1.725 if s<0 else 1.82)
            p.box((x,y+s*.112,3.87),(.428,1.488,.152),'armor',.092,.022,f)
            p.box((x,y+s*.202,3.84),(.362,1.16,.049),'seal',.053,.011,f)
            p.pipe([(x,yt,3.416),(x,yt+s*.182,3.416),(x,yt+s*.182,4.219),(x,yt,4.219)],.039,'orange')
            for z in (3.416,4.219):
                p.shaft((x,yt,z),(x,yt+s*.067,z),.081,'alloy')
                p.shaft((x,yt+s*.063,z),(x,yt+s*.089,z),.057,'ink')
            p.tag('grip',(x-.03*t,y+s*.191,4.512),.301,.062,f)
            for z in (3.07,4.46):
                p.box((1.294*t,yt+s*.012,z),(.165,.227,.078),'ink',.022,.008,f)
                p.box((1.294*t,yt+s*.056,z),(.099,.143,.031),'titanium',.018,.006,f)
                p.bolt((1.294*t,yt+s*.075,z),f[2],.026,'chrome',True)
            for z in (2.664,4.583):
                p.box((1.227*t,yt,z),(.041,.144,.023),'pilot',.011,.004,f)
        p.box((0,yt,5.183),(2.07,.30,.102),'black',.055,.015,f)
        p.tag('exitw',(0,yt+s*.053,5.186),.758,.122,f)
        for t in (-1,1):
            p.box((t*.717,yt+s*.059,5.187),(.409,.077,.029),'tube',.019,.005,f)
    for s in (-1,1):
        p.box((2.541*s,5.05,3.643),(.106,.45,2.29),'armor',.032,.009)
    p.box((0,5.05,5.311),(3.58,.423,.57),'ink',.044,.018)
    p.box((0,5.05,2.18),(3.935,.415,.416),'ink',.024,.014)
    p.box((0,5.00,2.363),(2.184,.77,.074),'alloy',.03,.008)
    for y in (4.735,4.827,5.23,5.327):
        p.box((0,y,2.401),(2.11,.034,.006),'seal',.007)
    # Handwheel and release paddle on the inboard starboard jamb.
    for s in (-1,1):
        x=1.742*s
        p.box((x,4.563,3.008),(.442,.445,.222),'mist',.08,.018,INSIDE)
        p.box((x,4.438,3.018),(.35,.345,.062),'black',.039,.009,INSIDE)
        p.shaft((x,4.41,3.02),(x,4.378,3.02),.112,'seal')
        p.shaft((x,4.38,3.02),(x,4.342,3.02),.085,'orange' if s>0 else 'teal')
        p.bolt((x,4.338,3.019),-Y,.031,'alloy',True)
        p.tag('open' if s>0 else 'vent',(x,4.401,3.148),.309,.055,INSIDE)
    for s in (-1,1):
        x=s*.59
        b=Batch('HatchL' if s<0 else 'HatchR',(x,5.05,3.69))
        b.scale=V((1.,.78,.98))
        b.box((x,5.05,3.69),(1.178,2.606,.131),'ink',.017,.009,INSIDE)
        for j in (-1,1):
            f=INSIDE if j<0 else FRONT
            y=5.05+j*.079
            b.box((x,y,3.688),(1.122,2.51,.067),'ivory',.081,.015,f)
            b.box((x-.064*s,y+j*.038,3.555),(.882,1.795,.037),'mist',.118,.009,f)
            b.box((x-.064*s,y+j*.059,3.583),(.789,1.578,.023),'ivory',.088,.006,f)
            b.box((.063*s,y+j*.067,3.693),(.066,2.371,.029),'orange',.017,.005,f)
            for z in (2.748,4.506):
                b.box((.938*s,y+j*.063,z),(.24,.256,.042),'armor',.033,.009,f)
                b.bolt((.931*s,y+j*.088,z),f[2],.058,'chrome',True)
            for z in (3.20,3.999):
                b.box((.158*s,y+j*.078,z),(.072,.065,.026),'titanium',.015,.004,f)
            if s*j<0:
                b.tag('07b',(x-s*.043,y+j*.074,3.899),.574,.437,f)
                b.tag('warn',(x-s*.043,y+j*.074,3.238),.634,.259,f)
            else:
                b.tag('wingb',(x-s*.043,y+j*.074,3.88),.642,.499,f)
                b.tag('shipb',(x-s*.043,y+j*.074,3.459),.627,.075,f)
                b.tag('cargob',(x-s*.043,y+j*.074,3.344),.537,.051,f)
            b.tag('clear',(x,y+j*.039,4.683),.555,.104,f)

def ramp():
    a=Batch('Ramp',(0,5.4,2.4))
    f=frame(X,(0,7.2,-2.4))
    pt=lambda x,y,d=0:local((0,5.4,2.4),f,x,y,d)
    L=hypot(7.2,2.4)
    a.box(pt(0,L/2,-.097),(2.254,L,.17),'ink',.089,.015,f)
    for s in (-1,1):
        a.box(pt(s*1.123,L/2,-.121),(.148,L,.246),'armor',.045,.016,f)
    for j in range(12):
        y=(j+.5)*L/12
        a.box(pt(0,y,-.035),(2.09,L/12-.022,.068),'grid',.033,.009,f)
        for dy in (-.20,0,.20):
            a.box(pt(0,y+dy,.006),(1.82,.032,.015),'alloy',.01,.003,f)
        for s in (-1,1):
            a.box(pt(s*.975,y,.0),(.061,L/12-.033,.012),'orange',.012,.004,f)
            a.bolt(pt(1.122*s,y,.006),f[2],.025,'alloy',True)
    # Two independent handrail spans leave an open lifting point at the knuckle.
    for s in (-1,1):
        x=1.164*s
        for k in (0,1):
            start=.224+L*k/2
            end=L*(k+1)/2-.293
            for y in (start,(start+end)/2,end):
                p=pt(x,y)
                a.box(p,(.191,.247,.126),'titanium',.036,.012,f)
                a.shaft(p,p+Z*.924,.038,'alloy',12)
                a.shaft(p,p+Z*.188,.074,'ink',12)
                a.shaft(p+Z*.176,p+Z*.223,.068,'orange',12)
            a.pipe([pt(x,start)+Z*.681,pt(x,start)+Z*.977,pt(x,end)+Z*.977,pt(x,end)+Z*.681],.046,'orange',.126,14)
            a.shaft(pt(x,start)+Z*.431,pt(x,end)+Z*.431,.024,'armor',12)
            for y in (start,end):
                a.box(pt(x,y)+Z*.815,(.106,.121,.187),'ink',.021,.006)
                a.box(pt(x,y)-X*(s*.057)+Z*.815,(.016,.062,.101),'tube',.006)
        for y in (.092,L*.5):
            a.shaft(pt(.968*s,y,-.102),pt(1.316*s,y,-.102),.149,'ink',16)
            a.shaft(pt(1.312*s,y,-.102),pt(1.334*s,y,-.102),.103,'alloy',16)
            a.bolt(pt(1.337*s,y,-.102),X*s,.074,'titanium',True)

def build_pressure():
    hull()
    lock()
    ramp()
