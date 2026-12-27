"""Service station, sealed assay, and polar survey instrument."""
from math import sin,cos,pi,tau
import forms as k
from forms import F,T,X,Y,Z,P,Basis,box,top,pad,disk,ring,tube,strut,word,paint,path,circle,pilot,cable


def toolrail():
    box(0,1.17,-.329,1.84,.55,.081,'shell',.049,.01)
    box(0,1.174,-.286,1.774,.504,.018,'blue',.036)
    box(0,1.424,-.264,1.788,.043,.053,'orange',.009)
    if k.high:
        for x in range(-16,17):
            for j in range(7):
                circle(F,x*.052,1.005+.053*j,-.276,.007,'rubber',7)
        F.studs(0,1.17,-.276,1.72,.448,.012)
    for i,x in enumerate([-.764,-.625,-.486]):
        # Forged combination spanners with different jaw widths.
        h=1.315
        r=.05-.005*i
        foot=1.01+.033*i
        box(x,(foot+h)*.5,-.235,r*.61,h-foot,.021,'bright',.011)
        ring(F,(x,foot,-.235),r*.8,r*.45,.024,'bright',16)
        disk(F,(x,h,-.253),.012,.052,'orange',12)
        for s in (-1,1):
            strut((x,h-r,-.235),(x+s*r*.82,h-r*.18,-.235),.022,.017,'bright')
            strut((x+s*r*.82,h-r*.18,-.235),(x+s*r*.83,h+r*.68,-.235),.023,.017,'bright')
        if k.high:box(x,(foot+h)*.5,-.224,.011,(h-foot)*.48,.003,'iron')
    x=-.274
    for s in (-1,1):
        cable([(x+s*.06,1.,-.231),(x+s*.046,1.12,-.231),(x,1.196,-.231)],.019,'orange')
        strut((x,1.196,-.23),(x-s*.022,1.314,-.23),.023,.024,'bright')
    disk(F,(x,1.195,-.232),.036,.039,'iron')
    disk(F,(x,1.195,-.209),.018,.009,'bright')
    for i in range(4):
        x=-.06+i*.071
        tube((x,1.014,-.238),(x,1.347-i*.028,-.238),.012,'bright',9)
        tube((x,.982,-.238),(x,1.122,-.238),.029,'orange' if i<2 else 'mint',10)
        if k.high:
            for j in range(3):
                disk(T,(x,.238,1.011+j*.023),.03,.012,'graphite',12)
    box(.044,1.163,-.229,.34,.035,.094,'iron')
    # Elastic loom and two cinch tabs.
    for i in range(2 if k.high else 1):
        ring(F,(.408,1.174,-.239+.023*i),.156,.13,.023,'saffron',32)
    box(.412,1.323,-.237,.043,.099,.111,'rubber')
    box(.412,1.028,-.21,.043,.061,.07,'rubber')
    box(.721,1.23,-.237,.199,.31,.086,'shell')
    for j in range(4):paint(F,.722,1.14+j*.024,-.192,.14,.011,'graphite')
    word(F,'W01',.719,1.31,-.192,.049,'blue')


def rotor():
    # Split-open wheel motor on a pair of rubber test saddles.
    for x in (-.298,.132):
        top(x,.939,.146,.114,.283,.044,'bright',.018)
        for d in (.055,.237):
            top(x,.981,d,.078,.077,.087,'graphite',.008)
    h,d=1.072,.146
    tube((-.48,h,d),(.348,h,d),.037,'bright')
    for x in (-.29,.13):
        tube((x-.042,h,d),(x+.042,h,d),.144,'blue',24)
        tube((x-.017,h,d),(x+.017,h,d),.15,'orange',24)
    tube((-.264,h,d),(.097,h,d),.102,'iron',20)
    for j in range(9):
        a=j*tau/9
        y=h+.093*sin(a)
        z=d+.093*cos(a)
        tube((-.249,y,z),(.089,y,z),.031,'brass',10)
    if k.high:
        for x in (-.223,-.059,.055):tube((x,h,d),(x+.012,h,d),.125,'rubber',20)
        for x in (-.385,.197):tube((x,h,d),(x+.058,h,d),.079,'bright',20)


