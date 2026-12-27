"""Care bed, shared table and a second place for the first specialist."""
from math import cos,sin,pi,tau
import forms as k
from forms import F,T,X,Y,Z,P,Basis,box,top,pad,disk,ring,tube,strut,word,paint,path,circle,pilot,cable


def quilt():
    # Stitched cover following the body of the cot. The hem is pinned at
    # the edges in low gravity. Folds follow a gently curved seam.
    import fabricate as fab
    def point(x,a):
        t=abs(a)
        d=.476*sin(a*1.41)
        ridge=.015*cos(19*x+.8*sin(5*d))+.006*sin(31*x-2*d)
        h=.841-.011*a*a-.195*pow(t,11)+ridge
        return P(.312+x*.698+.013*cos(8*d),h,d)
    rows,cols=(34,24) if k.high else (14,12)
    last=None
    for j in range(rows+1):
        x=-1+2*j/rows
        strip=fab.ACTIVE.loop([point(x,1-2*i/cols) for i in range(cols+1)])
        if last:
            for i in range(cols):
                m='indigo' if j>2 else 'quilt' if j==2 else 'sheet'
                fab.ACTIVE.face([last[i],strip[i],strip[i+1],last[i+1]],m,True)
        last=strip
    if k.high:
        for x in [-.88,-.63,-.28,.06,.4,.74,.98]:
            fab.hose([point(x,-1+i/12)+.001*Z for i in range(25)],.003,'grip',6)
        for s in (-1,1):
            fab.hose([point(-1+i/17,s) for i in range(35)],.008,'pale',6)
    # A rolled warm blanket with a woven strap.
    tube((.804,.918,-.306),(.804,.918,.306),.093,'pale',24)
    tube((.804,.918,.307),(.804,.918,.311),.071,'grip')
    tube((.804,.918,.312),(.804,.918,.314),.055,'pale')
    tube((.804,.918,-.027),(.804,.918,.027),.097,'quilt',24)


def clinic():
    top(0,.106,0,1.884,.762,.118,'graphite',.13)
    for x in (-.788,.788):
        for d in (-.257,.257):k.adjustable_foot(x,.124,d)
    # Opposing lift links under a fixed treatment bed.
    for d in (-.292,.292):
        for sign in [-1,1]:strut((-.682*sign,.162,d+.029*sign),(.682*sign,.483,d+.029*sign),.052,.082,'shell')
        tube((0,.322,d-.079),(0,.322,d+.079),.082,'iron')
    disk(F,(0,.322,.377),.055,.017,'mint')
    top(.023,.494,0,2.162,.923,.104,'blue',.112,.015)
    top(.023,.556,0,2.181,.924,.048,'mint',.115)
    top(.023,.648,0,2.149,.893,.156,'sheet',.155,.061)
    top(0,.743,0,2.022,.856,.062,'pale',.136,.024)
    # Preserve the pillowed profile even on Low, where the hard-surface
    # pieces use chamfers instead of bevels.
    T.plate((-.719,0,.817),(.468,.713,.148),'sheet',.134,.066,3 if k.high else 2)
    box(-1.039,.627,0,.125,.728,.917,'shell',.063,.011)
    box(-1.035,.791,.452,.109,.263,.027,'mint')
    quilt()
    for s in (-1,1):
        d=.467*s
        cable([(-.879,.502,d),(-.879,.736,d),(-.838,.779,d),(-.549,.779,d),(-.506,.736,d),(-.506,.506,d)],.024,'bright')
        tube((-.808,.779,d),(-.591,.779,d),.03,'mint')
    # The bearer straps share the owner's accent colour with the roll.
    tube((.804,.918,-.018),(.804,.918,.018),.099,'orange',24)
    box(.048,.525,.464,.58,.088,.034,'shell')
    box(.113,.528,.481,.398,.024,.008,'aqua')
    pilot(-.103,.521,.479,'CARE')
    # Diagnostic display and coiled lead at the head, clear of the pillow.
    box(-.758,1.065,-.371,.071,.639,.086,'iron')
    sc=Basis(P(-.733,1.291,-.259),-X,Z-Y*.103)
    k.screen(sc,.64,.381)
    word(sc,'VITAL',-.195,.123,.045,.036,'aqua')
    path(sc,[(-.263,.016),(-.18,.016),(-.163,.039),(-.14,.016),(-.119,.016),(-.096,-.018),
             (-.079,.08),(-.062,-.06),(-.043,.018),(.014,.018),(.04,.048),(.066,.018),(.258,.018)],.047,.007,'aqua')
    for i in range(11):paint(sc,-.24+i*.047,-.1,.046,.034,.022,'dim' if i>7 else 'gold')
    if k.high:
        cable([(-.509,1.155,-.251),(-.425,1.096,-.262),(-.377,.914,-.262),(-.421,.832,-.213),(-.462,.791,-.204)],.009,'graphite')
    # Buckled field bag clipped to the foot of the cot.
    box(.765,.321,.26,.53,.32,.292,'canvas',.061,.021)
    for x in (.594,.936):
        box(x,.322,.402,.052,.314,.03,'grip')
        box(x,.322,.419,.034,.309,.008,'orange',.006)
    box(.765,.322,.409,.247,.107,.012,'sheet',.018)
    word(F,'MED',.765,.322,.417,.057,'rescue')
    for x in (-.678,-.496):
        disk(T,(x,-.177,.321),.078,.279,'bright')
        disk(T,(x,-.177,.439),.08,.046,'mint')
    if k.high:
        cable([(.58,.38,.406),(.67,.407,.46),(.873,.407,.46),(.951,.38,.406)],.012,'rubber')


