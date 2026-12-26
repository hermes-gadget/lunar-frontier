"""Hearth interior. Drawings use a wall-relative frame facing the aisle.

Local x crosses the bay, y is height above the jack datum, z projects toward
the central aisle. Fixtures stop short of ±1.28 m except at the two hatch rings.
"""
from math import sin, cos, tau, pi, sqrt, radians, exp
import random
from fabricate import X,Y,Z,Basis,V,TOP,wall,rod,bar,hose,flex,sheet,part
from hatches import crest, instrument, pipe_union
from hull import BAYS

def wall_face(side,bay):
    return wall('x',-side,-2.73,-side*bay)

def tabletop(f,height):
    return Basis(f.p(0,height,0),f.u,-f.n)


def ceiling(lock):
    """Quiet ventilation plenum, sprung cable trays and continuous utility bundles."""
    part('LockVentilation' if lock else 'HabVentilation')
    centers=[-.809,.584] if lock else BAYS
    extent=.648 if lock else 1.047
    h=3.69 if lock else 3.994
    w=1.921 if lock else 2.404
    for y in centers:
        f=Basis((0,y,h),X,-Y)
        f.plate((0,0,.052),(w,2*extent,.149),'blue',.176,.021,6)
        f.plate((0,0,.121),(w-.085,2*extent-.076,.063),'shadow',.132,.017,6)
        f.frame((0,0,.137),(.987,2*extent-.128,.126),(.764,2*extent-.358),
                'shell',.165,.084,.016,6)
        f.plate((0,0,.172),(.814,2*extent-.295,.034),'chute',.114,.008,5)
        f.plate((0,0,.199),(.678,2*extent-.543,.067),'linen',.121,.012,6)
        f.studs(0,0,.235,.484,2*extent-.666,.015)
        for k in range(9):
            y0=(k-4)*.049
            f.plate((0,y0,.232),(.333,.024,.009),'slate',.009,.002,1)
        for s in (-1,1):
            x=s*w*.356
            f.plate((x,0,.164),(.364,2*extent-.207,.072),'graphite',.09,.008,5)
            f.plate((x,0,.199),(.288,2*extent-.281,.033),'iron',.062,.008,5)
            f.plate((x,0,.215),(.226,2*extent-.333,.034),'task' if lock else 'soft',.048,.009,6)
            for end in [-1,1]:
                y0=end*(extent-.261)
                f.plate((x,y0,.232),(.312,.047,.033),'shadow',.013,.005)
                for side in [-1,1]:
                    f.stud(x+.137*side,y0,.249,.012)
                f.plate((s*.181+0,y0,.209),(.175,.063,.041),'shell',.021,.006)
            if not lock:
                # Labels embossed into the central plenum act as walking waymarks.
                f.label('H 01',s*.036,s*.52,.236,.076,'slate',gap=.35)
    for side in (-1,1):
        r=1.106 if lock else 1.402
        yspan=(-1.51,1.273) if lock else (-4.42,4.42)
        ys=[-1.16,-.193,.796] if lock else [-4.24,-3.23,-2.15,-1.13,0,1.13,2.15,3.23,4.24]
        for k,mt in enumerate(['brass','titanium','rubber']):
            x=side*(r+.119*k)
            z=h-.258-k*.032
            radius=.037 if k==2 else .046
            a,b=yspan
            pts=[(x,a+.204,z+.17),(x,a+.075,z+.16),(x,a+.026,z+.14),
                 (x,a+.006,z+.075),(x,a+.018,z+.034),(x,a+.067,z+.003),
                 (x,a+.14,z),(x,b-.14,z),(x,b-.067,z+.003),(x,b-.018,z+.034),
                 (x,b-.006,z+.075),(x,b-.026,z+.14),(x,b-.075,z+.16),(x,b-.204,z+.17)]
            hose(pts,radius,mt,14)
            for j,y in enumerate(ys):
                rod((x,y-.031,z),(x,y+.031,z),radius+.008,'iron',12)
        for y in ys:
            TOP.plate((side*(r+.122),y,h-.253),(.41,.074,.227),'graphite',.022,.007)
            TOP.plate((side*(r+.122),y,h-.367),(.445,.083,.033),'shadow',.021,.004)
        if lock:
            continue
        for i,y in enumerate(BAYS):
            # Shallow canted locker lids follow the curved pressure lining.
            q=wall_face(side,y)
            a=Basis(q.p(0,3.367,.495),q.u,.775*q.v+.632*q.n)
            q.plate((0,3.429,.118),(2.096,.564,.229),'slate',.06,.018)
            q.plate((0,3.179,.107),(2.076,.153,.216),'graphite',.042,.014)
            a.plate((0,0,0),(2.134,.664,.197),'graphite',.086,.018)
            for sign in (-1,1):
                x=sign*.521
                a.plate((x,0,.099),(1.023,.597,.049),'linen' if i%2 else 'shell',.058,.009)
                a.plate((x,-.159,.129),(.425,.114,.027),'slate',.032,.005)
                a.handhold(x,-.151,.144,.28,.044,.012,'titanium')
                a.label('C'+str(i*4+(1 if side<0 else 3)+(1 if sign>0 else 0)).zfill(2),
                        x-.315,.068,.125,.055,'ink')
                a.studs(x,0,.124,.93,.489,.012)
            q.plate((0,3.103,.476),(1.774,.078,.203),'iron',.022,.005)
            q.plate((0,3.067,.476),(1.674,.022,.127),'soft',.011,.003)


