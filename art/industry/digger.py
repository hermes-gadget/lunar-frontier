"""M01 surface miner. A continuous flight, open scoop wheel and metered hopper."""
from math import pi,tau,cos,sin
from random import Random
import fabricate as fab
from fabricate import TOP,X,Y,Z,V,Basis,wall,part,rod,bar,hose,flex,sheet,connect
from hatches import pipe_union,crest
from common import moving,marker,vent,status,panel_name,beacon,fence,machine_base
from cargo import nugget

DRILL_X=-1.098
DRILL_Y=1.842
WHEEL_X=.746
WHEEL_Y=1.802
WHEEL_Z=.900


def flight(g,z0,radius,pitch,revolutions):
    """The inner weld, cutting edge and both ground faces form a closed solid."""
    rows=[]
    count=round(revolutions*44)
    for j in range(count+1):
        t=tau*revolutions*j/count
        h=z0+pitch*t/tau
        edge=radius*(.78+.22*min(j/16,1))
        stations=[(.113,.027),(edge-.049,.013),(edge,-.008),
                  (edge,-.034),(edge-.034,-.052),(.113,-.017)]
        rows.append([g.p(cos(t)*r,sin(t)*r,h+y) for r,y in stations])
    loops=[]
    for points in rows:
        loops.append(fab.ACTIVE.loop(points))
    # An outward sweep along the helix. Use a separate face for the polished edge.
    for p,q in zip(loops,loops[1:]):
        for i,m in enumerate(['titanium','iron','bright','bright','iron','slate']):
            j=(i+1)%6
            fab.ACTIVE.face((p[i],p[j],q[j],q[i]),m,i in (0,1,3,4))
    fab.ACTIVE.face(loops[0][::-1],'iron')
    fab.ACTIVE.face(loops[-1],'iron')


def auger():
    x,y=DRILL_X,DRILL_Y
    g=TOP.at(x,y)
    moving('Auger',(x,y,0),'Local Y rotary drive. Nominal angular speed 1.85 radians per second.')
    g.radial((0,0,0),[(.068,-.067),(.108,.047),(.136,.126),(.145,.184),(.118,.236),
                       (.118,2.989),(.149,3.044),(.149,3.21)],'iron',28)
    for i in range(3):
        q=g.at(0,0,0,tau*i/3)
        bar(q.p(.04,0,-.029),q.p(.179,.044,.156),.063,.094,'titanium',.014,.004)
        rod(q.p(.173,.04,-.024),q.p(.151,.04,.146),.049,'bright',10)
    flight(g,.109,.392,.423,6.732)
    g.disc((0,0,3.012),.19,.12,'graphite',12)
    g.disc((0,0,3.07),.223,.074,'bay',16)
    part('DiggerHeadstock')
    # Vertical guide rails rise out of the front truss and brace the rotating tool.
    TOP.plate((x,1.151,.741),(1.341,.647,.147),'iron',.072,.014)
    TOP.plate((x,1.147,2.113),(1.173,.431,2.708),'blue',.067,.013)
    for s in (-1,1):
        u=x+.531*s
        rod((u,1.314,.73),(u,1.314,3.848),.097,'titanium',20)
        rod((u,1.314,1.091),(u,1.314,3.499),.077,'bright',20)
        for height in [.919,1.621,2.389,3.187,3.678]:
            TOP.plate((u,1.241,height),(.291,.314,.14),'graphite',.036,.008)
            TOP.plate((u,1.389,height),(.198,.104,.125),'linen',.017,.005)
            f=wall('y',1,1.443)
            f.stud(-u,height,.002,.027,hero=True)
        bar((u,1.182,2.428),(u,1.964,3.143),.115,.106,'iron',.018,.005)
    # Dust capture funnel and pressure hoses are stationary.
    g.radial((0,0,0),[(.182,3.143),(.314,3.19),(.372,3.262),(.372,3.344),
                      (.284,3.423),(.269,3.53)],'graphite',26)
    g.disc((0,0,3.291),.391,.086,'orange',28)
    TOP.plate((x,1.491,3.501),(1.258,1.392,.297),'linen',.084,.017,5)
    TOP.plate((x,1.486,3.667),(1.224,1.367,.112),'blue',.071,.012)
    g.radial((0,0,0),[(.295,3.681),(.351,3.726),(.361,4.193),(.322,4.256),
                      (.249,4.296),(.211,4.313)],'bay',28)
    for j in range(14):
        a=g.at(0,0,0,j*tau/14)
        a.plate((.362,0,3.974),(.061,.049,.359),'brick',.015,.004,2)
    g.disc((0,0,4.255),.343,.069,'graphite',24)
    g.disc((0,0,4.315),.236,.087,'titanium',18)
    g.rim((0,0,4.366),.174,.123,.059,'blue',22)
    for i in (-1,1):
        p=x+.119*i
        flex([(p,y,4.348),(p,y-.043,4.509),(p,1.413,4.603),(p,1.039,4.523),
              (p,.876,4.149),(p,.676,4.055)],.04,'rubber' if i==1 else 'copper',12)
    f=wall('y',1,2.185)
    f.plate((-x,3.5,.027),(.722,.208,.042),'graphite',.027,.004)
    f.label('AUGER',-x,3.508,.051,.091,'white',gap=.38)
    status(f,-x,3.665,.013,'Digger',.604)
    part('DiggerHeadstock')
    f=wall('y',1,1.399)
    for i in range(16):
        f.plate((-x,1.24+i*.118,.024),(.762,.052,.137),'slate',.013,.004,1)
    # A partial debris shield follows the rear 140 degrees of the flight.
    for s in [-1,1]:
        p=V((x+s*.454,1.616,0))
        rod(p+Z*.43,p+Z*2.845,.032,'orange',12)
        for h in [.659,2.723]:
            rod(p+Z*h,(x+s*.563,1.34,h),.031,'titanium',12)
    marker('DrillContact',(x,y,.018))


