"""H03 Snipe. A bent suspension yoke has canted the entire coring hopper."""
from legacy import *

CENTER=V((.0,-.116,1.575))
LEAN=Matrix.Rotation(radians(12.2),3,'Y')@Matrix.Rotation(radians(-6.8),3,'X')
FRONT_BAY=V((.083,1.39,1.161))
DRILL=V((-1.817,.122,0))
def pos(x,y,z):
    return CENTER+LEAN@V((x,y,z))
def feet():
    for s in SIDES:
        for t in SIDES:
            damaged=s>0 and t>0
            p=V(((1.979 if damaged else 1.695)*s,(1.409 if damaged else 1.593)*t-.102,0.))
            top=pos(.788*s,.741*t,.327)
            yield s,t,p,top,damaged
def undercarriage():
    b=Module('Yokes')
    for j,(s,t,p,top,damaged) in enumerate(feet()):
        n='Shoe'+str(j+1)
        shoe=touch(n,p,.627)
        foot=p+Z*.218
        shoe.turn(p,Z,[(0,.246,'loam'),(.019,.297,'storm'),(.049,.314,'silt'),(.069,.311,'granite'),
            (.081,.287,'canvas'),(.096,.222,'steel'),(.106,.201,'ink'),(.139,.17,'steel'),
            (.158,.117,'seal'),(.213,.104,'titanium'),(.244,.088,'steel'),(.278,.043,'granite')],'steel',18)
        for k in range(6):
            a=rad(k,6)
            shoe.bolt(p+a*.251+Z*.091,Z,.017,'alloy')
            shoe.beam(p+a*.189+Z*.126,p+a*.109+Z*.181,.021,.027,'armor',.002)
        shoe.shaft(p+Z*.171,p+Z*.335,.067,'chrome',14)
        shoe.shaft(p+Z*.257,p+Z*.304,.092,'sand',14)
        hull(p+Z*.119,(.477,.477,.236))
        v=(top-foot)
        L=v.length
        q=foot+v*.478
        u=(Y*s-X*t).normalized()
        knee=foot+v*.664
        if damaged:
            knee+=V((.042,.293,-.147))
            q=knee*.64+foot*.36
            b.turn(q,(knee-q),[(0,.098,'chrome'),(.073,.131,'seal'),(.144,.133,'sand'),
                   (.23,.14,'granite'),((knee-q).length,.124,'steel')],'steel',14)
            b.shaft(foot,knee,.058,'steel',16)
            b.shaft(foot,foot.lerp(knee,.182),.085,'loam',16)
            hinge(b,knee,u,.142,'orange')
            rail(b,knee,top,.111,'worn','orange')
            for k in range(3):
                point=foot.lerp(knee,.24+k*.058)
                b.shaft(point,point+(knee-foot).normalized()*.029,.089,'burn',12)
            b.pipe([q,knee+Y*.115,knee+Y*.086+Z*.172,top+Y*.108,top],.021,'orange',.051)
            # A fractured brace remains bolted to the knee. Its missing
            # end hangs toward the ground, leaving one span exposed.
            q=knee+Y*.092
            b.bolt(q,Y,.039,'titanium',True)
            a=knee+Y*.07+X*.104
            c=a+V((.104,-.026,-.162))
            d=c+V((.175,-.107,-.154))
            b.beam(a,c,.119,.042,'sand',.004,Y)
            b.beam(c,d,.101,.036,'storm',.004,Y)
            b.beam(d,d+V((.007,-.011,-.137)),.067,.032,'granite',.005,Y)
            for i in range(2):
                ts=d+V((.016*i,-.01,-.115))
                te=ts+V((.032*i-.024,.018,-.071+i*.033))
                b.shaft(ts,te,.011,'steel',6)
            line=knee.lerp(top,.18)
            end=knee.lerp(top,.655)
            n=(line-end).normalized()
            for j in range(3):
                q0=knee.lerp(top,.261+j*.071)
                b.shaft(q0,q0+n*.023,.117,'loam' if j else 'burn',12)
            b.pipe([line+Y*.11,line+Y*.183,line+Y*.211-Z*.191,line+Y*.209-Z*.332-X*.097],.013,'burn',.052,8)
            # Crushed brace, originally a straight channel between the shoe
            # and the latch frame. The torn end points into clear space.
            root=knee+Y*.154+X*.038
            elbow=knee+Y*.194-X*.178-Z*.122
            dent=knee+Y*.174-X*.275-Z*.223
            tear=knee+Y*.193-X*.25-Z*.319
            for f0,f1,width,m in [(root,elbow,.087,'sand'),(elbow,dent,.081,'silt'),(dent,tear,.071,'steel')]:
                b.beam(f0,f1,width,.049,m,.005,Y)
                b.beam(f0+Y*.025,f1+Y*.025,width*.39,.013,'burn',.002,Y)
            for j in range(4):
                fray=tear+X*.019*(j-1.5)
                b.shaft(fray,fray+V((.013*j-.022,.026,-.038-.018*(j%3))),.009,'steel',6)
            b.bolt(root+Y*.027,Y,.028,'alloy',True)
            b.pipe([elbow,elbow-Y*.058-Z*.141,tear-Z*.122,tear-X*.098-Z*.139],.013,'sand',.04,8)
            rod(foot,knee,.137)
            rod(knee,top,.134)
        else:
            b.turn(foot,v,[(0,.081,'steel'),(.099,.088,'granite'),(.167,.093,'chrome'),(.194,.063,'chrome'),
                (.303*L,.063,'seal'),(.327*L,.102,'titanium'),(.358*L,.11,'sand'),(.379*L,.109,'seal'),
                (.393*L,.102,'worn'),(.751*L,.104,'indigo'),(.765*L,.109,'sand'),(.853*L,.111,'titanium'),
                (.868*L,.107,'ink'),(.91*L,.081,'steel'),(L,.085,'steel')],'alloy',16)
            for k in range(4):
                c=foot+v*(.408+.036*k)
                b.shaft(c,c+v.normalized()*.024,.109,'steel',14)
            a=V((s,t,.0))
            axis=v.normalized()
            f=frame(u,axis)
            outward=axis.cross(u).normalized()
            if outward.dot(a)<0: outward=-outward
            tangent=axis.cross(outward)
            f=frame(tangent,axis)
            b.box(knee+outward*.101,(.074,.247,.028),'granite',.015,.004,f)
            b.tag('no_step',knee+outward*.116,.191,.04,frame(axis,-tangent))
            rod(foot,top,.122)
        hinge(b,top,u,.139)
        b.beam(top-u*.083,top+u*.083,.276,.245,'indigo',.012,Z)
        for h in SIDES:
            anchor=pos(.86*s,.301*t,-.337) if h>0 else pos(.312*s,.831*t,-.327)
            pad=q+u*h*.075
            rail(b,pad,anchor,.046,'alloy','ink',10)
            b.shaft(pad,pad-u*h*.097,.066,'ink',12)
            rod(pad,anchor,.056)
        if not damaged:
            b.pipe([q,q+u*.152,foot+v*.812+u*.145,top+u*.153,
                    pos(.677*s,.574*t,.34)],.018,'black',.047,8)
        b.box(top,(.258,.229,.203),'titanium',.022,.006)
        b.pipe([top,top+X*s*.103,top+X*s*.097+Z*.172,pos(.611*s,.539*t,.495)],.026,'granite',.073)
    return b