def cargo_drawer(g,x,y,z,width,height,code='',color='linen',accent='blue',handle=.204):
    g.plate((x,y,z),(width,height,.065),color,.041,.01,4)
    g.plate((x,y+.026,z+.028),(handle+.116,.099,.029),'slate',.029,.004)
    g.handhold(x,y+.026,z+.036,handle,.055,.013,'bright')
    g.plate((x-width*.421,y+.024,z+.036),(.025,height*.511,.027),accent,.008,.002)
    g.plate((x+width*.42,y+.029,z+.04),(.041,.092,.018),'graphite',.009,.003)
    g.stud(x+width*.42,y+.029,z+.052,.014,hero=True)
    if code:
        g.label(code,x,y-height*.266,z+.034,.029,'ink',gap=.291)
    for s in [-1,1]:
        g.stud(x+s*width*.41,y-height*.33,z+.034,.011)


def soft_case(g,x,y,z,w,h,depth,color,band,label):
    """Cabin cargo transfer bag, piped seams, retaining webbing and pull loop."""
    g.plate((x,y,z-depth/2),(w,h,depth),color,.093,.057,5)
    g.plate((x,y,z-.016),(w-.043,h-.027,.074),color,.091,.025,6)
    g.frame((x,y,z+.018),(w-.102,h-.097,.017),(w-.125,h-.115),
            'slate',.065,.051,.003,6)
    for k in [-1,1]:
        g.plate((x+k*w*.356,y,z+.017),(.056,h+.012,.052),band,.016,.008)
        g.frame((x+k*w*.356,y+.08*h,z+.049),(.072,.077,.025),(.05,.033),
                'titanium',.008,.003,.003,2)
    g.plate((x,y-h*.157,z+.027),(min(w*.51,.311),.123,.012),'sheet',.014,.003)
    g.label(label,x,y-h*.151,z+.034,.042,'ink')
    g.handhold(x,y+h*.218,z+.035,min(.157,w*.36),.064,.011,'indigo')
    for s in [-1,1]:
        g.disc((x+w*.255*s,y+h*.267,z+.027),.015,.007,'iron',12)