def service():
    for x in (-.819,-.461,.851):
        for d in (-.235,.222):k.adjustable_foot(x,.138,d)
    box(-.64,.463,-.012,.563,.735,.62,'graphite',.04)
    for i in range(4):k.drawer(-.64,.229+i*.166,.303,.516,.151,'orange' if i==3 else 'shell','bright')
    for d in (-.221,.209):
        strut((.865,.114,d),(.762,.84,d),.063,.092,'shell')
        strut((.854,.123,d),(.543,.839,d),.041,.047,'iron')
    box(.853,.128,-.012,.102,.049,.547,'blue')
    box(.123,.269,-.25,1.45,.118,.08,'blue')
    box(0,.827,0,1.947,.105,.756,'graphite',.029,.005)
    top(0,.887,0,1.984,.783,.047,'shell',.05,.005)
    box(0,.851,.376,1.91,.034,.017,'orange',.009)
    pilot(.682,.831,.379,'SERVICE')
    top(-.067,.914,.119,1.084,.497,.009,'grip',.02,.001)
    if k.high:
        for i in range(19):
            paint(T,-.514+i*.05,-.115,.919,.0015,.43,'slate')
        for i in range(9):paint(T,-.067,.084-.05*i,.919,1.03,.0015,'slate')
        for x in (-.867,.876):
            for d in (-.296,.292):T.stud(x,d,.91,.014)
    toolrail()
    rotor()
    # Counterbalanced lamp with broad task head and two offset links.
    disk(T,(.797,.059,.942),.098,.067,'blue')
    for a,b in [((.798,.96,-.05),(.683,1.344,.081)),((.683,1.344,.081),(.353,1.399,.107))]:
        for s in (-.022,.022):strut((a[0],a[1]+s,a[2]),(b[0],b[1]+s,b[2]),.02,.022,'bright')
        disk(F,b,.049,.086,'graphite')
        disk(F,(b[0],b[1],b[2]+.046),.025,.01,'orange')
    top(.267,1.399,.11,.427,.159,.069,'shell',.068)
    top(.267,1.363,.11,.392,.137,.019,'task',.057,.002)
    top(.267,1.439,.11,.23,.117,.029,'blue')
    if k.high:
        cable([(.815,.951,-.092),(.84,1.039,-.071),(.716,1.374,.023),(.655,1.405,.045),(.414,1.44,.078)],.009,'rubber')
    # Shallow parts bin, hand driver and ferrules still beside the motor.
    top(.692,.924,.223,.342,.206,.026,'blue')
    top(.692,.94,.223,.317,.178,.009,'rubber')
    for i in range(3):
        x=.567+i*.055
        if k.high:ring(T,(x,-.223,.958),.024,.013,.028,'bright',8)
    top(.774,.969,.219,.126,.144,.053,'orange')
    top(-.774,.927,.088,.251,.404,.035,'linen')
    top(-.774,.946,.088,.231,.381,.009,'sheet')
    word(T,'W01',-.782,.044,.952,.037,'blue')
    for j in range(7):paint(T,-.788,-.02-j*.028,.953,.152 if j%4 else .095,.009,'slate')
    if k.high:
        tube((-.678,.958,-.029),(-.686,.958,.195),.01,'rescue')


