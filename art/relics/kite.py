"""R12 Kite. Split optical baseline, two independent dishes and archive trolley."""
from legacy import *

OFFSET=V((0.,-.83,0))
CART=V((.43,1.307,0))
FRONT_BAY=CART+V((0,.828,.973))
RADIO=OFFSET+Z*5.664
def hub(s):
    return OFFSET+V((s*2.916,.137*s,4.537 if s<0 else 3.674))

def mounts():
    for s in SIDES:
        for t in SIDES:
            yield V((s*.746,t*.683,0))+OFFSET
    for s in SIDES:
        for t in SIDES:
            yield V((s*3.649,t*1.244,0))+OFFSET

def stool():
    b=Module('GroundFrame')
    for j,p in enumerate(mounts()):
        x=1 if p.x>0 else -1
        y=1 if p.y>OFFSET.y else -1
        center=j<4
        base=touch('Pad'+str(j+1),p,.427)
        base.turn(p,Z,[(0,.173,'storm'),(.019,.217,'silt'),(.064,.212,'loam'),(.077,.181,'alloy'),
            (.082,.133,'steel'),(.136,.112,'granite'),(.153,.084,'sand'),(.185,.084,'seal'),
            (.206,.063,'alloy'),(.29,.058,'chrome'),(.35,.052,'steel')],'steel',12)
        for k in range(4):
            base.bolt(p+rad(k,4)*.154+Z*.081,Z,.017,'titanium')
        a=p+Z*.212
        b.shaft(a+Z*.011,a+Z*.179,.079,'granite',12)
        b.shaft(a+Z*.083,a+Z*.134,.081,'sand',12)
        b.bolt(a+Z*.185,Z,.044,'steel',True)
        hull(p+Z*.132,(.328,.328,.262))
        t=OFFSET+V((.484*x,.421*y,.579)) if center else hub(x)+V((.128*x,.137*y,-hub(x).z+.947))
        b.beam(a+Z*.113,t,.108,.126,'armor',.007)
        b.shaft(t-X*.119,t+X*.119,.09,'alloy',12)
        b.bolt(t+X*x*.12,X*x,.041,'titanium',True)
        rod(a,t,.067)
        if not center:
            high=t+Z*.509
            rail(b,a+Z*.159,high,.059,'worn','sand')
            b.shaft(t,high,.068,'titanium',12)
            b.shaft(high-X*.098,high+X*.098,.094,'granite',12)
            b.bolt(high+X*x*.099,X*x,.031,'alloy',True)
            rod(a,high,.066)
        else:
            u=OFFSET+V((.396*x,.362*y,1.292))
            rail(b,a+Z*.137,u,.064,'worn','sand')
            rod(a,u,.074)
    return b