def scoop(g):
    """Individual bucket of rolled plate. A folded rear wall carries the chips."""
    # Local x runs radially outwards, local y along the rotation.
    profile=[(.631,-.102),(.676,-.177),(.79,-.161),(.914,-.057),
             (.934,.069),(.878,.144),(.846,.067),(.749,.018)]
    inner=[(.651,-.098),(.689,-.147),(.773,-.137),(.886,-.043),
           (.901,.063),(.878,.097),(.865,.042),(.755,-.002)]
    for z in [-.187,.187]:
        g.patch(profile,z,.044,'bay')
        g.patch(inner,z+.024,.007,'brick')
        for x,y in [(.727,-.093),(.861,-.061)]:
            if z>0:
                g.stud(x,y,.218,.019,hero=True)
    for i in range(5):
        x1,y1=profile[i]
        x2,y2=profile[i+1]
        a=V((x1,y1))
        b=V((x2,y2))
        d=(b-a).normalized()
        f=Basis(g.p((x1+x2)*.5,(y1+y2)*.5,0),g.u*d.x+g.v*d.y,g.n)
        f.plate((0,0,0),((b-a).length+.012,.402,.027),'titanium',.006,.002,1)
    for k in (-1,0,1):
        h=g.at(.885,.139,k*.132,-.175)
        h.plate((0,0,0),(.078,.119,.074),'bright',.012,.003,1)
        h.plate((0,.043,0),(.069,.049,.082),'iron',.01,.003,1)


