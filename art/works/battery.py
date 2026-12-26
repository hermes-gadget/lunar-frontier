"""Reserve DC bank, three front-loading cassettes and a sloped radiator."""
from fieldkit import *

def deck():
    b=Module('BatteryPallet')
    for sx in (-1,1):
        for sy in (-1,1):
            cleat(b,sx*1.175,sy*.693,.207,.209)
    b.box((0,0,.247),(2.788,1.745,.146),'armor',.134,.021)
    b.box((0,0,.423),(2.765,1.751,.21),'ink',.125,.014)
    b.box((0,0,.508),(2.822,1.794,.078),'alloy',.137,.009)
    for sx in (-1,1):
        # Fork pockets face out at both ends.
        for sy in (-1,1):
            f=FRONT if sy==1 else INSIDE
            p=V((sx*.719,sy*.878,.362))
            b.box(p,(.488,.211,.061),'orange',.039,.009,f)
            b.box(local(p,f,0,0,.035),(.394,.14,.027),'seal',.023,.006,f)
            b.box(local(p,f,0,-.051,.041),(.364,.026,.023),'titanium',.008,.004,f)
            for i in (-1,1): b.bolt(local(p,f,i*.217,.051,.037),f[2],.016,'ink')
        x=sx*1.222
        b.box((x,-.019,1.032),(.273,1.53,1.105),'ink',.086,.021)
        b.box((x,.707,1.041),(.212,.173,1.129),'ivory',.051,.015)
        b.box((x,-.717,1.041),(.235,.188,1.122),'ivory',.051,.016)
        for y in (-.529,.502):
            b.box((x,y,1.029),(.301,.152,1.036),'armor',.047,.009)
            for h in (.579,1.446):
                b.box((x,y,h),(.34,.201,.155),'titanium',.055,.011)
                b.bolt((1.396*sx,y,h),X*sx,.035,'alloy',True)
        f=side(sx)
        p=V((1.357*sx,0,1.023))
        b.box(p,(.89,.849,.095),'mist',.108,.015,f)
        b.box(local(p,f,0,.114,.039),(.762,.487,.054),'ink',.064,.011,f)
        for j in range(6):
            b.box(local(p,f,(j-2.5)*.11,.139,.068),(.063,.34,.079),'armor',.013,.007,f)
        b.tag('danger',local(p,f,0,-.235,.052),.675,.124,f)
        # A recessed bronze loop guard protects these side ports in transit.
        for j in range(2):
            p=V((sx*(1.359+j*.054),-.617,.847))
            b.pipe([p,p+Y*.211,p+Y*.266+Z*.219,p+Y*1.024+Z*.219,p+Y*1.132+Z*.392,p+Y*1.281+Z*.392],.026,
                   'brass' if not j else 'ink',.092)
    for j in range(2):
        z=.812+j*.421
        b.shaft((-1.259,-.624,z),(1.259,-.624,z),.091,'brass',18)
        for k in range(6):
            x=(k-2.5)*.394
            b.shaft((x-.036,-.624,z),(x+.036,-.624,z),.126,'titanium',12)
            b.shaft((x,-.66,z),(x,-.79,z),.066,'ink',12)
            b.bolt((x,-.801,z),-Y,.038,'alloy',True)
    b.box((0,-.51,1.001),(2.261,.113,.969),'seal',.038,.017)
    for i in range(3):
        x=(i-1)*.741
        b.box((x,-.589,.993),(.669,.273,.887),'copper',.067,.023)
        b.box((x,-.759,1.023),(.657,.498,.051),'ink',.043,.007,INSIDE)
        vent(b,(x,-.809,1.023),INSIDE,.54,.381,6)
        b.pipe([(x-.193,-.695,1.356),(x-.189,-.832,1.358),(x+.136,-.834,1.359),(x+.239,-.625,1.424)],.022,'orange',.071)
    b.tag('batteryw',(0,.889,.381),.684,.112,FRONT)
    for sx in (-1,1):
        b.beam((1.369*sx,.709,.618),(1.369*sx,.709,1.373),.047,.058,'orange',.009,Y)
        b.pipe([(1.306*sx,.724,1.031),(1.429*sx,.721,1.034),(1.43*sx,.721,1.416),(1.313*sx,.721,1.418)],.034,'orange')
    # Forward face carries the cables. Recesses are keyed for field replacement.
    couple('PowerPort',(-1.221,.985,1.05),FRONT,'power')
    couple('DataPort',(1.221,.985,1.05),FRONT,'data')