def bell(b):
    p=CENTER
    b.turn(p,-Z,[(.434,.377,'ink'),(.551,.337,'granite'),(.572,.311,'burn'),(.666,.264,'brass'),
        (.752,.249,'steel'),(.797,.272,'granite'),(.987,.374,'granite'),(1.048,.425,'burn'),
        (1.074,.431,'steel'),(1.096,.431,'ink'),(1.097,.399,'night'),(.799,.233,'night'),
        (.674,.208,'night')],'night',36)
    for i in range(10):
        a=rad(i,10)
        b.pipe([p+a*.42-Z*.468,p+a*.384-Z*.553,p+a*.283-Z*.742,
                p+a*.334-Z*.886,p+a*.424-Z*1.04],.018,'brass',.054,8)
    for j in range(4):
        q=p-Z*(.829+j*.051)
        b.shaft(q,q-Z*.019,.308+j*.028,'burn',32)

def hull_and_foil():
    b=Module('Snipe',CENTER,rest=LEAN.to_euler())
    p=CENTER
    hull(p,(1.826,1.698,.976),LEAN)
    hull(pos(0,0,-.792),(.648,.648,.601),LEAN)
    b.box(p,(2.046,1.879,.87),'indigo',.457,.022)
    b.box(p-Z*.476,(2.158,2.009,.153),'steel',.526,.022)
    b.box(p-Z*.518,(2.077,1.956,.125),'ink',.48,.019)
    b.box(p+Z*.462,(2.108,1.941,.151),'granite',.489,.019)
    b.box(p+Z*.529,(2.101,1.927,.067),'sand',.487,.01)
    b.box(p+Z*.564,(2.001,1.833,.071),'titanium',.46,.009)
    bell(b)
    outline=arch(2.05,1.892,.458)
    for j,((x,y),(x2,y2)) in enumerate(zip(outline,outline[1:]+outline[:1])):
        u=V((x2-x,y2-y,0))
        width=u.length
        f=frame(u,Z)
        center=p+V(((x+x2)*.5,(y+y2)*.5,.0))
        b.box(center,(width-.009,.793,.076),'tea',.019,.012,f)
        shroud(b,local(center,f,0,0,.044),f,width-.021,.768,.051,'gilt',13,20,.014,j)
        for s in SIDES:
            b.box(local(center,f,s*(width*.5-.044),0,.067),(.052,.803,.069),
                   'burn' if (s<0 and j%2) else 'brass',.009,.004,f)
            for t in SIDES:
                b.bolt(local(center,f,s*(width*.5-.043),t*.357,.109),f[2],.021,'steel')
            b.box(local(center,f,0,s*.375,.067),(width-.061,.037,.074),'pearl',.008,.003,f)
        if j in (0,2,6):
            b.box(local(center,f,0,.02,.119),(width*.675,.392,.08),'granite',.046,.009,f)
            b.box(local(center,f,0,.02,.163),(width*.63,.352,.046),'worn',.036,.007,f)
            b.tag('H03',local(center,f,0,.076,.188),width*.414,.157,f)
            b.tag('H03sub',local(center,f,0,-.067,.188),width*.464,.041,f)
            ringposts(b,local(center,f,0,.017,.189),f,width*.541,.261,.017,True)
        if j==4:
            b.pipe([local(center,f,-.418,.311,.118),local(center,f,-.469,.145,.19),
                    local(center,f,-.515,-.236,.18),local(center,f,-.301,-.259,.112)],.026,'black',.092)
    for s in SIDES:
        for t in SIDES:
            # Tension bands protect the corners.
            q=p+V((s*.757,t*.693,0))
            b.shaft(q-Z*.561,q+Z*.547,.059,'titanium',12)
            b.shaft(q+Z*.306,q+Z*.476,.073,'sand',12)
            b.shaft(q-Z*.51,q-Z*.377,.073,'ink',12)
            b.bolt(q+Z*.552,Z,.05,'chrome',True)
    return b