def mast(b):
    p=OFFSET
    hull(p+Z*.891,(1.132,1.075,.91))
    b.box(p+Z*.553,(1.229,1.141,.226),'ink',.181,.017)
    b.box(p+Z*.898,(1.094,1.049,.587),'granite',.136,.015)
    b.box(p+Z*1.251,(1.197,1.128,.188),'silt',.123,.011)
    b.box(p+Z*1.343,(1.152,1.07,.107),'indigo',.171,.008)
    for s in SIDES:
        c=p+Y*s*.554+Z*.88
        f=facing(s)
        b.box(c,(.848,.46,.112),'bluesteel',.048,.009,f)
        b.tag('R12w',c+Y*s*.059+Z*.046,.456,.189,f)
        b.tag('survey',c+Y*s*.059-Z*.108,.441,.049,f)
        ringposts(b,c+Y*s*.06,f,.719,.294,.019,True)
        c=p+X*.544*s+Z*.856
        vent(b,c,side(s),.721,.433,7)
    # Tapering four-rail open survey mast with alternating tension diagonals.
    levels=[(1.387,.379),(1.98,.342),(2.613,.29),(3.189,.259),(3.776,.226),
            (4.369,.201),(4.919,.153),(5.241,.149)]
    for k,((z,r),(z2,r2)) in enumerate(zip(levels,levels[1:])):
        for i in range(4):
            a=rad(i,4,pi/4)
            c=rad(i+1,4,pi/4)
            q0=p+a*r+Z*z
            q1=p+a*r2+Z*z2
            q2=p+c*r+Z*z
            q3=p+c*r2+Z*z2
            b.shaft(q0,q1,.044 if k<4 else .034,'alloy',10)
            b.shaft(q0,q2,.03,'titanium',8)
            b.shaft(q2,q1,.015 if k<5 else .012,'granite',8)
            if k<6: b.shaft(q0,q3,.014,'worn',8)
            b.shaft(q0-Z*.019,q0+Z*.071,.058 if k<4 else .047,
                    'sand' if k in (1,5) else 'steel',10)
        if k<5:
            zc=.5*(z+z2)
            b.shaft(p+Z*z,p+Z*z2,.073,'seal',12)
            b.shaft(p+Z*zc,p+Z*(zc+.091),.083,'steel',12)
    for i in range(4):
        e=rad(i,4,pi/4)
        b.shaft(p+Z*1.37+e*.411,p+Z*1.51+e*.069,.057,'alloy',10)
    b.turn(p,Z,[(5.204,.232,'granite'),(5.284,.217,'sand'),(5.336,.208,'black'),
         (5.368,.161,'titanium'),(5.43,.164,'alloy'),(5.492,.103,'seal')],'steel',18)
    for s in SIDES:
        b.pipe([p+X*s*.429+Z*1.382,p+X*s*.429+Z*1.64,p+X*s*.258+Z*1.803,
           p+X*s*.127+Y*.087+Z*5.093,p+Z*5.291],.022,'sand' if s>0 else 'indigo',.086,8)
    for j in range(3):
        q=p+Z*(4.607+.171*j)
        r=.574-.109*j
        n=(X+.441*Y).normalized()
        b.shaft(q+n*r,q-n*r,.016,'alloy',8)
        b.shaft(q-Y*r,q+Y*r,.017,'steel',8)
        for s in SIDES: b.shaft(q+n*s*(r-.041),q+n*s*(r+.069),.024,'sand',8)
    beacon(RADIO,p+Z*5.391,b,.113)
    fix('Survey',b,p+Z*5.377,Y,'baseline_delay')
    # Long foreground pennant breaks the open lattice at head height.
    q=p+Y*.312+Z*2.394
    b.box(q,(.819,.488,.146),'worn',.046,.009,FRONT)
    b.tag('wing',q+Y*.075,.33,.329,FRONT)
    ringposts(b,q+Y*.076,FRONT,.693,.349,.018)
    rod(p+Z*1.363,p+Z*5.722,.233)