def cartridge(i):
    x=(i-1)*.742
    p=V((x,.007,.574))
    b=Module('Cell'+str(i+1),p,motion='Removable service cassette. Withdraw forward with the bank isolated.')
    b.box(p+Z*.415,(.72,1.062,.866),'ink',.092,.021)
    for dx in (-.165,.165):
        b.turn(p+X*dx+Y*.421,Z,[(-.026,.163),(.028,.182,'seal'),(.082,.183,'copper'),
               (.701,.182,'mist'),(.748,.179,'titanium'),(.793,.122,'brass'),(.831,.091,'black')],'armor',20)
        b.shaft(p+X*dx+Y*.387+Z*.818,p+X*dx+Y*.387+Z*.921,.057,'brass',10)
    f=FRONT
    q=p+Y*.611+Z*.421
    b.box(q,(.706,.919,.12),'armor',.08,.014,f)
    b.box(local(q,f,0,.002,.077),(.664,.859,.071),'bone' if i!=1 else 'ivory',.069,.013,f)
    ringposts(b,q+Y*.117,f,.531,.731,.017,True)
    if i!=1:
        b.box(local(q,f,0,0,.116),(.443,.691,.056),'ink',.064,.011,f)
        for j in range(6):
            b.box(local(q,f,(j-2.5)*.056,-.092,.148),(.034,.329,.064),'armor',.009,.005,f)
        b.tag('cell',local(q,f,0,.236,.147),.257,.062,f)
        grip(b,local(q,f,0,.078,.136),f,.294)
    else:
        b.tag('batterybid',local(q,f,0,.123,.116),.396,.303,f)
        b.tag('batterybsub',local(q,f,0,-.128,.116),.39,.061,f)
        grip(b,local(q,f,0,-.269,.119),f,.336)
    for j in (-1,1):
        b.box(local(q,f,j*.269,.0,.127),(.044,.241,.045),'alloy',.012,.006,f)
        b.box(local(q,f,j*.269,.012,.155),(.031,.114,.026),'orange',.009,.004,f)

def control():
    b=Module('ReserveBus')
    b.box((0,-.006,1.52),(2.734,1.727,.216),'ink',.173,.018)
    b.box((0,-.011,1.62),(2.796,1.778,.089),'ivory',.131,.018)
    b.box((0,.85,1.528),(2.288,.196,.096),'armor',.036,.009,FRONT)
    b.box((0,.897,1.528),(1.285,.163,.068),'black',.042,.008,FRONT)
    for j in range(5):
        p=V(((j-2)*.222,.948,1.528))
        b.box(p-Y*.019,(.199,.094,.024),'seal',.016,.004,FRONT)
        lamp=Module('Charge'+str(j+1),p,motion='Toggle visibility from left to right as charge fills.')
        lamp.box(p,(.171,.064,.022),'pilot',.01,.005,FRONT)
    b.tag('dc',(-.854,.905,1.519),.316,.082,FRONT)
    b.tag('active',(.854,.905,1.519),.316,.082,FRONT)
    for x in (-1.197,1.197):
        b.box((x,-.097,1.687),(.229,1.369,.103),'armor',.078,.014)
        for j in (-1,1):
            b.bolt((x,j*.594-.031,1.745),Z,.039,'alloy',True)
        for j in range(9):
            b.box((x,-.061+(j-4)*.109,1.745),(.136,.051,.031),'titanium',.014,.005)
    for x in (-.817,.817):
        b.box((x,.711,1.727),(.339,.21,.12),'ink',.048,.013)
        b.shaft((x,.704,1.723),(x,.704,1.846),.088,'orange',14)
        b.bolt((x,.704,1.847),Z,.051,'alloy',True)
    b.tag('danger',(0,.679,1.668),.923,.171)
    for x in (-.785,.785):
        b.shaft((x-.123,-.586,1.753),(x+.123,-.586,1.753),.094,'titanium',18)
    # Radiator unfolds to expose the blanket-covered high-voltage spine.
    for j in range(3):
        x=(j-1)*.642
        b.box((x,-.037,1.669),(.594,.744,.064),'copper',.061,.012)
        for k in (-1,1):
            b.box((x+k*.15,-.035,1.703),(.051,.686,.021),'ink',.012,.005)
    for j in range(2):
        b.pipe([(-.833,-.51,1.68),(-.864,-.312+j*.425,1.722),(.847,-.312+j*.425,1.722),(.9,-.493,1.679)],.025,
               'brass' if j else 'orange',.086)
    telltale('StatusLamp',(0,-.841,1.508),INSIDE,.454)
    hinge=V((0,-.576,1.894))
    a=Module('Radiator',hinge,rest=(radians(32),0,0),motion={'axis':'X','deployed_deg':32,'stowed_deg':0})
    q=hinge+Y*.561
    a.box(q,(2.052,1.146,.131),'ivory',.098,.017)
    a.box(q+Z*.053,(1.935,1.045,.094),'ink',.078,.013)
    a.box(q-Z*.077,(1.849,1.017,.051),'armor',.061,.011)
    for x in (-.477,.477):
        for j in range(15):
            a.box(q+X*(x+(j-7)*.059)+Z*.133,(.027,.846,.081),'titanium',.01,.004)
        a.box(q+X*x-Z*.101,(.806,.912,.032),'ivory',.064,.009)
        ringposts(a,(x,q.y,1.782),frame(-X,Y),.645,.754,.016,True)
    for x in (-.928,0,.928):
        a.box(q+X*x+Z*.118,(.044,.986,.053),'alloy',.015,.005)
    a.tag('batteryw',(0,q.y+.519,q.z+.103),.687,.067,PLAN)
    a.tag('wingb',(-.477,q.y,1.77),.415,.321,frame(-X,Y))
    a.tag('hot',(.477,q.y,1.77),.448,.093,frame(-X,Y))

def build():
    deck()
    for j in range(3): cartridge(j)
    control()
    return [3,2]