def scarring(b):
    # Copper backing exposed under a broken thermal blanket and peeled strap.
    p=CENTER
    right=V((1.024,.005,0))+p
    f=side(1)
    for j in range(5):
        begin=local(right,f,.177+j*.043,-.234+j*.006,.128)
        end=local(right,f,.085+j*.024,-.327+j*.008,.124)
        b.beam(begin,end,.006+.002*j,.014,'burn' if j%2 else 'steel',.001,X)
    # Shredded foil below the bent front visor. An intact edge stays
    # under the seam while the tear catches sunlight at a shallow angle.
    front=p+V((.249,1.031,.139))
    b.prism(front,[(-.218,.147),(.146,.108),(.074,.042),(.133,-.019),(-.035,-.05),
           (-.122,-.121),(-.194,-.114),(-.105,.008)],.063,'burn',FRONT)
    b.prism(front+Y*.031,[(-.197,.122),(.078,.096),(-.017,.028),(.031,-.011),(-.082,-.044),
           (-.171,-.094),(-.087,.016)],.022,'granite',FRONT)
    for k in range(4):
        upper=front+V((.061*k-.074,.038,.118-.008*k))
        lower=upper+V((-.033+.018*k,.07,.016-.03*k))
        tip=lower+V((-.097+.058*k,.048-.017*k,-.104-.022*k))
        b.beam(upper,lower,.053,.012,'pearl',.001,Y)
        b.beam(lower,tip,.047,.013,'tea' if k%2 else 'gilt',.001,Y)
    f=frame((-1,1,0),Z)
    c=p+V((.799,.717,.0))
    # Front right corner diagonal authored with -X,+Y as tangent.
    for i in range(3):
        outline=[(-.187,-.24),(-.103,-.334),(-.057,-.318),(.059,-.357),(.221,-.319),
            (.164,-.242),(.091,-.293),(.009,-.177),(.037,-.092),(-.081,-.163),
            (-.092,-.238),(-.149,-.229)]
        scale=1.-i*.33
        edge=local(c,f,.011*i,-.261*(1.-scale),.123+i*.006)
        b.prism(edge,[(x*scale,y*scale) for x,y in outline],.008,['tea','storm','loam'][i],f)
    for i in range(4):
        top=local(c,f,-.046+i*.047,-.311,.153)
        out=top+f[2]*(.026+.014*i)-Z*.061
        b.beam(top,out,.022,.007,'gilt' if i%2 else 'pearl',.001,f[2])
        b.beam(out,out-Z*(.046+i*.031)-f[2]*.026,.023,.008,'burn',.001,f[2])
    b.pipe([p+V((.647,.971,.307)),p+V((.69,1.091,.328)),p+V((.836,1.002,.148)),
        p+V((1.024,.869,-.132)),p+V((1.04,.858,-.314))],.017,'seal',.078,8)
    for i in range(3):
        v=p+V((1.04,.858,-.31))
        b.pipe([v,v-Z*.048,v+V((.026*i-.028,.016*i,-.146+.022*i))],.0053,['burn','sand','brass'][i],.037,6)

