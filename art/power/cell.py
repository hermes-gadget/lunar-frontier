"""P08 Tide. A ribbed cell bridge above an unobstructed cassette line."""
from powerkit import *

def cradle(b):
    # Folded bridge legs support both ends of the plate stack. Leave an honest
    # opening above the rollers, including room for a passing oxygen cartridge.
    b.box((-.253,0,2.694),(3.744,3.049,.262),'armor',.24,.024)
    b.box((-.224,0,2.816),(3.719,3.011,.122),'ink',.212,.018)
    for t in SIDES:
        f=FRONT if t>0 else INSIDE
        b.box((0,t*1.161,1.899),(2.011,.752,1.326),'ink',.123,.022)
        b.box((0,t*1.41,1.943),(2.019,.297,1.343),'armor',.063,.014)
        for s in SIDES:
            p=V((s*.906,t*.861,1.894))
            b.box(p,(.214,.332,1.469),'ivory',.043,.011)
            b.beam((s*.823,t*.831,1.776),(s*1.414,t*.861,2.567),.174,.216,'ivory',.017,Y)
            b.beam((s*.883,t*.825,1.878),(s*1.361,t*.832,2.513),.047,.24,'orange',.008,Y)
            b.box((s*.963,t*1.356,2.484),(.16,.439,.281),'orange',.036,.007)
        b.box((-.228,t*1.487,2.67),(3.472,.181,.266),'ivory',.04,.012)
        for j in range(4):
            p=V((-1.736+.814*j,t*1.578,2.679))
            if t>0 or j!=2: b.bolt(p,f[2],.031,'titanium',True)
        if t<0: b.tag('bands',(-.14,-1.58,2.673),1.101,.154,INSIDE)
    for j in range(4):
        p=V((-.94+j*.499,0,2.565))
        b.box(p,(.298,1.36,.052),'black',.037,.008)
        b.box(p-Z*.025,(.123,.981,.023),'lamp',.021,.004)
    for s in SIDES:
        p=V((s*2.301,0,2.681))
        for t in SIDES:
            b.box(p+Y*t*.773-Z*.202,(.234,.173,.353),'armor',.026,.008)
        b.box(p,(.303,1.733,.217),'ivory',.069,.013)
        b.box(p+X*s*.137,(1.41,.176,.064),'black',.031,.005,side(s))
        b.tag('bands',p+X*s*.171,.867,.104,side(s))
        for t in SIDES:
            b.box(p+X*s*.172+Y*t*.581,(.024,.143,.056),'pilot',.014,.003)
            b.beam(p+Y*t*.419,p-X*s*.437+Y*t*.571+Z*.024,.152,.157,'ink',.01)

def reactants(s):
    key='hydrogen' if s>0 else 'oxygen'
    label='H₂' if s>0 else 'O₂'
    f=FRONT if s>0 else INSIDE
    b=Module('HydrogenFlask' if s>0 else 'OxygenFlask')
    h=2.246 if s>0 else 2.108
    p=V((1.689,s*1.255,1.236))
    b.turn(p,Z,[(0,.503,'black'),(.049,.517,'armor'),(.116,.519,'ink'),(.153,.491,'titanium'),
        (.187,.464,'ivory'),(.269,.451,'silver'),(.317,.439,'silver'),(.672,.439,'seal'),
        (.716,.441,'mist'),(.762,.437,key),(h-.516,.437,'seal'),(h-.489,.441,'titanium'),
        (h-.417,.441,'bone'),(h-.39,.427,'bone'),(h-.302,.41,'bone'),(h-.24,.362,'bone'),
        (h-.194,.297,'armor'),(h-.175,.257,'black'),(h-.163,.146,'orange'),
        (h-.07,.138,'alloy'),(h-.01,.139,'seal'),(h,.094,'black')],'ink',28)
    for i,z in enumerate((.368,.65,h-.615)):
        annulus(b,p+Z*z,Z,.473,.049,.079,'armor' if i==1 else 'ivory',28)
        for j in range(8):
            n=X*cos(j*pi/4)+Y*sin(j*pi/4)
            b.bolt(p+Z*z+n*.473,n,.017,'alloy')
    for j in range(4):
        n=V((cos(pi*.25+j*pi*.5),sin(pi*.25+j*pi*.5),0))
        q=p+n*.449
        b.shaft(q+Z*.182,q+Z*(h-.401),.023,'titanium',10)
        b.shaft(q+Z*.692,q+Z*.886,.033,'seal',10)
    for orient in (f,side(1)):
        centre=p+Z*(h*.53+.037)+orient[2]*.438
        b.box(centre,(.491,.554,.103),'ink',.066,.012,orient)
        b.box(centre+orient[2]*.052,(.441,.511,.048),key,.043,.007,orient)
        b.tag(label,centre+orient[2]*.077+Z*.052,.312,.181,orient)
        b.tag('source' if s>0 else 'inlet',centre+orient[2]*.077-Z*.121,.347,.078,orient)
        ringposts(b,centre+orient[2]*.076,orient,.367,.431,.014)
    t=p+Z*h
    # Flexible couplers route inward over the transfer bridge.
    q=V((.953,.479*s,3.631))
    b.pipe([t-Z*.044,t+Z*.159,t+Z*.159-Y*.34*s,
           (1.271,.607*s,t.z+.159),(1.183,.479*s,3.631),q],.063,'alloy',.091,14)
    b.turn(q,X,[(0,.111,'armor'),(.046,.111,'seal'),(.068,.088,key),
                       (.118,.087,'titanium'),(.159,.077,'alloy')],'alloy',12)
    b.turn(t,Z,[(.017,.079,'ink'),(.028,.079,key),(.071,.078,'titanium'),
          (.102,.07,'seal')],'alloy',16)
    b.shaft(p+Z*.259-X*.349,p+Z*.259-X*.773,.073,'titanium',12)
    q=p+Z*(h-.384)
    b.beam(q-X*.361,(.841,s*.772,q.z-.209),.196,.144,'ink',.009,Z)
    b.turn(q,-X,[(.348,.091,'chrome'),(.425,.124,'ink'),(.491,.123,'orange'),(.545,.112,'titanium')],'armor',16)
    grip(b,p+Z*.509+f[2]*.431,f,.287)

