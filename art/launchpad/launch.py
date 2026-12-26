"""L01 departure apron. An annular deck stands between fuel and freight lifts."""
from math import sin,cos,tau,pi,sqrt
import fabricate as fab
from fabricate import X,Y,Z,TOP,V,Basis,part,wall,bar,rod,flex
from metallurgy import control,axis,arms,operator,lamps_on
from common import marker,beacon,status,vent
from hardware import solid,handrail,foot,slope,sign,signal_pair,lightbar,lamp
from cold import stencil
import exchange,flight,umbilical


def apron():
    """Large-format cast tiles around a flash-sintered bearing platform."""
    part('LaunchApron')
    TOP.plate((0,0,.009),(25.996,25.996,.018),'graphite',1.211,0,6)
    solid('ApronFloor',(0,0,.0225),(25.996,25.996,.045))
    for i in range(-6,7):
        for j in range(-6,7):
            if i*i+j*j<7:
                continue
            g=TOP.at(i*1.993,j*1.993)
            material='coolblock' if (i*5+j*23+i*j)%7==2 else 'cenere'
            g.plate((0,0,.031),(1.981,1.976,.028),material,.321 if abs(i)==abs(j)==6 else .036,0,2)
            if i*i+j*j>=12:
                for k in [-1,1]:
                    g.disc((k*.763,-k*.746,.045),.039,.011,'iron',7,0)
    # Site perimeter and insulated bus ducts. A gap remains at each through port.
    for k in [-1,1]:
        for i in range(12):
            p=TOP.at(12.673*k,(i-5.5)*1.977)
            p.plate((0,0,.085),(.226,1.921,.092),'graphite',.047,.007)
            p.plate((0,0,.123),(.116,1.769,.047),'bay' if i%4==0 else 'perlite',.018,.004)
            for j in [-1,1]:
                p.stud(0,.916*j,.137,.024)
        for i in range(9):
            p=TOP.at(-7.717+i*2.291,k*12.679)
            if abs(p.o.x)<2.5:
                continue
            p.plate((0,0,.057),(2.223,.123,.013),'thermalgrey',.014,0)
            p.plate((0,-k*.111,.057),(2.223,.05,.011),'lane',.021,0)
        for i in [-1,1]:
            h=TOP.at(11.724*k,11.541*i)
            if k<0:
                h=TOP.at(-8.921,11.924*i)
            foot(h,.054,.324,.54)
            h.disc((0,0,.476),.119,.38,'iron',14,.004)
            h.disc((0,0,.666),.17,.142,'indigo',16,.004)
            h.disc((0,0,.785),.153,.215,'graphite',16,.004)
            h.disc((0,0,.903),.174,.06,'shell',16,.004)
            control('LaunchReady','Cool white standby indication.')
            h.disc((0,0,.828),.159,.061,'aqua',16,.003)
            control('LaunchHold','Amber exclusion sector when armed.')
            h.disc((0,0,.745),.159,.072,'gold',16,.003)
            part('LaunchApron')
    for i in range(48):
        g=TOP.at(0,0,0,i*tau/48)
        if abs(g.u.y)>.95:
            continue
        g.plate((7.729,0,.054),(.097,.857,.012),'lane',.014,0,1)
        g.plate((7.568,0,.051),(.05,.931,.009),'white',.011,0,1)
    for k in [-1,1]:
        p=TOP.at(5.92,10.682*k,0,pi if k>0 else 0)
        stencil(p,'L01',0,0,.056,1.352,'white',.235,.177)
        stencil(p,'DEPARTURE',0,-1.114,.059,.392,'lane',.273,.154)
        p.line((-2.093,.986),(2.093,.986),.059,.083,'lane')
        p.line((-2.093,-1.581),(2.093,-1.581),.059,.083,'lane')


def segment(g,start,end,r0,r1,z,thickness,material,steps=2):
    angles=[start+(end-start)*i/steps for i in range(steps+1)]
    points=[(r1*cos(a),r1*sin(a)) for a in angles]
    points.extend((r0*cos(a),r0*sin(a)) for a in reversed(angles))
    g.patch(points,z,thickness,material)