def specimen():
    # A small, faced sample with a different fracture pattern on each layer.
    from fabricate import connect
    import fabricate
    old=None
    for j,(r,h) in enumerate([(.09,1.026),(.137,1.083),(.099,1.218),(.052,1.259)]):
        layer=[]
        for i in range(9):
            a=(i+.24*(j%2))*tau/9
            dr=r*(1+.123*sin(4*i+2*j))
            layer.append(P(-.653+dr*cos(a),h+.027*sin(i*3+j),-.033-dr*sin(a)))
        loop=fabricate.ACTIVE.loop(layer)
        if old:connect(old,loop,'slate' if j!=2 else 'blue')
        else:fabricate.ACTIVE.face(loop[::-1],'blue')
        old=loop
    fabricate.ACTIVE.face(old,'shadow')
    for a,b in [((-.62,1.102,.037),(-.577,1.222,.076)),((-.65,1.139,.065),(-.682,1.238,.054))]:
        tube(a,b,.018,'brass',6)


def chamber():
    for h,r,t,m in [(.934,.256,.094,'blue'),(.986,.23,.037,'bright'),(1.013,.206,.031,'aqua'),
                    (1.031,.193,.016,'iron'),(1.36,.205,.021,'aqua'),(1.395,.22,.058,'shell'),
                    (1.431,.194,.023,'iron'),(1.496,.098,.108,'shell'),(1.558,.06,.022,'mint')]:
        disk(T,(-.653,.033,h),r,t,m,32)
    for s in (-1,1):
        x=-.653+s*.207
        tube((x,.953,-.033),(x,1.411,-.033),.028,'bright')
        tube((x,1.097,-.033),(x,1.277,-.033),.033,'blue')
        cable([(x,1.376,-.033),(x,1.481,-.033),(-.653+s*.176,1.51,-.033),(-.653,1.51,-.033)],.013,'brass')
    if k.high:
        disk(T,(-.653,.033,1.183),.18,.343,'pane',36)
        for i in range(11):
            angle=tau*i/11
            T.stud(-.653+.217*cos(angle),.033+.217*sin(angle),1.005,.008)
    specimen()
    box(-.653,.96,.207,.21,.069,.044,'graphite')
    word(F,'CORE 06',-.653,.96,.23,.025)
    for side in (-1,1):
        box(-.653+side*.162,.959,.16,.044,.071,.043,'orange',.008)


def microscope():
    # Annular light, stage and bent binocular head.
    top(-.097,.92,.046,.424,.45,.073,'shell',.055,.01)
    disk(T,(-.097,-.051,.974),.118,.038,'rubber')
    disk(T,(-.097,-.051,.997),.087,.014,'aqua')
    top(-.091,1.009,.052,.14,.067,.014,'shadow',.006)
    strut((-.097,.965,-.118),(-.097,1.259,-.177),.126,.098,'blue')
    strut((-.097,1.25,-.171),(-.097,1.341,.039),.124,.139,'shell')
    for s in (-1,1):
        tube((-.097+s*.064,1.147,-.149),(-.097+s*.118,1.147,-.149),.056,'rubber')
        tube((-.097+s*.115,1.147,-.149),(-.097+s*.124,1.147,-.149),.034,'bright')
    tube((-.097,1.316,.037),(-.097,1.208,.037),.089,'graphite')
    disk(T,(-.097,-.037,1.204),.097,.028,'bright')
    for i in range(3):
        a=i*tau/3
        tube((-.097+.062*sin(a),1.2,.037+.061*cos(a)),(-.097+.068*sin(a),1.098+.02*i,.037+.069*cos(a)),.029,'iron')
    box(-.097,1.356,.056,.199,.11,.136,'shell',.039)
    for x in (-.145,-.049):
        tube((x,1.375,.107),(x,1.472,.202),.039,'blue')
        tube((x,1.44,.17),(x,1.507,.231),.043,'rubber',20)
        tube((x,1.46,.188),(x,1.472,.199),.046,'bright')
        tube((x,1.506,.231),(x,1.512,.237),.026,'visor')
    if k.high:
        cable([(-.076,1.284,-.142),(-.028,1.207,-.21),(.063,1.063,-.209),(.097,.927,-.303),(.246,.898,-.35)],.012,'rubber')