def deck(b):
    p=CENTER+Z*.613
    # Raised gyro, two folded heat-rejection leaves and front camera bar.
    b.turn(p,Z,[(-.059,.581,'ink'),(-.023,.596,'alloy'),(.01,.579,'indigo'),
        (.046,.544,'tea'),(.132,.525,'gilt'),(.194,.486,'steel'),(.21,.46,'black'),
        (.234,.432,'armor'),(.266,.414,'ink'),(.268,.389,'bluesteel')],'steel',20,False)
    ringbolt(b,p+Z*.27,Z,.356,10,.021)
    b.turn(p,Z,[(.263,.262,'ink'),(.322,.273,'alloy'),(.339,.246,'sand'),
        (.357,.207,'indigo'),(.389,.164,'seal'),(.402,.135,'glass')],'steel',20)
    for s in SIDES:
        q=p+X*s*.744+Y*.039
        b.box(q+Z*.065,(.367,1.151,.218),'indigo',.039,.013)
        b.box(q+Z*.198,(.339,1.073,.061),'worn',.028,.006)
        for i in range(6):
            b.box(q+Y*(i-2.5)*.156+Z*.237,(.288,.141,.029),'wafer',.008,.003)
        for t in SIDES:
            b.shaft(q+Y*t*.519-X*.204+Z*.113,q+Y*t*.519+X*.204+Z*.113,.053,'alloy',12)
            hinge(b,q+Y*t*.519+X*s*.192+Z*.113,X*s,.061)
        b.pipe([q-Z*.02,q-X*s*.189+Y*.567+Z*.1,p+X*s*.451+Y*.579+Z*.16,
                p+X*s*.259+Y*.313+Z*.248],.026,'burn',.06)
    m=p+Y*.73
    b.box(m+Z*.164,(1.294,.369,.424),'indigo',.081,.018,FRONT)
    b.box(m+Z*.175+Y*.198,(1.267,.306,.126),'ivory',.044,.011,FRONT)
    b.tag('SNIPE',m+Y*.263+Z*.198,.643,.127,FRONT)
    b.tag('surveyb',m+Y*.263+Z*.087,.587,.041,FRONT)
    b.tag('wing',m+Y*.263+Z*.17-X*.467,.189,.176,FRONT)
    ringposts(b,m+Y*.263+Z*.172,FRONT,1.152,.19,.015,True)
    for j in range(3):
        q=m+Y*.271+X*.478+Z*(.097+j*.068)
        b.box(q,(.15,.027,.033),'sand' if j else 'ink',.005,.003,FRONT)
    b.box(m+Z*.391,(1.365,.463,.046),'worn',.041,.007)
    for s in SIDES:
        lens=m+X*s*.752+Y*.083+Z*.193
        b.box(lens,(.278,.373,.318),'armor',.037,.009)
        b.turn(lens,Y,[(.071,.158,'indigo'),(.177,.158,'alloy'),(.207,.147,'ink'),
            (.229,.135,'sand'),(.271,.136,'seal'),(.294,.133,'granite'),(.299,.108,'night'),
            (.251,.097,'optic'),(.262,.061,'glass'),(.278,.044,'optic')],'steel',24)
        b.box(lens+Z*.168+Y*.039,(.309,.523,.029),'ink',.035,.005)
        b.shaft(lens+X*s*.1,lens+X*s*.152,.117,'steel',14)
        b.bolt(lens+X*s*.153,X*s,.041,'granite',True)
        b.pipe([lens-Z*.108,lens-Z*.173-Y*.149,p+Y*.566+X*s*.573,
                p+Y*.481+X*s*.574+Z*.125],.019,'sand',.057)
    # The crumpled visor ends just short of the lens.
    q=m+X*.778+Y*.378+Z*.186
    for i in range(3):
        a=q+V((-.034,.0,.014))
        c=q+V((-.051+i*.041,.001,.098-i*.017))
        b.beam(a,c,.005,.004,'steel',0,Y)
    q=p+V((-.339,-.639,0))
    b.turn(q,Z,[(-.052,.177,'titanium'),(.063,.18,'ink'),(.107,.139,'sand'),(.226,.113,'granite'),
       (.247,.089,'chrome'),(.686,.064,'steel'),(.744,.079,'ink'),(.831,.06,'granite')],'alloy',16)
    b.box(q+Z*.867,(.534,.232,.182),'ivory',.036,.011)
    b.box(q+Z*.883+Y*.116,(.489,.142,.082),'indigo',.022,.005,FRONT)
    for s in SIDES:
        x=q+Z*.887+X*s*.142+Y*.157
        b.shaft(x-Y*.006,x+Y*.04,.069,'steel',12)
        b.shaft(x+Y*.039,x+Y*.047,.053,'optic',16)
    for i in range(3):
        arm=q+Z*(.349+.178*i)
        b.shaft(arm-X*(.168+.131*i),arm+X*(.168+.131*i),.016,'alloy',8)
    q2=p+V((.428,-.764,0))
    b.box(q2+Z*.117,(.579,.241,.337),'worn',.047,.009)
    vent(b,q2-Y*.129+Z*.128,INSIDE,.489,.234,4)
    b.box(q2+Z*.303,(.498,.219,.046),'ink',.017,.005)
    b.tag('uplink',q2+Z*.328,.343,.07)
    b.pipe([q2+X*.188,q2+X*.177-Y*.139-Z*.213,p+Y*(-1.099)+X*.627-Z*.207,
            p-Y*1.096+X*.577-Z*.753,p-Y*.88+X*.327-Z*.775],.033,'black',.061)
    for i in range(2):
        b.pipe([p-Y*.108+X*.309,p+V((.495,-.373-.045*i,.263)),q2+Z*(.116+i*.045)+Y*.073],.02,
               'sand' if i else 'black',.072,8)