def lockers(f):
    part('HabStores')
    f.plate((0,2.0,.331),(2.076,2.182,.687),'graphite',.055,.014)
    f.plate((0,1.029,.688),(2.013,.169,.075),'slate',.029,.007)
    f.frame((0,2.085,.675),(2.068,1.993,.127),(1.955,1.862),'linen',.058,.041,.013)
    for y in [1.66,2.139,2.593]:
        f.plate((0,y,.733),(2.038,.045,.173),'blue',.015,.006)
        f.plate((0,y,.82),(1.975,.031,.032),'bright',.012,.005)
    for k in range(3):
        for m in range(3):
            x=(m-1)*.645
            y=1.905+.45*k
            soft_case(f,x,y,.822,.599,.399,.285,
                      ['quilt','sheet','pale','indigo'][(k*3+m)%4],
                      'slate' if (m+k)%2 else 'indigo','CT '+str(21+m+3*k))
    for s in (-1,1):
        cargo_drawer(f,s*.488,1.398,.723,.94,.461,'STOW '+str(4+s),'shadow','orange')
    f.plate((0,3.007,.776),(1.647,.119,.072),'slate',.018,.004)
    f.label('S T O W A G E',0,3.014,.814,.049,'white')
    f.plate((-.672,3.006,.817),(.143,.031,.018),'saffron',.006,.002)
    # The underlying CT code remains visible until the assigned crew member
    # arrives. A script may hide or show each complete clip-on nameplate.
    for i,name in enumerate(('Inez','Sam','Noor')):
        g=f.at((i-1)*.645,2.355-.399*.157,.862)
        part('Locker'+name,g.o)
        g.plate((0,0,0),(.335,.137,.021),'blue',.018,.005)
        g.label(name.upper(),.009,.001,.012,.043,'white',gap=.326,weight=.141)
        g.plate((-.129,0,.012),(.018,.086,.012),('bay','mint','saffron')[i],.006,.002)

def bedding(g):
    """Tufted pad, raised head roll and stitched blanket with a hanging front lip."""
    # A separate shell gives the pillow pinched corners and a visible seam.
    def pillow(u,v,side):
        arch=exp(-((u-.27)**2+(v+.15)**2)*3.1)
        fold=sin(15*v+3*u)+sin(18*u+2*v)
        puff=(1-v*v)**.61*(1-u*u)**.63
        x=-.738+.225*u+.022*v
        y=1.657+u*-.016+.008*fold*(1-puff)+(.114*puff-.025*arch)*side
        return g.p(x,y,.608+.399*v+.023*sin(3*u))
    for side in [-1,1]:
        sheet([[pillow(i/11,j/13,side) for i in range(-11,12)] for j in range(-13,14)],
              'sheet',side>0)
    for s in [-1,1]:
        hose([pillow(i/11,s,1) for i in range(-11,12)],.007,'quilt',7)
        hose([pillow(s,j/13,1) for j in range(-13,14)],.007,'quilt',7)
    # Rounded, loosely quilted segments, pulled down over the side of the cot.
    def quilt(u,v,raise_by=0):
        x=-.511+1.428*u+.039*sin(v*7)*(1-u)+.019*sin(12*v-.27)*u
        y=1.641+.019*cos(13*u+2*v)+.015*sin(9*v-2.1*u)
        z=.134+v*.897
        roll=max(0,(v-.908)/.092)*1.47
        y-=.093*(1-cos(roll))
        z+=.037*sin(roll)
        y+=.026*abs(sin(pi*(9*u+.074*sin(5*v))))+.011*sin(18*v+6*u)
        y+=.026*exp(-((u-.081)/.054)**2)+.017*sin(39*v)*(1-u)**2
        if v>1:
            y-=.24*(v-1)
            z-=.769*(v-1)
        return g.p(x,y+raise_by*cos(roll),z+raise_by*sin(roll))
    rows=[[quilt(i/72,v) for i in range(73)] for v in [j/30 for j in range(31)]+[1.045,1.08]]
    sheet(rows,'pale',True)
    # Close off the two exposed blanket ends down to the fitted sheet.
    for idx in [0,-1]:
        rim=[row[idx] for row in rows]
        sheet([rim,[p-Z*.083 for p in rim]],'pale',idx==0)
    for j in [0,-1]:
        hose(rows[j],.009,'indigo',8)
    for j in [0,-1]:
        hose([row[j] for row in rows],.008,'indigo',8)
    for column in [.178,.87]:
        sheet([[quilt(column+i*.016,j/30,.009) for i in [-1,0,1]] for j in range(31)],
              'indigo',True)
        x=-.51+1.428*column
        g.plate((x,1.507,1.098),(.055,.216,.019),'indigo',.007,.002)
        g.frame((x,1.483,1.118),(.077,.085,.021),(.049,.048),'titanium',.009,.004,.003,2)