def discharge(b):
    # Broad condensate reservoir with armoured bands and an over-centre latch.
    p=V((-1.616,1.231,1.93))
    b.box(p,(1.163,.944,1.342),'water',.164,.066)
    for z in (-.617,.621):
        b.box(p+Z*z,(1.179,.98,.159),'ivory',.134,.024)
        b.box(p+Z*z*.89,(1.188,.956,.047),'ink',.157,.007)
    for s in SIDES:
        b.box(p+X*s*.442,(.112,.993,1.206),'mist',.023,.011)
        for j in SIDES:
            q=p+X*s*.444+Y*j*.493
            b.box(q,(.098,.041,.206),'ink',.014,.006)
            for h in SIDES: b.bolt(q+Y*j*.023+Z*h*.064,Y*j,.021,'alloy',True)
    for f in (FRONT,side(-1)):
        q=p+f[2]*(.471 if f==FRONT else .597)
        b.box(q,(.682,.693,.111),'ink',.087,.011,f)
        b.box(q+f[2]*.057,(.612,.623,.031),'water',.072,.006,f)
        b.tag('H₂O',q+f[2]*.075+Z*.076,.472,.195,f)
        b.tag('water',q+f[2]*.075-Z*.143,.411,.083,f)
        ringposts(b,q+f[2]*.073,f,.512,.527,.014)
    grip(b,p+Y*.478-Z*.443,FRONT,.472)
    p=V((-1.536,.94,2.651))
    b.turn(p,Z,[(-.077,.148,'armor'),(.049,.148,'black'),(.061,.136,'water'),
       (.133,.13,'alloy'),(.17,.119,'ink')],'ink',16)