def span(b,s):
    a=OFFSET+X*s*.472+Z*1.119
    c=hub(s)
    z=V((c.x,c.y,1.144))
    bars=[]
    for i in range(6):
        q=a.lerp(z,i/5)
        b.bezel(q,.513,.448,.071,.058,.063,
                 'sand' if i in (1,5) else 'steel',side(s),.004)
        bars.append(q)
    for row in SIDES:
        for col in SIDES:
            h=Y*row*.208+Z*col*.18
            b.shaft(a+h,z+h,.036,'steel',8)
        for j,(u,v) in enumerate(zip(bars,bars[1:])):
            q0=u+Y*row*.218+Z*.181
            q1=v+Y*row*.218-Z*.181
            b.shaft(q0,q1,.018,'worn',8)
            b.shaft(q0-Z*.362,q1+Z*.362,.013,'granite',8)
    payload=a.lerp(z,.446)+Y*.226
    b.box(payload,(.814,.286,.088),'granite',.033,.006,FRONT)
    b.box(payload+Y*.037,(.769,.247,.049),'worn',.018,.004,FRONT)
    b.tag('line',payload+Y*.064,.552,.116,FRONT)
    ringposts(b,payload+Y*.063,FRONT,.668,.14,.016)
    for j in range(2):
        b.pipe([a-Z*.146+Y*(.083*j),a-X*s*.068-Z*.503+Y*(.091*j),a.lerp(z,.371)-Z*.566+Y*.131*j,
            a.lerp(z,.737)-Z*(.493+.046*j),z-X*.157*s-Z*.301,z+Z*.191],
            .025,'sand' if j else 'black',.208,8)
    rod(a,z,.227)
    b.turn(z,Z,[(-.478,.168,'steel'),(-.366,.229,'indigo'),(-.296,.249,'silt'),(-.267,.224,'steel'),
        (.24,.224,'ink'),(.289,.248,'sand'),(.391,.232,'granite'),(.421,.177,'steel')],'steel',16)
    start=z+Z*.406
    yoke=c-Z*1.344
    reach=(yoke-start).length
    b.turn(start,Z,[(0,.162,'armor'),(.074,.168,'ink'),(.107,.159,'worn'),
        (.57*reach,.131,'sand'),(.63*reach,.134,'granite'),(.69*reach,.139,'alloy'),
        (.742*reach,.114,'chrome'),(.863*reach,.107,'seal'),(.916*reach,.147,'steel'),(reach,.164,'titanium')],'steel',16)
    for j in SIDES:
        b.shaft(start+Y*j*.171,yoke+Y*j*.171,.023,'alloy',8)
    b.shaft(yoke-Z*.059,yoke+Z*.109,.248,'ink',18)
    b.shaft(yoke+Z*.014,yoke+Z*.064,.253,'sand',18)
    b.box(yoke+Z*.091,(2.438,.265,.148),'granite',.061,.015)
    for j in SIDES:
        arm=c+X*j*1.223
        low=arm-Z*1.254
        b.beam(yoke+X*j*.311-Z*.058,low+Z*.196,.094,.163,'steel',.009,Y)
        b.beam(low,arm,.099,.191,'alloy',.009,Y)
        b.beam(low-Y*.057,arm-Y*.123,.05,.08,'sand',.005,X)
        b.shaft(low+Z*.207,low+Z*.328,.123,'titanium',12)
        b.box(low+Z*.119,(.194,.248,.329),'steel',.018,.007)
        b.bolt(low+Y*.13+Z*.179,Y,.031,'alloy',True)
    # Two sealed trim motors and a cable tray reach the support trunnions.
    q=yoke+Z*.012-Y*.176+X*s*.677
    b.box(q,(.493,.262,.291),'bluesteel',.027,.007)
    b.box(q-Y*.137,(.457,.146,.044),'silt',.025,.006,INSIDE)
    b.tag('feed',q-Y*.164,.291,.074,INSIDE)
    b.pipe([q-X*s*.166,yoke-Y*.321+X*s*.129,yoke-Y*.266-Z*.211,
           start-Y*.216+Z*.091,z-Y*.158],.019,'black',.072)
    for j in SIDES:
        low=c+X*j*1.223-Z*1.254
        arm=c+X*j*1.223
        b.pipe([yoke-Y*.15,low-Y*.151,low-Y*.194+Z*.154,
                arm-Y*.173-Z*.076,arm-Y*.113],.014,'granite',.079,8)
        for t in (.31,.67,.84):
            e=low.lerp(arm,t)
            b.box(e,(.12,.291,.043),'titanium',.014,.003)
            b.bolt(e+Y*.149,Y,.014,'alloy')
    rod(z,yoke,.183)
    hull(yoke+Z*.091,(2.485,.284,.204))
    hull(c,(2.021,1.011,1.609))
    for t in SIDES: rod(c+X*t*1.223,c+X*t*1.223-Z*1.251,.085)