def photo(g,x,y,z,size,angle,palette):
    """Pinned, two-tone field print with two scalloped ridges and an early sun."""
    f=g.at(x,y,z,angle)
    f.plate((0,0,0),(size,size*1.218,.006),'sheet',.003,.001,1)
    f.plate((0,.064*size,.003),(size*.886,size*.913,.003),palette[0],0,0)
    f.disc((-.144*size,.251*size,.005),size*.105,.001,palette[1],17,0)
    for k in range(2):
        coords=[(-.442,-.388),(.442,-.388)]
        for j in range(13):
            u=j/12
            coords.append((.442-u*.884,.068*sin(5*u+3*k)+.059*sin(15*u+2*k)-k*.127-.023))
        f.ink([(u*size,v*size) for u,v in coords],.006+.001*k,palette[k+2])
    f.plate((0,.59*size,.009),(.409*size,.124*size,.005),'quilt',.006,.001)


def berth(f):
    """One personal berth with a tied-back privacy curtain and two expedition photos."""
    part('HabBerth')
    f.plate((0,1.164,.57),(2.093,.527,1.108),'blue',.053,.012)
    for i in range(3):
        cargo_drawer(f,.684*(i-1),1.15,1.114,.642,.368,'B '+str(i+1),'linen','mint')
    f.plate((0,1.382,.562),(2.112,.1,1.139),'iron',.032,.008)
    f.plate((0,1.49,.571),(2.067,.207,1.027),'sheet',.069,.063,6)
    f.plate((0,1.532,.571),(2.06,.018,1.033),'quilt',.009,.004)
    f.plate((0,2.263,.055),(2.116,1.544,.113),'indigo',.113,.015,7)
    for k in range(6):
        f.plate(((k-2.5)*.331,2.245,.111),(.30,1.465,.124),'grip',.053,.046,5)
    photo(f,-.342,2.331,.18,.236,.1,('mint','task','slate','graphite'))
    photo(f,-.142,2.264,.194,.233,-.193,('shadow','saffron','blue','ink'))
    f.plate((.581,2.669,.169),(.621,.257,.047),'indigo',.043,.005)
    f.label('PERSONAL',.573,2.709,.195,.045,'white',gap=.39)
    f.plate((.566,2.593,.194),(.373,.022,.003),'slate',.007,.001)
    for s in [-1,1]:
        f.plate((s*1.012,2.194,.534),(.069,1.693,.941),'linen',.031,.009)
        f.handhold(s*.984,1.798,1.013,.311,.084,.018,'orange',vertical=True)
        f.plate((s*.987,2.853,1.042),(.153,.254,.109),'iron',.043,.011)
        f.studs(s*.986,2.846,1.097,.085,.161,.011)
    rod(f.p(-1.025,2.93,1.107),f.p(1.031,2.93,1.107),.024,'titanium')
    # The bunched curtain is modelled cloth, gathered by a separate waist strap.
    def pleat(u,v):
        x=.764+.222*u+.042*sin(4.5*v+1.5*u)-.266*v**2*(1-u)
        x+=.074*exp(-((v-.39)/.142)**2)*(1-u)
        z=1.068+.045*sin(u*9*pi+.36*cos(11*v))*(.83+.18*cos(10*v))
        return f.p(x,1.461+1.423*v-.046*sin(3*pi*u)*(1-v),z)
    cloth=[[pleat(i/44,j/18) for i in range(45)] for j in range(19)]
    sheet(cloth,'indigo')
    sheet(cloth,'indigo',True)
    hose(cloth[0],.009,'quilt',7)
    hose([row[0] for row in cloth],.009,'quilt',7)
    for k in range(6):
        p=pleat(k/5,1)
        g=Basis(p+.057*Z,f.n,f.v)
        g.rim((0,0,0),.056,.041,.024,'titanium',16)
    f.plate((.912,2.005,1.11),(.191,.071,.044),'quilt',.021,.006)
    f.plate((.913,2.007,1.133),(.066,.067,.021),'bright',.01,.004)
    # The articulated dimmer is reachable from the pillow.
    f.plate((-.788,2.537,.163),(.232,.319,.096),'graphite',.032,.007)
    f.disc((-.79,2.441,.223),.027,.023,'gold')
    f.disc((-.79,2.594,.259),.058,.119,'iron')
    flex([f.p(-.79,2.594,.29),f.p(-.728,2.67,.426),f.p(-.579,2.61,.498),
          f.p(-.563,2.464,.522)],.017,'titanium')
    h=Basis(f.p(-.563,2.444,.521),f.u,f.n)
    h.radial((0,0,0),[(.038,-.084),(.051,-.077),(.086,.014),(.084,.027)],'bay',24)
    h.disc((0,0,.029),.07,.013,'soft')
    bedding(f)