def drill():
    b=Module('Bore',DRILL)
    p=DRILL
    b.turn(p,Z,[(-.065,.082,'loam'),(.045,.117,'silt'),(.084,.124,'steel'),
       (.143,.108,'loam'),(.169,.067,'steel'),(.895,.067,'loam'),(.982,.071,'burn'),
       (1.013,.104,'granite'),(1.137,.099,'steel'),(1.152,.071,'chrome'),(1.333,.071,'steel')],'alloy',20)
    # Full helicoid with a blunt, heat-darkened wear edge.
    buf=b.target()
    rings=[]
    for i in range(109):
        a=i/108*TAU*4.6
        n=X*cos(a)+Y*sin(a)
        center=p+Z*(.103+i/108*.834)
        rings.append(buf.add([center+n*r+Z*z for r,z in ((.061,-.014),(.166,-.008),(.166,.009),(.061,.023))]))
    for a,c in zip(rings,rings[1:]):
        for i,m in enumerate(('silt','alloy','loam','storm')):
            j=(i+1)%4
            buf.face((a+i,a+j,c+j,c+i),m,i!=1)
    buf.face(range(rings[0]+3,rings[0]-1,-1),'steel')
    buf.face(range(rings[-1],rings[-1]+4),'steel')
    for i in range(7):
        q=p+rad(i,7)*.133+Z*.045
        b.shaft(q-Z*.072,q+Z*.061,.024,'granite',7)
    for s in SIDES:
        q=p+X*s*.242-Y*.092
        b.turn(q,Z,[(.698,.072,'silt'),(.782,.077,'sand'),(.821,.047,'chrome'),
            (1.236,.047,'granite'),(1.345,.069,'seal'),(1.456,.067,'chrome'),
            (2.364,.061,'sand'),(2.451,.082,'steel'),(2.548,.084,'titanium')],'alloy',14)
        b.shaft(q-Y*.105+Z*.784,q-Y*.105+Z*2.457,.037,'ink',10)
        b.box(q+Z*1.334,(.188,.317,.23),'armor',.021,.008)
        b.shaft(q+Z*1.363,q+Z*1.464,.104,'alloy',12)
    b.box(p+Z*.78-Y*.201,(.623,.171,.129),'granite',.025,.006)
    b.box(p+Z*2.485-Y*.103,(.694,.381,.132),'steel',.057,.009)
    b.box(p+Z*2.583-Y*.103,(.512,.296,.095),'ink',.034,.007)
    b.tag('no_step',p+Z*2.632-Y*.103,.291,.07)
    head=p+Z*1.673
    b.turn(head,Z,[(-.413,.184,'steel'),(-.388,.212,'granite'),(-.332,.212,'seal'),
       (-.316,.195,'sand'),(-.257,.194,'ink'),(-.223,.177,'worn'),(.201,.178,'steel'),
       (.241,.193,'ink'),(.272,.194,'sand'),(.332,.173,'titanium'),(.364,.136,'steel'),
       (.386,.108,'granite')],'steel',20)
    for i in range(10):
        q=head+rad(i,10)*.15
        b.shaft(q-Z*.236,q+Z*.201,.042,'granite',10)
    b.box(head+Y*.19,(.378,.388,.103),'worn',.041,.007,FRONT)
    b.tag('drill',head+Y*.244+Z*.096,.288,.067,FRONT)
    b.tag('probe',head+Y*.244-Z*.028,.322,.083,FRONT)
    gauge(b,head+Y*.243-Z*.127,FRONT,.168,.024)
    for s in SIDES:
        c=p+X*.212-Y*.144+Z*(1.631+.437*s)
        end=pos(-.918,-.16+.476*s,.13+.197*s)
        b.beam(c,end,.169,.122,'steel',.011)
        b.shaft(c-Z*.108,c+Z*.108,.113,'ink',12)
        b.shaft(end-Z*.117,end+Z*.117,.121,'sand',12)
        rod(c,end,.097)
    for j in range(2):
        b.pipe([head+Z*.311+X*j*.061,head+V((-.074+j*.073,.103,.571)),
               p+V((-.174+j*.079,.021,2.357)),p+V((-.166+j*.079,-.311,2.178)),
               pos(-.861,-.49,.282-j*.061)],.028,'sand' if j else 'black',.121)
    q=p+X*.242-Y*.082+Z*.768
    b.pipe([q,q+Y*.129,p+X*.241+Z*.834+Y*.11,p+X*.152+Z*1.199+Y*.179,p+Z*1.306],.019,'black',.067)
    b.shaft(q,q+Y*.101,.037,'alloy',10)
    for s in SIDES:
        t=p+X*s*.245+Z*.772+Y*.015
        b.shaft(t-Y*.086,t,.054,'loam',10)
        b.bolt(t,Y,.021,'steel',True)
    for j in range(5):
        center=head-Y*.223+Z*(.294-j*.113)
        b.box(center,(.264,.049,.059),'titanium',.009,.002)
    for s in SIDES:
        t=p+X*(s*.242)-Y*.089+Z*2.472
        b.bolt(t+Z*.095,Z,.032,'ink',True)
        b.bolt(t+Y*.178,Y,.042,'alloy',True)
    rod(p,p+Z*2.589,.229)
    fix('Survey',b,head+Y*.244,Y,'core_spectra')