def plates():
    b=Module('CellStack')
    p=V((-.292,.011,3.517))
    f=side(1)
    b.box(p,(2.375,1.215,1.127),'black',.132,.019)
    # Alternating separators, dark membranes, compressive headers and copper pickups.
    for j in range(27):
        q=p+X*((j-13)*.076)
        b.box(q,(1.588,1.174,.049),'armor' if j%3 else 'edge',.123,.0056,f)
        b.box(q+X*.033,(1.535,1.09,.024),'black',.092,.003,f)
        for s in SIDES:
            b.box(q+Y*s*.794+Z*.061,(.031,.022,.577),'alloy',.009,.002)
        if j%3==1:
            b.box(q+Z*.61,(.074,1.32,.121),'bridge',.016,.002)
            for s in SIDES:
                b.box(q+Y*s*.503+Z*.673,(.083,.119,.034),'conduct',.009,.002)
    for s in SIDES:
        q=p+X*s*1.124
        b.box(q,(1.75,1.319,.199),'orange',.152,.027,f)
        b.box(q+X*s*.104,(1.594,1.206,.064),'ivory',.129,.011,f)
        b.box(q+X*s*.147,(1.421,1.061,.046),'ink',.116,.008,f)
        b.box(q+X*s*.164,(1.064,.779,.076),'ivory',.121,.012,f)
        if s>0:
            b.tag('cellid',q+X*s*.204+Z*.131,.541,.198,side(s))
            b.tag('TIDE',q+X*s*.204-Z*.157,.466,.104,side(s))
        for j in SIDES:
            for k in SIDES:
                v=q+Y*j*.702+Z*k*.48+X*s*.17
                b.turn(v,X*s,[(-.051,.101,'seal'),(.004,.101,'chrome'),
                  (.043,.091,'ink'),(.077,.068,'alloy')],'alloy',12)
                b.bolt(v+X*s*.076,X*s,.041,'titanium',True)
        b.box(q-Z*.616,(.422,1.972,.203),'ink',.04,.012)
    for s in SIDES:
        for z in (-.454,.441):
            q=p+Y*s*.79+Z*z
            b.shaft(q-X*1.124,q+X*1.124,.047,'alloy',14)
            for j in range(4):
                v=q+X*(-.797+j*.531)
                b.shaft(v-X*.056,v+X*.056,.061,'seal',12)
        b.box(p+Y*s*.85+Z*.25,(2.051,.098,.079),'bridge',.016,.006)
        b.box(p+Y*s*.855-Z*.137,(2.044,.108,.128),'black',.023,.008)
        if s>0:
            indicator('StackLive',p+Y*.91-Z*.137,FRONT,'active',1.766,.061)
        else:
            b.tag('cellw',p-Y*.913-Z*.137,.883,.097,INSIDE)
        b.box(p+Y*s*.391+Z*.693,(2.344,.14,.068),'conduct',.027,.008)
        for i in SIDES:
            b.bolt(p+Y*s*.391+Z*.731+X*i*1.031,Z,.031,'titanium',True)
    q=V((-1.936,0,3.485))
    b.box(q,(.346,1.016,1.209),'ink',.112,.018)
    vent(b,q-X*.188,side(-1),.89,.771,8,True)
    for s in SIDES:
        f=FRONT if s>0 else INSIDE
        p=q+Y*s*.498
        b.turn(p,f[2],[(-.072,.152,'alloy'),(.006,.172,'ink'),
          (.048,.162,'orange'),(.126,.139,'seal')],'seal',16)
        b.pipe([p+f[2]*.093,p+f[2]*.309,p+f[2]*.402+X*.401,
                (-1.535,.94*s,3.29),(-1.535,.94*s,2.788)],.074,'titanium',.081,12)
    b.box((.394,0,4.246),(1.263,.329,.101),'ivory',.053,.012)
    b.tag('isolator',(.394,0,4.298),.979,.183,PLAN)
    condensers(b)

def condensers(b):
    # Repeat the three copper returns at successively lower levels. From a
    # distance this stepped heat exchanger identifies the stack end of P08.
    q=V((-1.981,0,3.802))
    b.box(q,(.425,1.384,.589),'armor',.097,.019)
    b.box(q+Z*.309,(.441,1.411,.107),'orange',.047,.013)
    b.box(q-X*.227,(1.206,.377,.063),'ivory',.044,.009,side(-1))
    b.tag('TIDE',q-X*.261,.782,.193,side(-1))
    for k in range(3):
        y=(k-1)*.477
        x=-.517-.235*k
        h=4.729-.174*k
        q0=V((-1.98,y,4.113))
        a=V((x,y,4.063))
        b.pipe([q0,q0+Z*(h-q0.z),(-1.496,y,h),(x-.129,y,4.316),
                (x,y,4.252),a],.074,'bridge',.108,14)
        for p in (q0,a):
            b.turn(p,Z,[(0,.124,'ink'),(.054,.121,'chrome'),(.099,.114,'ink'),
              (.124,.093,'tab'),(.176,.089,'titanium')],'ink',18)
        for j in range(3):
            x0=-1.809+j*.111
            b.shaft((x0,y,h),(x0+.041,y,h),.088,'conduct',12)
    for s in SIDES:
        p=V((-.184,1.239*s,2.918))
        for i in range(4):
            q=p+X*(i-1.5)*.513
            b.box(q,(.471,.45,.114),'armor',.037,.011)
            b.box(q+Z*.059,(.414,.369,.059),'mist',.024,.006)
            b.box(q+Z*.093,(.261,.12,.014),'seal',.019,.002)
            for j in SIDES: b.bolt(q+Z*.089+X*j*.163,Z,.014,'ink')
    b.box((-1.986,.001,4.224),(.147,.721,.229),'ink',.026,.006)
    b.box((-1.986,.008,4.356),(.167,1.353,.106),'mist',.031,.008)
    for y in (-.59,-.251,.251,.59):
        b.bolt((-1.986,y,4.412),Z,.024,'alloy',True)