def cutter():
    x,y,z=WHEEL_X,WHEEL_Y,WHEEL_Z
    q=wall('y',1,y,-x,z)
    moving('CutterWheel',q.o,'Local Z sweep, starting at 0.89 radians per second. One rigid impeller.')
    q.disc((0,0,-.071),.228,.41,'graphite',26)
    q.disc((0,0,.141),.276,.099,'iron',26)
    q.disc((0,0,.211),.197,.069,'bay',20)
    q.disc((0,0,.267),.11,.081,'titanium',12)
    q.rim((0,0,.295),.094,.066,.051,'graphite',18)
    for side in [-1,1]:
        q.rim((0,0,side*.129),.705,.598,.073,'graphite',44,.009)
        q.rim((0,0,side*.156),.664,.617,.049,'titanium',44,.006)
    for i in range(8):
        g=q.at(0,0,0,i*tau/8)
        for j in [-1,1]:
            g.plate((.382,0,j*.122),(.537,.087,.077),'slate',.017,.007,2)
            g.plate((.359,0,j*.157),(.309,.029,.017),'bright',.009,.002,1)
        g.stud(.229,0,.198,.027,hero=True)
        g.disc((.608,0,.159),.066,.072,'iron',12)
        g.stud(.605,0,.201,.028,hero=True)
        scoop(g)
    part('DiggerCrusher')
    # The rotor bearings return to a reinforced front bulkhead.
    TOP.plate((x,1.083,1.531),(1.921,.624,1.977),'graphite',.093,.021,5)
    TOP.plate((x,1.386,1.49),(1.714,.143,1.632),'slate',.091,.015,4)
    q.disc((0,0,-.339),.367,.184,'iron',27)
    q.rim((0,0,-.268),.321,.251,.056,'bright',24)
    q.disc((0,0,-.195),.193,.19,'blue',22)
    # Curved guard with a replaceable inner wear liner.
    for r,mat in [(1.058,'blue'),(1.119,'bay')]:
        data=[]
        for depth in [-.461,.247]:
            data.append([q.p(r*cos(.226+2.689*i/30),r*sin(.226+2.689*i/30),depth)
                         for i in range(31)])
        sheet(data,mat,flip=r<1.1)
    for v in [-.461,.247]:
        rows=[[q.p(r*cos(.226+2.689*i/30),r*sin(.226+2.689*i/30),v)
               for i in range(31)] for r in [1.058,1.119]]
        sheet(rows,'shadow',v>0)
    for i in range(7):
        f=q.at(0,0,.25,.286+2.573*i/6)
        f.stud(1.089,0,0,.019,hero=True)
        f.plate((1.109,0,-.35),(.059,.081,.674),'graphite',.018,.005)
    f=wall('y',1,2.109)
    f.plate((-x,2.271,0),(1.507,.335,.232),'blue',.066,.013)
    f.plate((-x,2.293,.126),(1.229,.159,.044),'shell',.032,.006)
    f.label('ROTARY CUTTER',-x,2.293,.151,.062,'ink',gap=.364,weight=.152)
    f.stripes(-x,2.149,.119,.94,.051,'orange',19)
    f.studs(-x,2.273,.119,1.369,.197,.016,hero=True)
    TOP.plate((x,1.628,2.382),(1.663,1.103,.187),'iron',.053,.012)
    marker('CutterContact',(x,y,.024))


def bin_wall(a,b,c,d,normal,mat):
    """Cut plate for a tapered face, preserving the non-rectangular outline."""
    o=V(a)
    edge=(V(b)-o).normalized()
    f=Basis(o,edge,V(normal).cross(edge))
    outline=[((V(p)-o).dot(f.u),(V(p)-o).dot(f.v)) for p in (a,b,c,d)]
    f.patch(outline,0,.073,mat)