def console():
    p=FRONT_BAY
    b=recorder('hopper',p)
    for s in SIDES:
        low=p-X*s*.421-Z*.228-Y*.392
        high=p-X*s*.423+Z*.281-Y*.377
        top=pos(-.438*s,.864,.075)
        end=pos(-.441*s,.825,-.415)
        rail(b,low,end,.047,'ink')
        rail(b,high,top,.051,'steel')
        b.pipe([high+X*s*.038,p-X*s*.483-Y*.402+Z*.471,
            pos(-.477*s,1.112,.328),pos(-.319*s,.901,.432)],.024,'sand' if s<0 else 'seal',.098)
    # A bent-over radio staff snapped at the shear clamp.
    q=p+X*.475-Z*.216-Y*.246
    b.shaft(q-Z*.139,q+Z*.373,.049,'granite',12)
    b.bolt(q+Z*.386,Z,.036,'alloy',True)
    start=p-X*.489-Y*.187+Z*.241
    b.box(start,(.161,.151,.166),'titanium',.028,.008)
    b.shaft(start,start+X*.063+Z*.161,.066,'steel',12)
    beacon(start-X*.112+Z*.667,start,b,.092)

def build():
    b=hull_and_foil()
    deck(b)
    scarring(b)
    undercarriage()
    drill()
    console()