def writing_table(f,h,w,d):
    for s in (-1,1):
        x=s*(w/2-.109)
        f.plate((x,(h+.9)*.5,.61*d),(.127,h-.91,.61*d),'blue',.033,.008)
        bar(f.p(x,.977,.75*d),f.p(x,h-.125,.25*d),.067,.097,'iron',.009,.006)
        f.plate((x,.945,.642*d),(.184,.094,d*.647),'iron',.028,.01)
    f.plate((0,h-.112,d*.49),(w,.164,d),'blue',.064,.023,6)
    f.plate((0,h-.035,d*.492),(w-.016,.07,d+.014),'linen',.034,.017,5)
    f.plate((0,h-.065,d*.99),(w-.117,.037,.035),'titanium',.016,.006)
    for x in [-.75,.75]:
        f.plate((x,h-.145,.988*d),(.303,.037,.043),'orange',.008,.004)
    return tabletop(f,h)


def travel_mug(g,x,y,color,angle=0):
    h=g.at(x,y,.001,angle)
    h.radial((0,0,0),[(.046,0),(.051,.006),(.053,.021),(.053,.142),(.049,.149),
                      (.043,.15)],color,30)
    h.disc((0,0,.156),.051,.022,'rubber',24)
    h.rim((0,0,.112),.054,.051,.013,'iron',24)
    h.disc((0,0,.169),.045,.009,'graphite',24)
    h.plate((0,.023,.176),(.041,.024,.014),'titanium',.006,.002)
    hose([h.p(.045,0,.037),h.p(.081,0,.037),h.p(.094,0,.048),h.p(.094,0,.104),
          h.p(.08,0,.118),h.p(.045,0,.118)],.008,color,10)
    front=Basis(h.p(0,-.053,.073),h.u,h.n)
    crest(front,0,0,.001,.041,'white')


def monitor(f):
    """A gimballed mapping display with a field survey profile and trace callouts."""
    anchor=f.p(-.428,1.83,.358)
    g=TOP.at(anchor.x,anchor.y,anchor.z)
    g.disc((0,0,.014),.114,.052,'iron')
    g.rim((0,0,.026),.121,.101,.025,'titanium')
    g.disc((0,0,.107),.051,.154,'graphite')
    bar(g.p(0,0,.143),f.p(-.428,2.144,.294),.109,.058,'titanium')
    bar(f.p(-.428,2.123,.294),f.p(-.428,2.158,.434),.144,.047,'slate')
    flex([f.p(-.36,2.136,.392),f.p(-.32,2.072,.278),f.p(-.328,1.853,.253),
          f.p(-.104,1.834,.125),f.p(-.069,1.824,.117)],.011,'rubber')
    point=f.p(-.428,2.16,.462)
    theta=.148
    g=Basis(point,f.u,f.v*cos(theta)-f.n*sin(theta))
    part('HabSurveyDisplay',point)
    g.plate((0,0,-.022),(.818,.491,.094),'slate',.057,.017,6)
    g.frame((0,0,.018),(.808,.477,.052),(.733,.389),'graphite',.041,.016,.009,5)
    g.plate((0,0,.03),(.745,.409,.018),'smoke',.021,.004)
    g.studs(0,0,.047,.762,.427,.009,hero=True)
    g.plate((.292,-.216,.045),(.079,.011,.009),'aqua',.004,.002)
    g.label('SURVEY',-.22,-.216,.046,.017,'white')
    for i in range(13):
        x=i*.036-.332
        g.line((x,-.161),(x,.106),.04,.00125,'dim')
    for i in range(8):
        y=i*.036-.161
        g.line((-.333,y),(.1,y),.04,.00125,'dim')
    # Nested contours and a closed traverse plan are drawn as geometry.
    for k in range(5):
        ring=[]
        for i in range(33):
            t=tau*i/32
            r=(.034+.0315*k)*(1+.12*cos(4*t-.12*k)+.12*sin(3*t+.08*k))
            ring.append((-.116+r*cos(t),-.035+r*.603*sin(t)))
        for u,v in zip(ring,ring[1:]):
            g.line(u,v,.041,.0029,'crest')
    path=[(-.319,-.083),(-.245,.033),(-.146,.024),(-.018,.064),(.076,-.08)]
    for u,v in zip(path,path[1:]):
        g.line(u,v,.0418,.004,'gold')
    for x,y in path:
        g.disc((x,y,.043),.006,.002,'soft',8,0)
    g.label('LUNAR FIELD SURVEY',-.333,.15,.042,.019,'aqua',-1,gap=.36)
    g.label('H01',.337,.15,.042,.021,'gold',1)
    g.line((-.336,.121),(.336,.121),.042,.003,'crest')
    g.label('SECTION A',.138,.076,.042,.019,'white',-1)
    g.label('DATUM',.138,-.067,.042,.018,'crest',-1)
    for i in range(18):
        h=.031+.032*abs(cos(.308*i)+.379*sin(.59*i))
        g.plate((.138+.011*i,-.031+h*.5,.041),(.007,h,.002),'crest' if i<14 else 'gold',0,0)
    for i,k in enumerate([.151,.19,.115,.172]):
        g.line((.139,-.096-.018*i),(.139+k,-.096-.018*i),.042,.004,'dim')