def lab():
    top(0,.097,-.027,1.864,.735,.172,'graphite',.077,.015)
    for s in (-1,1):
        x=s*.473
        box(x,.483,-.024,.928,.709,.735,'shell',.074,.018)
        box(x,.488,.344,.849,.61,.029,'blue',.042)
        if s<0:
            for j in range(3):k.drawer(x,.302+.192*j,.36,.81,.176,'linen','mint')
        else:
            for j in (-1,1):
                box(x+j*.201,.49,.369,.388,.577,.03,'linen',.035)
                box(x+j*.069,.489,.393,.037,.266,.022,'mint')
                if k.high:
                    for u in range(6):paint(F,x+j*.231,.305+.024*u,.385,.186,.008,'slate')
    top(0,.812,0,1.965,.853,.079,'blue',.059)
    top(0,.87,0,1.978,.877,.053,'shell',.063,.008)
    box(-.092,.82,.428,1.647,.009,.008,'aqua',.002,.001)
    pilot(-.637,.808,.43,'ASSAY')
    box(0,.968,-.397,1.896,.182,.055,'mint',.036)
    chamber()
    microscope()
    box(.552,1.099,-.292,.122,.408,.065,'bright')
    sc=Basis(P(.552,1.328,-.221),-X,Z-Y*.115)
    k.screen(sc,.714,.445)
    for i in range(-3,4):paint(sc,i*.086,0,.0449,.0019,.268,'dim')
    for j in range(-2,3):paint(sc,0,.052*j,.045,.578,.0019,'dim')
    points=[(-.289,-.074),(-.22,-.044),(-.198,-.052),(-.174,.045),(-.142,-.071),
            (-.058,-.033),(-.032,.116),(-.019,.096),(.013,-.071),(.088,-.048),
            (.102,.01),(.115,-.039),(.164,-.019),(.181,.064),(.203,-.037),(.293,-.055)]
    path(sc,points,.0456,.006,'aqua')
    word(sc,'SPECTRUM',-.173,.156,.0459,.03,'aqua')
    for i in range(3):paint(sc,.14+i*.066,.158,.0459,.055,.024,'gold' if i==1 else 'dim')
    for i in range(16):paint(sc,-.281+i*.037,-.14,.046,.026,.009*(1+i%4),'mint')
    # A rack of short sealed sample tubes under the chart.
    top(.55,.924,.114,.65,.214,.059,'blue')
    top(.55,1.022,.114,.632,.163,.026,'bright')
    for x in (.27,.832):tube((x,.929,.114),(x,1.021,.114),.017,'iron')
    for i,m in enumerate(['mint','saffron','orange','blue','orange','mint']):
        x=.322+i*.091
        disk(T,(x,-.114,1.035),.035,.178,'pale',16)
        disk(T,(x,-.114,1.129),.039,.039,m,16)
        if k.high:disk(T,(x,-.114,1.077),.036,.029,'white',14)
    top(.107,.905,.344,.467,.139,.019,'indigo',.022)
    if k.high:
        tube((-.052,.923,.349),(.228,.923,.335),.012,'bright')
        tube((.139,.923,.34),(.202,.923,.338),.015,'mint')


def contour(face):
    # Survey calibration chart engraved on an emissive phosphor layer.
    for j in range(-3,4):
        for x in (-.344,.344):paint(face,x,j*.047,.045,.025 if j%2==0 else .013,.004,'dim')
    for i in range(1,8 if k.high else 6):
        line=[]
        n=44 if k.high else 23
        for j in range(n+1):
            a=tau*j/n
            size=(.16+.098*i)*(1+.18*sin(3*a+i*.16)+.074*cos(6*a)+.065*sin(7*a-.1*i))
            line.append((-.023+.305*cos(a)*size,-.006+.17*sin(a)*size))
        path(face,line,.045+i*.00015,.0034,'aqua' if i in [1,4,7] else 'dim')
    for a,b in [((-.113,-.006),(.063,-.006)),((-.023,-.081),(-.023,.067))]:face.line(a,b,.0466,.005,'gold')
    word(face,'POLAR',-.269,.187,.0469,.034,'aqua')
    word(face,'N',.306,.18,.0469,.038,'gold')
    for i in range(6):paint(face,-.328+i*.027,-.184,.0467,.021,.009,'aqua' if i%2 else 'dim')