def bearings():
    b=Module('Bearings')
    for s in SIDES:
        p=hub(s)
        for j in SIDES:
            q=p+X*j*1.225
            b.turn(q,X*j,[(-.107,.089,'steel'),(-.091,.117,'seal'),(-.073,.142,'titanium'),
              (.068,.144,'sand'),(.107,.134,'ink'),(.118,.122,'granite'),(.153,.084,'steel')],'alloy',14)
            ringbolt(b,q+X*j*.111,X*j,.108,6,.012,'steel')
            b.bolt(q+X*j*.16,X*j,.04,'alloy',True)

def dish(s,b=None):
    """A shallow spun reflector on a rotating cruciform. No texture impostors."""
    p=hub(s)
    far=bool(b)
    if not far:
        b=rotor('DishWest' if s<0 else 'DishEast',p,'X',28 if s<0 else -24,
                'Independent elevation frame. Neutral before scan, follow the local delay solution afterward.')
    a=radians(21.5 if s<0 else 51.2)
    n=Y*cos(a)+Z*sin(a)
    up=Z*cos(a)-Y*sin(a)
    u=-X
    scale=1.071
    sectors=16 if not far else 12
    seg=3 if not far else 2
    steps=6 if not far else 3
    center=p-n*.229
    def radial(k):
        return u*cos(k*TAU/sectors)+up*sin(k*TAU/sectors)
    def point(k,t,front=0):
        return center+radial(k)*(t*scale)+n*(.317*t*t+front)
    for j in range(sectors):
        buf=b.target()
        points=[]
        uv=[]
        for layer in (0,-.041):
            for k in range(steps+1):
                r=.121+.879*k/steps
                for l in range(seg+1):
                    sector=j+l/seg
                    q=point(sector,r,layer)
                    points.append(q)
                    uv.append(((q-center).dot(u),(q-center).dot(up)))
        base=buf.add(points)
        delta=(seg+1)*(steps+1)
        for k in range(steps):
            for l in range(seg):
                i=k*(seg+1)+l
                idx=[i,i+seg+1,i+seg+2,i+1]
                paint='ivory' if (j+s)%4 else 'bone'
                if (s>0 and j in (9,10) and k>2): paint='worn'
                buf.face([base+x for x in idx],paint,True,[uv[x] for x in idx])
                buf.face([base+x+delta for x in reversed(idx)],'silt' if j%3 else 'granite',True,
                     [uv[x+delta] for x in reversed(idx)])
        for k in range(seg):
            i=base+steps*(seg+1)+k
            buf.face([i,i+delta,i+delta+1,i+1],'sand' if (j+s)%4==1 else 'titanium',True)
            i=base+k
            buf.face([i+1,i+delta+1,i+delta,i],'steel',True)
        if not far:
            for i in range(steps):
                q0=.121+.879*i/steps
                q1=.121+.879*(i+1)/steps
                b.shaft(point(j,q0,-.047),point(j,q1,-.047),.023,'alloy',6)
                b.shaft(point(j,q0,.002),point(j,q1,.002),.005,'steel',5)
            b.shaft(point(j,.227,-.104),point(j,.672,-.071),.018,'granite',6)
            for i in range(seg):
                q0=point(j+i/seg,.998)
                q1=point(j+(i+1)/seg,.998)
                b.shaft(q0,q1,.026,'sand' if (j+s)%4==1 else 'titanium',8)
            b.bolt(point(j,.971,.006),n,.016,'granite')
            for k in range(3):
                b.shaft(point(j+k/3,.672,-.064),point(j+(k+1)/3,.672,-.064),.016,'steel',6)
    if not far:
        b.turn(center,n,[(-.349,.124,'seal'),(-.304,.202,'titanium'),(-.217,.264,'granite'),
            (-.107,.249,'steel'),(-.083,.192,'sand'),(-.031,.192,'alloy'),
            (.011,.22,'indigo'),(.038,.209,'worn'),(.062,.158,'black'),(.083,.109,'glass')],'steel',24)
        ringbolt(b,center+n*.041,n,.178,10,.012,'alloy')
        p2=center-n*.303
        b.shaft(p2-X*.194,p2+X*.194,.109,'titanium',12)
        b.box(p2-n*.113,(.471,.273,.149),'indigo',.032,.009,frame(X,up))
        b.tag('feed',p2-n*.191,.336,.084,frame(X,up))
    else:
        b.shaft(center-n*.243,center+n*.061,.201,'granite',10)
    focus=center+n*.916
    for j in range(3):
        t=(j/3+.061)*sectors
        q0=point(t,.819,.003)
        q1=focus+radial(t)*.077
        b.shaft(q0,q1,.021 if not far else .029,'granite',8)
        if not far:
            b.shaft(q0-n*.026,q0+n*.031,.058,'steel',12)
            b.bolt(q0+n*.031,n,.022,'titanium',True)
            b.shaft(q0.lerp(q1,.791),q0.lerp(q1,.851),.025,'sand',8)
    if not far:
        q0=point(.061*sectors,.819,.011)
        tip=focus+radial(.061*sectors)*.093
        b.pipe([q0,q0.lerp(tip,.211)+up*.035,q0.lerp(tip,.765)+up*.027,tip],.011,'sand',.042,7)
        for t in SIDES:
            q=p+X*t*1.034
            b.pipe([center-n*.32+X*t*.111,center-n*.277+X*t*.411,
                   center-n*.127+X*t*.839,q-n*.051,q],.021,'sand' if t>0 else 'black',.091,8)
        b.turn(focus,n,[(-.162,.098,'steel'),(-.097,.092,'sand'),(-.022,.117,'seal'),
                (.0,.116,'granite'),(.083,.104,'alloy'),(.121,.082,'ink'),(.153,.049,'seal')],'steel',14)
        for i in range(5):
            q=focus-n*(.052+.019*i)
            b.shaft(q,q+n*.006,.114,'alloy',16)
    else:
        b.shaft(focus-n*.144,focus+n*.137,.113,'sand',8)
    for t in SIDES:
        a=p+X*t*1.091
        b.shaft(a-X*t*.136,a+X*t*.067,.063,'alloy',10)
        b.shaft(a-X*t*.083,a+X*t*.014,.096,'indigo',10)
        if not far:
            b.beam(a,center+X*t*.357-n*.102,.074,.096,'steel',.007,up)
            b.beam(a,point(0 if t<0 else sectors*.5,.677,-.06),.073,.109,'granite',.006,up)
            b.shaft(a-X*t*.036,a-X*t*.014,.108,'sand',14)
    return b