def hopper():
    part('DiggerHopper')
    # The cross-section expands from the shut-off gates to a rim above the wheel.
    x=.534
    floor=2.731
    top=3.764
    lower=[(x+u*.468,v*.412,floor) for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    upper=[(x+u*1.364,v*1.078,top) for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    for j in range(4):
        k=(j+1)%4
        a,b,c,d=map(V,[lower[j],lower[k],upper[k],upper[j]])
        n=(b-a).cross(d-a).normalized()
        if j==2:
            # A cut-down front wall reveals the aggregate behind the spill bars.
            lo=a.lerp(d,.599)
            hi=b.lerp(c,.599)
            bin_wall(a,b,hi,lo,n,'bay')
            bar(lo,hi,.067,.079,'titanium',.012,.004)
            for factor in [.75,.886]:
                rod(a.lerp(d,factor),b.lerp(c,factor),.026,'iron',12)
            for t in [.09,.285,.5,.715,.91]:
                bar(lo.lerp(hi,t),d.lerp(c,t),.047,.053,'slate',.009,.003)
        else:
            bin_wall(a,b,c,d,n,'blue' if j==0 else 'bay')
            for t in [.16,.41,.59,.84]:
                bar(a.lerp(b,t)+n*.039,d.lerp(c,t)+n*.039,.063,.088,'iron',.012,.004)
        bar(a,d,.119,.137,'slate',.023,.007)
        bar(c,d,.154,.162,'graphite',.026,.009)
        bar(c+Z*.076,d+Z*.076,.117,.058,'orange',.015,.005)
    TOP.frame((x,0,2.736),(1.15,1.021,.162),(.772,.69),'iron',.077,.04,.011,5)
    TOP.frame((x,0,2.583),(1.218,1.071,.127),(.779,.689),'blue',.071,.055,.009,4)
    for side,label in [(-1,'Left'),(1,'Right')]:
        move=('−' if side<0 else '+')+'0.397 m on local X at discharge.'
        moving('DiggerGate'+label,(x+side*.202,0,2.648),move)
        TOP.plate((x+side*.202,0,2.648),(.402,.754,.057),'titanium',.019,.005)
        TOP.plate((x+side*.29,0,2.646),(.042,.778,.073),'iron',.011,.002)
    moving('DiggerHopperLoad',(x,0,3.384),
           'Visible while buffer holds material. Hide once the final batch leaves the gate.')
    rng=Random(384)
    rows=[]
    for j in range(14):
        row=[]
        for i in range(20):
            u=i/9.5-1
            v=j/6.5-1
            row.append(V((x+u*1.151,v*.891,3.443+.274*(1-u*u)*(1-v*v)+rng.uniform(-.047,.053))))
        rows.append(row)
    sheet(rows,'basalt',smooth=False)
    for i in range(91):
        u=rng.uniform(-1,1)
        v=rng.uniform(-1,1)
        r=rng.uniform(.077,.168)
        h=3.517+.204*(1-u*u)*(1-v*v)
        nugget((x+u*.969,v*.728,h),r,rng)
    marker('HopperMouth',(x,0,3.91))
    marker('Discharge',(x,0,2.521))


def machinery():
    part('DiggerHousing')
    # Box-girder cantilever ties the short central splash guard back to the
    # bulkhead, leaving a clear sightline to both cutting patches at grade.
    TOP.plate((-.386,1.548,.534),(.221,1.427,.192),'blue',.029,.007)
    TOP.plate((-.386,1.12,.627),(.332,.433,.293),'iron',.042,.009)
    for x in (-.503,-.269):
        bar((x,1.184,.809),(x,2.175,.493),.059,.087,'titanium',.009,.004)
    bar((-.386,1.107,.391),(-.386,2.22,.51),.163,.119,'iron',.019,.006)
    f=wall('y',1,2.207)
    f.plate((.386,.466,.016),(.266,.111,.128),'slate',.018,.004)
    for x in (.311,.461):
        f.stud(x,.472,.081,.018,hero=True)
    # Trussed side portals provide a genuine unobstructed passage for loaded sleds.
    for side in (-1,1):
        x=side*2.029
        for s in (-1,1):
            TOP.plate((x,s*1.109,1.543),(.459,.688,1.917),'blue',.071,.014)
            TOP.plate((x,s*1.112,1.567),(.54,.661,1.423),'linen',.079,.014)
            TOP.plate((x,s*1.109,2.423),(.604,.763,.322),'iron',.067,.012)
            TOP.plate((x,s*1.109,2.461),(.62,.791,.118),'bay',.068,.009)
            f=wall('x',side,2.295)
            h=s*1.109*side
            f.plate((h,1.601,.018),(.489,1.178,.067),'graphite',.059,.009)
            f.plate((h,1.661,.052),(.418,.739,.039),'slate',.035,.006)
            f.handhold(h,1.708,.082,.557,.064,.023,'orange',True)
            f.studs(h,1.572,.063,.333,.935,.016)
            f.plate((h,1.137,.056),(.283,.049,.026),'soft',.009,.003)
        TOP.plate((x,0,2.732),(.554,3.075,.296),'graphite',.043,.012)
        TOP.plate((x,0,2.873),(.493,3.052,.157),'slate',.05,.009)
        f=wall('x',side,2.314)
        f.plate((0,2.754,0),(1.642,.274,.066),'linen',.033,.006)
        f.label('IN' if side<0 else 'OUT',.417,2.76,.036,.097,'ink',weight=.152)
        for i in range(4):
            u=-.566+.148*i
            for t in (-1,1):
                f.line((u-.042*side,2.76+t*.066),(u+.033*side,2.76),.036,.028,'bay')
        f.studs(0,2.754,.034,1.51,.167,.012)
        TOP.plate((x,0,2.599),(.392,1.132,.096),'iron',.047,.011)
        TOP.plate((x,0,2.551),(.201,.911,.039),'task',.027,.005)
    TOP.plate((-.942,-.13,2.788),(1.762,3.028,.413),'iron',.063,.014)
    # Rear breaker and electrical cabinet balance the exposed cutting head.
    TOP.plate((-.094,-1.477,1.682),(3.476,1.319,2.001),'graphite',.127,.032,5)
    TOP.plate((-.529,-1.544,2.628),(2.076,1.421,.617),'shadow',.081,.017)
    TOP.plate((-1.435,-.256,3.44),(1.227,2.313,1.118),'shell',.121,.021,5)
    TOP.plate((-1.432,-.221,4.012),(1.192,2.191,.151),'blue',.067,.014)
    TOP.plate((-1.432,-.221,4.112),(1.076,2.049,.131),'linen',.057,.013)
    TOP.studs(-1.432,-.221,4.181,.826,1.799,.021,hero=True)
    f=wall('x',-1,2.042)
    panel_name(f,-.287,3.489,.012,'M01','MINER',.948,.799)
    vent(f,.729,3.488,.017,.845,.772,8)
    status(f,-.197,3.06,.023,'Digger',.647)
    part('DiggerHousing')
    f=wall('y',-1,2.127)
    f.plate((-.628,1.683,.044),(2.234,1.541,.117),'shell',.091,.014)
    f.plate((.994,1.681,.039),(.924,1.536,.127),'slate',.073,.014)
    vent(f,.987,1.711,.107,.706,1.123,11)
    panel_name(f,-1.113,1.753,.109,'M01','MINER',.973,.888)
    f.plate((-.092,1.714,.122),(.838,1.12,.081),'graphite',.065,.012)
    for i in range(3):
        f.plate((-.103,1.376+.331*i,.18),(.736,.294,.081),'shadow',.031,.005)
        f.handhold(-.117,1.371+.331*i,.219,.241,.053,.014,'iron')
        f.plate((.123,1.371+.331*i,.221),(.082,.029,.011),'aqua',.006,.002)
    f.studs(-.624,1.678,.121,2.068,1.312,.021,hero=True)
    status(f,-1.094,1.126,.126,'Digger',.697)
    part('DiggerHousing')
    f=wall('y',1,1.398)
    panel_name(f,-2.021,1.796,.08,'M01','MINER',.602,.716)
    f.plate((-2.022,1.285,.081),(.447,.172,.075),'graphite',.018,.004)
    f.label('AUTO',-2.021,1.285,.122,.064,'aqua')
    f.handhold(-2.017,.95,.069,.316,.068,.018,'orange')
    # Counterweight cover, hydraulic bypass and guarded service ledge.
    for i in range(3):
        f=wall('y',-1,1.929)
        x=-.291+i*.713
        f.plate((x,2.993,0),(.639,.586,.357),'blue',.06,.014)
        f.plate((x,3.017,.194),(.553,.394,.068),'linen',.043,.008)
        f.handhold(x,3.032,.23,.266,.064,.014,'orange')
        f.studs(x,3.021,.229,.441,.263,.011)
    for j in [-1,1]:
        x=-1.269+j*.141
        flex([(x,-1.67,2.931),(x,-1.749,3.28),(x,-1.701,3.642),
              (x,-1.493,3.728),(x,-1.268,3.737)],.051,'copper' if j<0 else 'rubber',14)
    fence((2.158,-1.233),(2.158,1.037),2.94)
    fence((-.511,-1.984),(1.304,-1.984),3.27)
    beacon(-1.428,-.908,4.187,'Digger')
    marker('OperatorPanel',(2.021,1.545,1.284))


def digger():
    machine_base('Digger',5,5)
    machinery()
    auger()
    cutter()
    hopper()
    spoil()


def spoil():
    part('DiggerSpoil')
    rng=Random(890)
    for x,y,a,b in [(DRILL_X,DRILL_Y,.449,.372),(WHEEL_X,WHEEL_Y,.694,.417)]:
        rows=[]
        for j in range(5):
            row=[]
            for i in range(40):
                t=i*tau/40
                ridge=1.0+.371*sin(t*7)+.289*cos(t*11)
                r=(.53,.798,1.001,1.207,1.36)[j]+.046*cos(t*13)
                z=(-.021,.037,.096,.042,-.036)[j]*ridge
                row.append(V((x+a*r*cos(t),y+b*r*sin(t),z)))
            rows.append(row+[row[0]])
        sheet(rows,'gravel',True,False)
        for i in range(31):
            t=rng.uniform(0,tau)
            r=rng.uniform(.86,1.28)
            nugget((x+a*r*cos(t),y+b*r*sin(t),rng.uniform(.016,.06)),
                   rng.uniform(.027,.079),rng)