def proxy():
    b=Module('Profile')
    f=frame(LEAN@X,LEAN@Y)
    b.box(CENTER,(2.187,2.028,.849),'gilt',.487,0,f)
    for s in SIDES:
        b.box(pos(0,0,s*.482),(2.127,1.998,.191),'armor',.461,0,f)
        b.box(pos(.721*s,.0,.744),(.411,1.132,.291),'ink',.046,0,f)
    b.box(pos(0,.751,.776),(1.64,.476,.457),'ivory',.051,0,f)
    b.turn(CENTER,LEAN@Z,[(.559,.533,'tea'),(.762,.513,'steel'),(.906,.279,'granite')],'steel',12)
    b.shaft(pos(-.328,-.657,.563),pos(-.328,-.657,1.517),.063,'steel',8)
    b.box(pos(-.328,-.657,1.463),(.532,.237,.209),'worn',0,0,f)
    for s in SIDES:
        b.shaft(pos(.739*s,.711,.76),pos(.739*s,1.117,.76),.158,'ink',8)
        b.shaft(pos(.739*s,1.117,.76),pos(.739*s,1.16,.76),.103,'optic',8)
        b.shaft(pos(-.328-s*.285,-.657,1.267),pos(-.328+s*.285,-.657,1.267),.021,'alloy',6)
    b.shaft(pos(.0,.0,-.589),pos(.0,.0,-1.081),.258,'granite',12,.396)
    for s,t,p,top,damaged in feet():
        b.shaft(p,p+.178*Z,.306,'storm',10,.121)
        foot=p+Z*.121
        k=foot.lerp(top,.674)
        if damaged: k+=V((.036,.271,-.135))
        b.shaft(foot,k,.093,'worn',8)
        b.shaft(k,top,.12,'armor',8)
        b.shaft(k.lerp(top,.497),k.lerp(top,.691),.126,'sand',8)
        b.shaft(foot.lerp(k,.449),foot.lerp(k,.559),.099,'storm',8)
        if damaged: b.shaft(k+X*.082,k+X*.289-Z*.365,.056,'silt',6)
        b.shaft(foot.lerp(k,.683),pos(s*.618,t*.628,-.422),.049,'steel',6)
    b.shaft(DRILL,DRILL+Z*1.366,.117,'silt',8)
    b.box(DRILL+Z*1.69,(.495,.407,.787),'ink',.071)
    b.box(DRILL+Y*.174+Z*1.67,(.404,.118,.422),'worn')
    b.box(DRILL+Z*2.494,(.659,.364,.142),'steel',.034)
    for s in SIDES:
        p=DRILL+X*.232*s-Y*.081
        b.shaft(p+Z*.736,p+Z*2.478,.054,'alloy',6)
        b.shaft(p+Z*1.592,pos(-.839,.01,.213*s),.082,'armor',6)
        b.shaft(pos(.441*s,.737,-.157),FRONT_BAY+X*.393*s-Y*.137,.059,'steel',6)
    return proxy_bay(b)