def truck():
    p=CART
    b=Module('SampleTruck',p)
    q=p+Z*.461
    hull(p+Z*.884,(1.229,1.214,1.238))
    hull(p+Z*1.571+Y*.272,(1.159,.654,.288))
    b.box(q,(1.313,1.42,.198),'granite',.106,.015)
    b.box(q+Z*.088,(1.412,1.463,.129),'silt',.107,.011)
    b.box(q+Z*.157,(1.36,1.376,.071),'sand',.083,.006)
    b.box(q+Z*.21,(1.244,1.321,.102),'indigo',.088,.008)
    b.box(p-Y*.22+Z*.984,(1.217,.891,.724),'bluesteel',.086,.016)
    b.box(p-Y*.241+Z*1.338,(1.243,.923,.103),'worn',.081,.009)
    for s in SIDES:
        u=p+X*s*.598-Y*.189+Z*1.002
        b.box(u,(.681,.514,.089),'silt',.066,.009,side(s))
        b.box(u+X*s*.051,(.633,.471,.051),'worn',.047,.006,side(s))
        b.tag('R12',u+X*s*.08+Z*.058,.386,.183,side(s))
        b.tag('R12sub',u+X*s*.08-Z*.123,.427,.044,side(s))
        ringposts(b,u+X*s*.08,side(s),.529,.351,.017,True)
        for t in SIDES:
            ground=p+X*s*.591+Y*t*.443
            o=touch('Rim'+('North' if t<0 else 'South')+('Left' if s<0 else 'Right'),ground,.514)
            axle=ground+Z*.257
            hull(axle,(.189,.421,.446))
            o.turn(axle,X*s,[(-.096,.205,'storm'),(-.081,.243,'silt'),(-.054,.257,'loam'),(.055,.257,'storm'),
                (.083,.242,'silt'),(.092,.203,'steel'),(.092,.176,'seal'),(.069,.157,'granite'),
                (.079,.077,'sand'),(.109,.066,'titanium'),(.136,.046,'alloy')],'titanium',24)
            for i in range(12):
                r=Z*cos(i*TAU/12)+Y*sin(i*TAU/12)
                o.beam(axle+X*s*.079+r*.083,axle+X*s*.079+r*.173,.023,.026,'alloy',.003,X)
                q0=axle+r*.249
                o.shaft(q0-X*.068,q0+X*.068,.008,'silt',6)
            o.bolt(axle+X*s*.136,X*s,.027,'steel',True)
            b.shaft(axle,axle-X*s*.357,.058,'ink',10)
            rail(b,axle-X*s*.193,axle-X*s*.193-Y*t*.223+Z*.206,.042,'worn')
            b.box(axle-X*s*.216+Z*.074,(.165,.239,.201),'armor',.034,.004)
    q=p+Z*1.576+Y*.41
    b.box(q-Z*.183,(1.164,.339,.174),'silt',.031,.009)
    for s in SIDES:
        b.shaft(q+X*.527*s-Z*.339,q+X*.527*s+Z*.091,.062,'steel',10)
    b.box(q,(1.248,.327,.459),'ink',.047,.014,FRONT)
    b.box(q+Y*.212,(1.153,.296,.131),'ivory',.032,.007,FRONT)
    b.tag('KITE',q+Y*.281+Z*.031,.511,.142,FRONT)
    b.tag('surveyb',q+Y*.281-Z*.081,.491,.044,FRONT)
    b.tag('wing',q+Y*.281+X*.428,.19,.19,FRONT)
    b.box(q+Y*.281-X*.426,(.17,.224,.024),'indigo',.012,.004,FRONT)
    for i in range(4):
        b.box(q+Y*.298-X*.424+Z*(i-1.5)*.046,(.132,.018,.012),'pilot' if i<2 else 'steel',.004,.002,FRONT)
    b.box(q+Z*.189,(1.351,.512,.057),'titanium',.028,.006)
    q=p-Y*.322+Z*1.494
    b.box(q,(.899,.449,.267),'armor',.039,.012)
    b.box(q+Z*.139,(.861,.413,.084),'worn',.042,.007)
    b.tag('radio',q+Z*.184,.551,.111,frame(-X,-Y))
    for s in SIDES:
        k=p+X*s*.571+Y*.466+Z*.919
        b.shaft(k-Z*.298,k+Z*.518,.068,'titanium',12)
        b.shaft(k-Z*.119,k+Z*.322,.071,'sand',12)
        b.pipe([k-Z*.163,k+Y*.181-Z*.163,k+Y*.181+Z*.232,
           k+Z*.232],.021,'granite',.04,8)
        k=p+X*s*.463-Y*.55+Z*.97
        b.pipe([k,k-Y*.226,k-Y*.136+Z*.632,k+Z*.831,k+Z*.831+Y*.327,k+Z*.579+Y*.478],.022,'steel',.061)
        b.pipe([k-Z*.044,k-Y*.269-Z*.043,k-Y*.432-Z*.412,
                k+X*.071*s-Y*.642-Z*.547,OFFSET+X*.536*s+Y*.744+Z*.613,
                OFFSET+X*.523*s+Y*.453+Z*.959,OFFSET+X*.343*s+Y*.094+Z*1.009],
            .031,'sand' if s<0 else 'indigo',.165,10)
        b.pipe([p+X*s*.261-Y*.497+Z*1.445,p+X*s*.261-Y*.597+Z*1.286,
                p+X*s*.247-Y*.742+Z*1.286,p+X*s*.247-Y*.621+Z*1.051],.039,'seal',.053)
    b.box(p-Y*.666+Z*1.011,(.814,.518,.131),'silt',.048,.008,INSIDE)
    vent(b,p-Y*.754+Z*1.013,INSIDE,.743,.423,6)
    q=p-Y*.552+Z*.531
    b.beam(q,OFFSET+Y*.408+Z*.641,.129,.089,'steel',.008)
    b.shaft(q-X*.176,q+X*.176,.101,'granite',12)
    for s in SIDES: b.bolt(q+X*s*.176,X*s,.038,'alloy',True)
    return b