def exhaust():
    """An open throat with a replaceable splitter and opposed surface channels."""
    part('LaunchDeflector')
    TOP.rim((0,0,.913),2.188,1.915,.341,'scorch',64,.018)
    TOP.rim((0,0,1.092),2.232,1.905,.097,'iron',64,.008)
    for j in range(40):
        a=tau*j/40
        segment(TOP,a+.006,a+tau/40-.006,1.886,2.131,1.139,.061,
                'stack' if j%3==0 else 'scorch')
    # The bell faces a curved row of sacrificial tiles below the deck.
    for k in [-1,1]:
        g=TOP.at(0,0,0,0 if k>0 else pi)
        for i in range(6):
            p=g.p(0,.126+.253*i,.495-.060*i)
            h=Basis(p,g.u,g.v-Z*.231)
            for j in [-1,0,1]:
                h.plate((.773*j,0,0),(.768,.266,.121),'scorch' if (i+j)%3 else 'fireclay',.026,.003,1)
        for side in [-1,1]:
            h=g.at(side*1.97,6.721)
            h.plate((0,0,.339),(.271,11.528,.619),'basalt',.112,.022,4)
            h.plate((0,0,.64),(.294,11.619,.109),'iron',.059,.007)
            h.plate((0,0,.674),(.201,11.497,.067),'fireclay',.046,.004)
            for i in range(6):
                p=h.at(0,.443+i*.879)
                p.plate((0,0,.728),(.314,.311,.118),'satin',.031,.004)
                p.stud(0,0,.79,.036)
                bar(p.p(.026*side,0,.575),p.p(.482*side,0,.137),.124,.156,'iron',.021,.003)
            solid(('North' if k>0 else 'South')+'Curb'+str(side),h.p(0,0,.343),(.312,11.412,.613))
        g.plate((0,6.868,.096),(3.711,11.284,.081),'scorch',.196,.004)
        for i in range(13):
            h=g.at(0,1.67+i*.864)
            for j in range(5):
                tone='scorch' if j==2 or (i+j*7)%4 else 'basalt'
                h.plate(((j-2)*.722,0,.152),(.711,.839,.084),tone,.031,0,1)
            if i in (6,10,12):
                h.plate((0,.32,.182),(3.671,.192,.061),'iron',.037,.003)
                h.stripes(0,.32,.219,3.359,.097,'bay',17)
        h=g.at(0,6.519)
        h.plate((0,0,.885),(4.496,.264,.391),'indigo',.071,.013,4)
        h.plate((0,.104,.763),(4.653,.153,.145),'satin',.037,.004)
        f=wall('y',k,6.674,0,.914)
        sign(f,'EXHAUST',1.469,.401,base='orange',fg='ink',accent=None)
        for j in [-1,1]:
            f.stripes(j*1.44,0,.01,1.137,.166,'lane',11)
        g.plate((0,12.428,.123),(3.728,.372,.13),'graphite',.107,.008)
        g.stripes(0,12.431,.192,3.299,.189,'lane',15)