def survey():
    top(0,.097,-.009,1.169,.631,.143,'blue',.138,.024)
    for s in (-1,1):
        x=.436*s
        for d in (-.238,.219):k.adjustable_foot(x,.113,d)
        strut((x,.114,-.004),(.258*s,.755,-.033),.368,.128,'shell')
        strut((.324*s,.18,.04),(.152*s,.75,.04),.18,.048,'orange')
        tube((x,.172,-.135),(.626*s,.812,-.172),.035,'iron')
        tube((x,.172,.144),(.626*s,.812,.186),.034,'bright')
    box(0,.501,-.16,.477,.512,.112,'graphite',.05)
    top(0,.788,0,1.542,.657,.154,'blue',.093)
    top(0,.864,0,1.565,.723,.069,'shell',.109,.011)
    pilot(-.422,.797,.338,'SURVEY')
    box(.18,.853,.356,.695,.012,.012,'aqua')
    for x in (-.438,.474):
        box(x,1.12,-.297,.081,.634,.084,'iron')
        box(x,.986,-.243,.112,.196,.136,'blue')
    left=Basis(P(-.278,1.303,-.191),-X,Z-Y*.19)
    k.screen(left,.808,.519)
    contour(left)
    right=Basis(P(.463,1.282,-.153),-X*.966+Y*.259,Z)
    k.screen(right,.571,.492)
    for i in range(3):
        a=i*.37-.45
        f=right.at(-.032,0,0,a)
        n=38 if k.high else 20
        path(f,[(.175*cos(tau*j/n),(.055+i*.027)*sin(tau*j/n)) for j in range(n+1)],.045+i*.0006,.005,'dim' if i!=1 else 'gold')
    circle(right,-.032,0,.0466,.044,'aqua',20)
    circle(right,-.042,.007,.047,.039,'blue',20)
    word(right,'TRACK',-.139,.163,.046,.03,'aqua')
    for j in range(8):paint(right,.19,j*.034-.12,.046,.045,.023,'aqua' if j<6 else 'dim')
    # Dual eyecups on a swivel rangefinder and the operator's trackball.
    top(-.516,.921,.061,.302,.31,.051,'graphite',.067)
    disk(T,(-.516,-.062,.986),.106,.109,'iron')
    box(-.516,1.041,.056,.282,.102,.141,'orange',.049)
    for x in (-.576,-.456):
        tube((x,1.045,.083),(x,1.119,.221),.049,'blue')
        tube((x,1.088,.163),(x,1.099,.184),.05,'bright')
        k.optic(F,x,1.123,.214,.057)
    top(.477,.918,.139,.403,.33,.037,'graphite',.05)
    ring(T,(.419,-.161,.939),.101,.084,.023,'bright')
    T.radial((.419,-.161,.938),[(.081*cos(i*.36),.081*sin(i*.36)) for i in range(5)],'orange',18 if k.high else 9)
    for j in range(3):top(.596,.952,.06+j*.088,.061,.046,.034,'mint' if j==1 else 'slate',.009)
    top(-.046,.919,.141,.522,.263,.037,'ink',.023)
    for x in range(8):
        for j in range(4):
            px=-.258+.06*x
            m='mint' if x==7 else 'shadow' if j==3 else 'slate'
            if k.high:top(px,.948,.054+j*.055,.051,.043,.023,m,.006)
            else:paint(T,px,-.054-j*.055,.939,.05,.042,m)
    if k.high:
        cable([(.384,.824,-.302),(.164,.664,-.313),(.126,.385,-.257),(.169,.138,-.22)],.014,'rubber')
        for i in range(6):
            x=-.227+i*.08
            disk(T,(x,.107,.938),.03,.075,'iron')
            paint(T,x,.116,.977,.004,.031,'white')