def build():
    recorder('array',FRONT_BAY)
    truck()
    b=stool()
    mast(b)
    for s in SIDES:
        span(b,s)
        dish(s)
    bearings()

def proxy():
    b=Module('Profile')
    p=OFFSET
    for c in mounts():
        s=1 if c.x>0 else -1
        t=1 if c.y>p.y else -1
        mid=abs(c.x)<1.
        b.shaft(c,c+Z*.223,.203,'silt',8,.069)
        q=hub(s)
        end=p+Z*.872 if mid else V((q.x,q.y,1.203))
        b.shaft(c+Z*.171,end,.077,'alloy',6)
        if not mid: b.shaft(c+Z*.142,end+Z*.218,.041,'steel',6)
    b.box(p+Z*.96,(1.109,1.052,.904),'granite',.088)
    b.box(p+Z*1.265,(1.143,1.071,.157),'silt',.11)
    for i in range(4):
        a=rad(i,4,pi/4)
        a2=rad(i+1,4,pi/4)
        b.shaft(p+a*.363+Z*1.287,p+a*.153+Z*5.273,.049,'alloy',6)
        for j in range(5):
            b.shaft(p+a*(.354-.041*j)+Z*(1.41+j*.777),
                p+a2*(.346-.041*j)+Z*(2.196+j*.777),.022,'steel',6)
    for i in range(3):
        u=p+Z*(4.51+i*.192)
        b.shaft(u-X*.512,u+X*.512,.022,'alloy',6)
    b.shaft(p+Z*5.189,p+Z*5.456,.186,'sand',8)
    b.box(p+Y*.327+Z*2.391,(.806,.138,.461),'worn')
    for s in SIDES:
        c=hub(s)
        a=V((c.x,c.y,1.134))
        b.shaft(a-Z*.417,a+Z*.348,.239,'steel',10)
        b.shaft(a,c-Z*1.296,.143,'worn',8)
        for t in SIDES:
            end=c+X*t*1.223
            b.shaft(end-Y*.018-Z*1.26,end,.08,'alloy',6)
            b.shaft(end-X*.127,end+X*.126,.136,'steel',8)
            b.shaft(p+Y*.131+Z*(1.111+t*.184),a+Y*.131+Z*t*.184,.062,'steel',6)
        b.box(c-Z*1.251,(2.471,.273,.128),'granite')
        for k in range(5):
            b.shaft(a.lerp(p+Z*1.102,k/5)-Z*.191,a.lerp(p+Z*1.102,(k+1)/5)+Z*.191,.03,'worn',6)
        b.pipe([p+Z*.957,a.lerp(p+Z*1.124,.5)-Z*.562,a-Z*.197],.025,'sand',.26,6)
        dish(s,b)
    b.box(CART+Z*.987,(1.229,1.279,1.187),'bluesteel',.081)
    b.box(CART+Z*.534,(1.381,1.444,.231),'silt')
    b.box(CART+Z*1.604+Y*.424,(1.227,.523,.319),'ivory',.049)
    for s in SIDES:
        for t in SIDES:
            a=CART+X*s*.591+Y*t*.443+Z*.257
            b.shaft(a-X*.102,a+X*.102,.257,'storm',12)
    return proxy_bay(b,RADIO-Z*.318)