def bearing():
    part('LaunchBearing')
    for i in range(32):
        a=tau*i/32
        if abs(cos(a))<.30:
            continue
        g=TOP.at(0,0,0,a)
        g.plate((6.102,0,.286),(1.312,1.162,.419),'basalt',.132,0,2)
        g.plate((6.488,0,.584),(.791,1.116,.48),'graphite',.079,0,2)
        g.plate((6.811,0,.66),(.393,1.102,.542),'indigo',.074,.008,2)
        f=Basis(g.p(6.991,0,.669),g.v,g.n)
        f.plate((0,0,.025),(.957,.376,.077),'iron',.041,.006)
        f.plate((0,0,.073),(.787,.241,.043),'rubber',.023,.004)
        if i%4:
            f.stripes(0,0,.098,.633,.126,'orange',7)
        else:
            stencil(f,'L01',0,0,.099,.14,'white')
        for k in [-1,1]:
            f.stud(k*.412,0,.067,.027)
        g.plate((5.192,0,.49),(1.818,.614,.761),'cenere',.109,0,1)
        g.plate((3.2,0,.497),(1.613,.438,.774),'basalt',.068,0,1)
    TOP.rim((0,0,.908),6.977,2.142,.323,'graphite',96,.018)
    TOP.rim((0,0,1.027),7.05,6.791,.209,'satin',96,.011)
    TOP.rim((0,0,.988),7.056,6.981,.07,'bay',96,.004)
    # Staggered radial tessellation with baked-in darkening toward the bell.
    bands=[(2.161,2.897,28,('scorch','scorch','cinder')),
           (2.923,3.891,36,('fireclay','cinder','fireclay')),
           (3.924,4.753,44,('cenere','fireclay','cenere')),
           (4.774,5.638,48,('magnesia','magnesia','cenere')),
           (5.66,6.724,52,('magnesia','magnesia','thermalgrey'))]
    for i,(r0,r1,count,colours) in enumerate(bands):
        for j in range(count):
            a=(j+(i%2)*.5)*tau/count
            segment(TOP,a+.0019,a+tau/count-.0019,r0,r1,1.082,.091,colours[(i+j*5)%3])
    TOP.rim((0,0,1.105),6.859,6.705,.092,'graphite',96,.004)
    for i in range(72):
        a=tau*i/72
        g=TOP.at(0,0,0,a)
        g.plate((6.786,0,1.15),(.102,.431,.022),'lane' if i%3 else 'orange',.017,.002,2)
        if not i%3:
            g.stud(6.866,.211,1.134,.031)
        for r in [3.923,6.392]:
            g.plate((r,0,1.139),(.094,.183,.018),'scorch' if r<4. else 'graphite',.007,0,1)
    # Four replaceable landing shoes carry the feet at exactly 1.200.
    for k in [-1,1]:
        for j in [-1,1]:
            p=TOP.at(k*flight.FOOT,j*flight.FOOT)
            p.disc((0,0,1.125),.907,.088,'graphite',32,.006)
            p.rim((0,0,1.17),.846,.736,.048,'orange',32,.003)
            p.disc((0,0,1.157),.695,.086,'iron',32,.006)
            for n in range(12):
                q=p.at(0,0,0,n*tau/12)
                q.plate((.787,0,1.191),(.096,.075,.012),'ink',.012,.001)
                q.stud(.867,0,1.17,.026)
    # Three overlapping slabs approximate the deck plan without a raised lip.
    for i,(x,y) in enumerate([(13.978,5.268),(9.998,9.998),(5.268,13.978)]):
        solid('LaunchBearing'+str(i),(0,0,.601),(x,y,1.198))


def gallery_step():
    """The inspection ramp, switchback and deck occupy the northwest quadrant."""
    part('InspectionDeck')
    top=flight.INSPECT_Y
    rx=flight.LANDING_X
    ry=-flight.RAMP_Z
    road=flight.blender(flight.L01['StepIn'])
    end=flight.blender(flight.L01['StepOut'])
    angle=flight.launch_data()['inspection_ramp']['rotation_z_degrees']
    p,length=slope('InspectionRamp',road,end,1.616,.109,'Z',angle)
    p.plate((0,0,-.063),(1.639,length,.116),'slate',.037,.005)
    for i in range(18):
        h=p.at(0,(i-8.5)*length/18)
        h.plate((0,0,-.012),(1.616,length/18-.012,.024),'iron',.023,.002,2)
        for j in [-1,1]:
            h.plate((j*.667,0,.001),(.078,.198,.004),'lane',.013,0,1)
        h.plate((0,.047,.002),(1.132,.036,.007),'satin',.008,0,1)
    for k in [-1,1]:
        a=p.p(k*.774,-length*.5,.012)
        b=p.p(k*.774,length*.5,.012)
        handrail(a,b,1.039,4)
        solid('InspectionRampRail'+str(k),(a+b)/2+Z*.501,(length,.106,1.06),rotation=[0,0,angle])
    for i,(x0,x1,y0,y1) in enumerate([(-7.481,-2.401,7.582,10.008),(rx,-2.401,10.008,11.667)]):
        g=TOP.at((x0+x1)/2,(y0+y1)/2)
        w=x1-x0
        d=y1-y0
        g.plate((0,0,.538),(w-.357,d-.36,.529),'indigo',.091,.007)
        g.plate((0,0,.769),(w,d,.148),'graphite',.061,.007)
        g.plate((0,0,.828),(w-.027,d-.01,.094),'slate',.039,.004)
        for j in range(6 if i==0 else 2):
            n=6 if i==0 else 2
            h=g.at((j-(n-1)*.5)*w/n)
            h.plate((0,0,.871),(w/n-.021,d-.047,.058),'slate' if j%2 else 'indigo',.027,.004)
            h.studs(0,0,.9,w/n-.156,d-.176,.018)
        for u in [-1,1]:
            for v in [-1,1]:
                foot(g.at((w*.5-.249)*u,(d*.5-.249)*v),.043,.346,.436)
        solid('InspectionLanding'+str(i),g.p(0,0,.45),(w,d,.9))
    for i,(a,b,n) in enumerate([
              ((-7.415,7.637),(-2.456,7.637),4),((-7.415,7.637),(-7.415,9.953),2),
              ((-2.456,7.637),(-2.456,11.612),3),((-3.91,11.612),(-2.456,11.612),2)]):
        q,r=V((*a,top)),V((*b,top))
        handrail(q,r,1.043,n)
        solid('InspectionRail'+str(i),(q+r)*.5+Z*.521,
              (abs(a[0]-b[0])+.084,abs(a[1]-b[1])+.084,1.058))
    g=TOP.at(-4.083,8.761,.903,pi)
    g.rim((0,0,0),.493,.449,.004,'lane',24,0)
    stencil(g,'VIEW',0,0,.003,.158,'white')
    for k in [-1,1]:
        g.line((k*.102,.168),(0,.291),.005,.051,'lane')
    f=wall('y',1,11.677,3.167,.439)
    sign(f,'L01',1.173,.469,base='thermalgrey',fg='graphite')
    for i in [-1,1]:
        TOP.line((-8.583,ry+i*.254),(-8.259,ry),.062,.091,'lane')
    stencil(TOP.at(-8.808,ry,0,-pi/2),'VIEW',0,0,.061,.23,'white')