def circulation():
    b=Module('Recirculator')
    p=V((-1.594,-1.187,1.93))
    b.box(p,(1.163,.927,1.327),'armor',.137,.021)
    b.box(p+Z*.594,(1.152,.961,.151),'ivory',.118,.014)
    for j in range(4):
        b.box(p-X*.571+Z*((j-1.5)*.184),(.09,.82,.134),'titanium',.028,.007)
    p-=Y*.498
    b.turn(p,-Y,[(-.09,.492,'ink'),(.012,.546,'ivory'),(.059,.548,'seal'),
          (.073,.489,'black')],'black',32)
    annulus(b,p-Y*.125,-Y,.499,.063,.121,'armor',32)
    for j in range(12):
        q=p+(X*cos(j*pi/6)+Z*sin(j*pi/6))*.469
        b.bolt(q-Y*.184,-Y,.019,'alloy')
    rotor=actuator('Circulation',p-Y*.129,'Y',-360.,'Continuous coolant pump witness wheel. Rotate about local +Z while active.')
    q=rotor.origin
    rotor.turn(q,-Y,[(-.043,.103,'armor'),(.023,.127,'water'),(.047,.101,'chrome')],'chrome',24)
    annulus(rotor,q,Y,.411,.022,.054,'orange')
    for j in range(6):
        n=V((sin(j*pi/3),0,cos(j*pi/3)))
        edge=V((-n.z,0,n.x))
        rotor.beam(q+n*.076,q+n*.397+edge*.043,.056,.048,'ivory' if j else 'orange',.009,Y)
    rotor.bolt(q-Y*.046,-Y,.052,'ink',True)
    for s in SIDES:
        b.beam(p+X*.234*s-Z*.441-Y*.237,p+X*.234*s+Z*.441-Y*.237,.032,.038,'ink',.004,Y)
        for j in SIDES: b.shaft(p+X*.234*s+Z*j*.424-Y*.237,p+X*.234*s+Z*j*.424-Y*.117,.022,'alloy',8)

def console():
    b=Module('Distribution')
    p=V((0,1.626,1.918))
    top=control_face(b,p,FRONT,2.081,1.253)
    for x,name,res,tag in [( .666,'Hydrogen','hydrogen','H₂'),(.361,'Oxygen','oxygen','O₂'),(.056,'Water','water','H₂O')]:
        bar(b,top+X*x+Y*.046,name,res,tag)
    q=top-X*.524
    switch_box(b,q+Y*.014,'StackSwitch')
    b.tag('stack',q+Y*.002+Z*.432,.468,.111,FRONT)
    b.tag('start',q+Y*.002+Z*.291,.283,.071,FRONT)
    b.tag('off',q+Y*.002-Z*.298,.318,.072,FRONT)
    # A light engraved leader joins the exact stop to its caption below.
    h=q+Y*.004
    b.pipe([h-X*.239+Z*.055,h-X*.282+Z*.064,h-X*.282-Z*.298,
            h-X*.163-Z*.298],.004,'mist',.022,7)
    b.shaft(h-X*.239+Z*.055,h-X*.239+Z*.055+Y*.008,.012,'orange',10)
    b.box(q-Z*.411,(.532,.052,.081),'black',.011,.003)
    indicator('BusLive',q+Y*.029-Z*.411,FRONT,'pilot',.442,.035)
    for s in SIDES:
        p=V((s*.92,1.763,1.913))
        b.pipe([p-Z*.325,p+Y*.112-Z*.325,p+Y*.112+Z*.325,p+Z*.325],.023,'orange',.049)
        for k in SIDES:
            b.shaft(p-Y*.056+Z*k*.325,p+Z*k*.325,.044,'black',12)
    p=V((0,-1.606,1.887))
    b.box(p,(2.093,.241,1.18),'ivory',.093,.018)
    vent(b,p-Y*.136+X*.44,INSIDE,.786,.833,9)
    b.box(p-X*.503-Y*.132,(.816,.081,.847),'mist',.036,.009)
    b.tag('cellid',p-X*.51-Y*.174+Z*.124,.627,.219,INSIDE)
    b.tag('warning',p-X*.498-Y*.174-Z*.138,.669,.129,INSIDE)
    grip(b,p-X*.507-Y*.174-Z*.278,INSIDE,.451)
    p=V((0,-1.891,1.101))
    for j in range(7):
        q=p+X*.344*(j-3)
        b.box(q,(.29,.209,.034),'ink',.032,.006,INSIDE)
        b.box(q-Y*.019,(.177,.107,.032),'mist',.028,.006,INSIDE)
        for s in SIDES: b.bolt(q-Y*.033+X*.053*s,-Y,.018,'alloy',True)
    return b

def build():
    b=transfer('cell')
    cradle(b)
    discharge(b)
    for s in SIDES: reactants(s)
    plates()
    circulation()
    console()