def bowl(x,d):
    # Captive mixing bowl on a warming ring.
    disk(T,(x,-d,.753),.141,.011,'blue')
    T.radial((x,-d,.754),[(.077,0),(.128,.066),(.129,.08),(.12,.084),(.111,.072)],'shell',28 if k.high else 12)
    disk(T,(x,-d,.82),.109,.016,'thermal',18)
    for j in range(12 if k.high else 5):
        a=j*2.43
        r=.083*sin(j*.87)
        x1=x+r*sin(a)
        d1=d+r*cos(a)
        top(x1,.83+.002*(j%4),d1,.032,.024,.015,('sage','sheet','saffron','bay')[j%4],.008)
    for j in range(3):top(x+.048*j-.052,.763,d+.196,.036,.046,.027,'quilt',.011)


def tray(x,d,side):
    f=T.at(x,-d,.728,pi if side<0 else 0)
    pad(f,(0,0,0),(.559,.492,.027),'iron',.066,.003)
    pad(f,(0,0,.014),(.536,.471,.009),'seal',.056,.002)
    bowl(x-.062*side,d-.036*side)
    pad(f,(.169,0,.033),(.112,.344,.031),'pale',.021)
    pad(f,(.169,0,.051),(.114,.053,.017),'quilt',.004)
    pad(f,(.169,-.021,.066),(.02,.213,.01),'bright',.008)
    disk(f,(.169,.101,.07),.033,.014,'bright',14)
    if k.high:
        disk(f,(.169,.101,.079),.026,.004,'iron',14)


def guest():
    tray(.448,-.132,-1)
    k.beverage(.821,-.176,.716,'mint','INEZ')


def mess():
    for x in (-.646,.646):
        # Cantilevered benches connect to a single bolted trestle at each end.
        top(x,.075,0,.176,1.38,.128,'graphite',.049)
        box(x,.394,0,.123,.634,.162,'shell',.036)
        for side in (-1,1):
            strut((x,.118,.423*side),(x,.37,.597*side),.089,.072,'orange')
            strut((x,.445,0),(x,.681,.28*side),.052,.053,'iron')
    for side in (-1,1):
        d=.602*side
        top(0,.36,d,1.864,.25,.058,'blue',.053)
        for x in (-.454,.454):top(x,.424,d,.864,.276,.099,'indigo',.076,.033)
        box(0,.372,.728*side,1.742,.012,.009,'orange')
        if k.high:
            for x in (-.454,.454):top(x,.473,d,.783,.183,.009,'grip',.054)
    box(0,.618,0,1.538,.074,.259,'graphite')
    top(0,.659,0,1.977,.894,.067,'blue',.197,.013)
    top(0,.686,0,1.984,.901,.022,'orange',.204,.004)
    top(0,.703,0,1.971,.884,.025,'linen',.19,.004)
    box(0,.664,.447,.993,.015,.008,'soft')
    pilot(.334,.66,.449,'WARM')
    tray(-.447,.12,1)
    k.beverage(-.824,.144,.716,'bay','EVA')
    # Insulated serving tin, nested cutlery and a crew recipe pad.
    disk(T,(0,0,.784),.112,.135,'shell',28)
    disk(T,(0,0,.845),.118,.055,'bright',28)
    disk(T,(0,0,.879),.066,.032,'orange',18)
    top(-.322,.726,-.26,.257,.226,.021,'blue',.009)
    top(-.324,.741,-.26,.24,.197,.011,'sheet',.008)
    if k.high:
        word(T,'LUNCH',-.332,.317,.748,.03,'blue')
        for i in range(4):paint(T,-.336,.278-.026*i,.748,.17 if i!=2 else .13,.009,'slate')
        tube((-.254,.755,-.316),(-.237,.755,-.183),.006,'rescue')
    for i,m in enumerate(('saffron','ink')):
        x=-.041+.082*i
        disk(T,(x,-.22,.769),.034,.105,'pale',14)
        disk(T,(x,-.22,.823),.036,.029,m,14)