def equipment_bench(f):
    part('HabBenchFrame')
    g=writing_table(f,1.82,2.131,.971)
    f.plate((.678,1.346,.447),(.645,.85,.85),'slate',.039,.013)
    for i in range(3):
        cargo_drawer(f,.67,1.103+i*.238,.89,.571,.215,'','shadow' if i==2 else 'shell','blue')
    f.plate((-.769,1.351,.447),(.411,.764,.657),'graphite',.055,.014)
    f.plate((-.764,1.356,.76),(.352,.711,.037),'chute',.031,.006)
    for j in range(16):
        f.plate((-.764,1.173+j*.026,.779),(.276,.014,.017),'iron',.006,.002,1)
    f.plate((-.789,1.641,.791),(.153,.019,.011),'aqua',.008,.002,1)
    f.studs(-.764,1.356,.788,.275,.619,.01)
    f.handhold(.692,1.687,.979,.416,.082,.013,'orange')
    g.plate((.033,-.639,.008),(1.131,.539,.014),'grip',.043,.004)
    # Radial keyboard and a peripheral bus. Distinct groups for the number pad.
    input_unit=g.at(-.236,-.736,.018,angle=.138)
    input_unit.plate((0,0,.011),(.581,.223,.03),'iron',.022,.006)
    input_unit.plate((0,0,.026),(.558,.193,.013),'rubber',.019,.004)
    for row in range(5):
        for col in range(15):
            if row==0 and 4<=col<=8:
                continue
            x=(col-7)*.0356+(.012 if col>11 else 0)
            color='slate' if col>11 or row==4 else 'graphite'
            if (row,col) in [(1,11),(4,0)]:
                color='bay'
            input_unit.plate((x,(row-2)*.035,.039),(.0325,.031,.016),color,.004,.002,1)
            input_unit.line((x-.006,(row-2)*.035),(x+.005,(row-2)*.035),.0475,.003,'white')
    input_unit.plate((-.036,-.07,.039),(.175,.031,.016),'slate',.004,.002)
    flex([input_unit.p(.128,.109,.03),input_unit.p(.123,.21,.019),g.p(-.15,-.351,.018),
          g.p(-.181,-.149,.011),g.p(-.125,-.125,.003)],.0075,'rubber')
    input_unit=g.at(.346,-.688,.018,angle=-.041)
    input_unit.plate((0,0,.017),(.393,.289,.049),'blue',.031,.008)
    input_unit.plate((0,0,.039),(.365,.254,.021),'shadow',.021,.004)
    for k in range(3):
        x=-.122+.062*k
        input_unit.disc((x,.053,.063),.026,.034,'graphite',18)
        input_unit.disc((x,.053,.082),.021,.012,'iron',16)
        input_unit.line((x,.057),(x,.073),.089,.004,'white')
        for j in range(2):
            input_unit.plate((x,-.078+j*.045,.064),(.051,.033,.034),
                             'saffron' if k==2 else 'slate',.006,.003,1)
    input_unit.rim((.103,0,.052),.067,.047,.023,'iron',28)
    input_unit.radial((.103,0,.06),[(.05,-.01),(.046,.022),(.037,.041),(.019,.049),(.008,.055)],
                      'mint',24)
    # Pinned page with a survey sketch, compass divider, grease pencil and insulated cup.
    notes=g.at(.645,-.318,.018,angle=-.17)
    notes.plate((0,0,.008),(.289,.37,.023),'indigo',.022,.004)
    notes.plate((.002,0,.024),(.251,.342,.016),'sheet',.013,.004)
    notes.label('LOG 01',-.097,.13,.033,.018,'ink',-1)
    for i in range(7):
        notes.line((-.095,.08-i*.032),(.096,.08-i*.032),.033,.002,'slate')
    for i in range(4):
        notes.line((-.09,.085-i*.032),(.078-.035*(i%3),.088-i*.032),.034,.005,'blue')
    rod(notes.p(.113,-.162,.049),notes.p(.096,.058,.049),.008,'orange',10)
    rod(notes.p(.096,.058,.049),notes.p(.094,.084,.049),.007,'iron',10)
    travel_mug(g,.847,-.679,'bay',.57)
    monitor(f)
    part('HabBenchFrame')
    # Captive work stool on a mushroom anchor, fitted just under the counter.
    x,y,z=f.p(-.142,0,1.144)
    stand=TOP.at(x,y,0)
    stand.radial((0,0,0),[(.235,.9),(.236,.925),(.197,.943),(.083,.957),(.057,.998)],
                 'iron',24)
    stand.disc((0,0,1.128),.055,.318,'titanium')
    stand.rim((0,0,1.064),.186,.16,.027,'iron')
    for i in range(3):
        a=stand.at(0,0,0,i*tau/3)
        rod(a.p(.037,0,1.032),a.p(.176,0,1.067),.012,'bright',10)
    stand.disc((0,0,1.289),.207,.057,'blue')
    stand.radial((0,0,0),[(.194,1.312),(.223,1.322),(.226,1.371),(.208,1.38),
                 (.135,1.389),(.041,1.386)],'indigo',36)
    stand.rim((0,0,1.328),.23,.22,.014,'quilt')