def console():
    part('InspectionDesk')
    stem=TOP.at(-5.83,8.032)
    stem.plate((0,0,1.032),(1.341,.789,.227),'iron',.079,.011)
    stem.studs(0,0,1.154,1.124,.578,.029,hero=True)
    stem.plate((0,0,1.363),(1.091,.514,.543),'indigo',.101,.009)
    stem.plate((0,0,1.531),(1.149,.567,.135),'orange',.093,.007)
    stem.plate((0,0,1.692),(1.549,.679,.148),'perlite',.064,.009)
    stem.plate((0,0,1.781),(1.408,.662,.087),'graphite',.051,.007)
    stem.plate((0,0,2.137),(1.199,.434,.923),'perlite',.098,.009)
    f=wall('y',1,8.153,5.83,2.121)
    operator(f,'Launch','DEPARTURE','indigo',('FUEL','CARGO'),(0,0))
    for key,y,tone in [('LaunchFuelGauge',.101,'aqua'),('LaunchCargoGauge',-.029,'gold')]:
        h=f.at(-.003,y,.161)
        axis(key,h.o,'scale','X','Hide at zero. Scale local X from 0.001 to 1 by the filled fraction.',[.001,1.])
        h.plate((.135,0,0),(.27,.013,.006),tone,.003,.001)
    part('InspectionDesk')
    for k in [-1,1]:
        f.handhold(k*.508,.053,.082,.53,.133,.028,'orange',True)
        q=f.at(k*.641,-.264,.149)
        q.disc((0,0,0),.081,.102,'iron',16,.004)
        q.disc((0,0,.057),.061,.044,'mint' if k>0 else 'carmine',16,.004)
        q.stud(0,0,.081,.016)
    stem.plate((0,0,2.635),(1.262,.512,.122),'indigo',.061,.009)
    sign(f.at(0,.539,.125),'L01 / PREP',1.151,.229)
    f=wall('y',1,8.303,5.83,1.346)
    sign(f,'INSPECT',.926,.302,base='graphite')
    status(f,0,-.197,.074,'Launch',.694)
    part('InspectionDesk')
    solid('SitePanel',stem.p(0,0,1.807),(1.472,.748,1.806))
    f=wall('x',-1,7.457,-8.738,1.484)
    sign(f,'L01 / CHECK',1.814,.611,base='indigo')
    f=wall('y',1,7.766,3.094,1.322)
    signal_pair(f,'InspectionDesk',.866)
    lamp('PanelLight',(-5.821,8.547,2.773),(-5.83,8.294,1.927),'FFE0BA',.58,2.13)


def build():
    apron()
    exhaust()
    bearing()
    exchange.build()
    umbilical.build()
    gallery_step()
    console()