def impeller(f,x,y,z,radius,guard=True):
    """Canted centrifugal vanes visible between the protective ribs."""
    g=f.at(x,y,z)
    r=radius
    g.disc((0,0,0),r,.051,'iron',32)
    g.rim((0,0,.023),r*.995,r*.869,.045,'titanium',32)
    g.disc((0,0,.024),r*.92,.018,'void',32)
    for k in range(11):
        h=g.at(0,0,.049,tau*k/11)
        stations=[]
        for j in range(6):
            t=j/5
            u=(.16+.637*t)*r
            v=(.15*t*t-.061*t)*r
            stations.append([h.p(u,v-.131*r,.012),h.p(u,v+.11*r,-.009)])
        sheet(stations,'slate',True)
    g.disc((0,0,.059),r*.249,.051,'bright',20)
    g.disc((0,0,.083),r*.16,.014,'graphite',12)
    if guard:
        for k in range(3):
            a=(.425+.185*k)*r
            g.rim((0,0,.084),a+.004,a-.005,.008,'iron',32,.001)
        for k in range(4):
            h=g.at(0,0,.087,tau*(k+.5)/4)
            h.plate((r*.561,0,0),(r*.842,.018,.018),'iron',.006,.002,1)
        g.disc((0,0,.09),r*.173,.011,'bay',20,.001)


def decon(f,right):
    """Dust extraction wands and removable service packs, clear of both leaves."""
    part('LockDustModule' if right else 'LockConsumables')
    f.plate((-.763,2.038,.069),(1.194,2.11,.187),'blue',.095,.017,6)
    f.frame((-.763,2.036,.155),(1.168,2.067,.08),(.993,1.937),
            'shadow',.087,.058,.012,5)
    f.plate((-.763,2.936,.214),(.877,.133,.046),'chute',.027,.005)
    f.label('DUST CONTROL' if right else 'EVA SUPPLY',-.763,2.936,.239,.053,'white',gap=.28)
    f.plate((-.763,1.647,.189),(.963,.071,.171),'iron',.021,.006)
    if right:
        f.plate((-.763,2.267,.177),(.899,1.167,.132),'graphite',.062,.012)
        impeller(f,-.968,2.583,.249,.212)
        for i in range(7):
            f.plate((-.537,2.459+.043*i,.249),(.321,.021,.034),'titanium',.008,.002,1)
        f.plate((-.751,2.262,.247),(.792,.084,.029),'slate',.016,.004)
        f.stripes(-.751,2.262,.263,.725,.071,'white',14)
        pipe_union(f,-1.049,2.077,.244,.105,'bay')
        pipe_union(f,-.466,2.077,.244,.105,'blue')
        # Twin channels run down into the separator below the grated sill.
        for i,x in enumerate([-1.049,-.466]):
            flex([f.p(x,2.077,.28),f.p(x,2.065,.407),f.p(x-.018,1.866,.453),
                  f.p(-.777+.077*i,1.614,.399),f.p(-.949+.139*i,1.379,.372),
                  f.p(-.949+.139*i,1.253,.327),f.p(-.946+.139*i,1.277,.201)],.039,
                 'rubber' if not i else 'titanium',12)
            f.disc((x,2.077,.323),.067,.051,'bright')
        f.plate((-.634,1.216,.188),(.467,.242,.113),'shell',.029,.007)
        for k in range(3):
            f.plate((-.591,1.169+.049*k,.247),(.226,.022,.022),'slate',.007,.002,1)
        f.handhold(-.518,1.438,.257,.196,.089,.015,'orange')
    else:
        for i in range(2):
            soft_case(f,-.763,1.937+i*.546,.382,.839,.476,.254,
                      'quilt' if i else 'pale','indigo','EVA '+str(i+1))
        cargo_drawer(f,-.763,1.338,.316,.915,.446,'GLOVES','linen','bay')
        for i in (-1,1):
            rod(f.p(-.763+.416*i,1.661,.447),f.p(-.763+.416*i,2.813,.447),.021,'titanium')
            for y in [1.671,2.813]:
                f.disc((-.763+i*.416,y,.321),.036,.255,'iron',14)
    # Handles flank the ports and leave space to turn in a pressure suit.
    f.plate((1.053,2.11,.06),(.544,1.91,.163),'shell',.062,.015)
    f.handhold(1.247,2.17,.146,1.526,.108,.023,'orange',vertical=True)
    instrument(f,.972,2.321,.15,2 if right else 1)
    for i in range(8):
        f.plate((.99,1.523+i*.047,.153),(.233,.022,.025),'blue',.009,.002,1)
    f.plate((.312,1.409,.091),(.825,.551,.217),'graphite',.049,.009)
    f.plate((.302,1.411,.202),(.741,.435,.042),'shadow',.024,.007)
    for j in range(9):
        f.plate((.305,1.255+j*.039,.226),(.639,.019,.026),'slate',.008,.002,1)
    f.studs(.305,1.411,.229,.681,.387,.013)
    f.plate((.274,3.044,.05),(.787,.097,.181),'iron',.032,.007)
    f.plate((.284,2.999,.119),(.613,.029,.075),'task',.013,.004)


def outfit(lock):
    ceiling(lock)
    if lock:
        for side in (-1,1):
            decon(wall('x',-side,-1.772,.151*side),side>0)
        return
    berth(wall_face(1,-3.51))
    lockers(wall_face(-1,-3.51))
    equipment_bench(wall_face(1,-1.17))
    import life
    life.galley(wall_face(-1,-1.17))
    life.planter(wall_face(-1,1.17))
    life.sample_return(wall_face(1,1.17))
    life.environmental(wall_face(1,3.51))
    life.field_gear(wall_face(-1,3.51))
    life.endcaps()
