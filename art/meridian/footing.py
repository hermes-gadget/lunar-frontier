"""Three-point power pedestal, fixed optical interlocks and service panel."""
from math import pi,tau,cos,sin
from fabricate import TOP,X,Y,Z,Basis,wall,part,bar,rod,flex
from common import marker,pad,vent
from cold import stencil
from hatches import crest
from yoke import mesh
import blueprint as plan


def legs():
    part('Pedestal')
    TOP.radial((0,0,0),[(.91,.067),(1.031,.143),(1.104,.431),(1.17,.493)],'iron',24)
    TOP.disc((0,0,.13),1.028,.089,'graphite',32,.005)
    for k,(x,y) in enumerate(((-2.03,1.312),(2.03,1.312),(0.,-2.303))):
        pad(x,y,.46,.418)
        a,b=TOP.p(x,y,.49),TOP.p(x*.286,y*.286,.591)
        bar(a,b,.582,.228,'graphite',.045,.011)
        bar(a+Z*.118,b+Z*.118,.406,.076,'perlite',.025,.005)
        for side in (-1,1):
            n=(b-a).cross(Z).normalized()*side
            bar(a+n*.237,b+n*.237,.052,.281,'iron',.01,.003)
        shift=(a-b).normalized()*.421
        rod(a-shift,b+Z*.332,.108,'indigo',16,.002)
        rod(a-shift,b+Z*.227,.063,'satin',16,.002)
        TOP.plate((x,y,.631),(.537,.542,.143),'indigo',.063,.009)
        TOP.plate((x,y,.708),(.431,.448,.046),'bay',.026,.004)
        TOP.studs(x,y,.736,.338,.338,.019,hero=True)
    TOP.plate((0,1.339,.336),(3.981,.338,.271),'graphite',.054,.01)
    TOP.plate((0,1.373,.476),(3.861,.344,.083),'bay',.033,.004)


def status(g):
    """Visible state on labelled front tell-tales and all three side windows."""
    for j,(node,label,glow) in enumerate(plan.STATES):
        q=g.at((j-1)*.408)
        q.plate((0,0,0),(.394,.278,.048),'rubber',.024,.003)
        stencil(q,label,0,-.077,.028,.059,'legend',.221,.153)
        q.plate((0,.047,.024),(.289,.095,.018),'graphite',.017,.002)
        part(node)
        n=j+1
        for i in range(n):
            q.plate(((i-(n-1)*.5)*.246/n,.047,.037),(.205/n,.063,.014),glow,.01,.002,1)
        part('Pedestal')


def sockets(f):
    for k in (-1,1):
        # The outward view has +U toward world -X.
        p=f.at(k*1.1)
        power=k==1
        tone='bay' if power else 'mint'
        p.plate((0,0,.025),(.47,.511,.084),'indigo',.068,.007)
        p.studs(0,0,.069,.38,.419,.014,hero=True)
        p.disc((0,0,.096),.178,.067,'satin',24,.003)
        p.disc((0,0,.124),.153,.073,tone,20,.004)
        p.rim((0,0,.177),.134,.102,.062,'iron',12,.004)
        p.disc((0,0,.18),.11,.036,'rubber',24,.002)
        for i in range(3 if power else 5):
            q=p.at(0,0,0,i*tau/(3 if power else 5)+pi/2)
            q.disc((.056,0,.201),.018 if power else .011,.012,'gilt',10,0)
        p.plate((0,.311,.032),(.469,.124,.067),'power_badge' if power else 'data_badge',.022,.004)
        stencil(p,'POWER' if power else 'DATA',0,.311,.069,.069,'ink',.222,.162)
        p.plate((0,-.354,.021),(.424,.116,.046),'rubber',.021,.002)
        p.stripes(0,-.355,.047,.352,.062,'lane',7)
        p.handhold(k*.337,-.113,.011,.754,.116,.023,'orange',True)


def interface():
    box=TOP.at(0,2.13)
    box.plate((0,0,.126),(3.132,1.027,.252),'iron',.097,.018)
    box.plate((0,0,.274),(2.986,1.073,.121),'bay',.073,.009)
    box.plate((0,0,.948),(3.014,.956,1.326),'indigo',.123,.021,5)
    box.plate((0,0,1.629),(3.123,1.013,.12),'graphite',.077,.01)
    box.plate((0,.049,1.714),(3.047,1.124,.126),'perlite',.078,.012)
    box.plate((0,.423,1.762),(1.643,.387,.079),'slate',.048,.008)
    for k in (-1,1):
        q=wall('x',k,1.501,k*2.117,.932)
        q.plate((0,0,0),(.713,1.084,.063),'perlite',.048,.009)
        stencil(q,'O11',0,.266,.036,.183,'ink',.201,.149)
        q.stripes(0,.067,.039,.509,.054,'bay',7)
        vent(q,0,-.223,.037,.552,.412,5)
        q.studs(0,0,.034,.604,.978,.016,hero=True)
        flex([(1.146*k,1.702,.855),(1.133*k,1.454,.734),
              (.86*k,1.26,.647),(.762*k,.998,.662)],.074,'rubber',12,3)
    # Switchgear, three distinct link states and a guarded physical cut-off.
    face=wall('y',1,2.622,0,1.05)
    face.plate((0,-.087,-.043),(2.841,1.174,.077),'perlite',.067,.008)
    face.plate((0,-.087,.004),(1.529,1.141,.074),'graphite',.059,.006)
    sockets(face)
    g=face.at(0,.268,.054)
    g.plate((0,0,0),(1.383,.373,.074),'coal',.058,.007)
    status(g.at(0,0,.047))
    f=face.at(0,-.046,.056)
    f.plate((0,0,0),(1.379,.207,.068),'rubber',.031,.003)
    stencil(f,'O11 / MERIDIAN',0,0,.037,.09,'legend',.24,.162)
    p=face.at(.491,-.38,.057)
    p.plate((0,0,.011),(.331,.37,.071),'saffron',.034,.004)
    p.disc((0,.028,.047),.115,.056,'coal',24,.004)
    p.disc((0,.028,.084),.073,.074,'brick',20,.004)
    p.disc((0,.028,.124),.091,.048,'carmine',20,.011)
    stencil(p,'STOP',0,.028,.15,.037,'legend',.205,.158)
    for side in (-1,1):
        p.plate((side*.149,.019,.116),(.031,.254,.179),'iron',.014,.003,2)
    f=face.at(-.182,-.377,.064)
    f.plate((0,0,0),(.931,.367,.072),'indigo',.036,.006)
    f.plate((0,.072,.044),(.786,.111,.034),'rubber',.013,.003)
    stencil(f,'OPTICAL BUS',0,.069,.063,.052,'legend',.223,.127)
    for i in range(5):
        q=f.at((i-2)*.159,-.062,.037)
        q.plate((0,0,.014),(.127,.081,.045),'iron',.011,.002)
        q.plate((0,0,.037),(.108,.072,.046),'bay' if i==4 else 'linen',.01,.003)
    f.studs(0,0,.037,.843,.273,.011,hero=True)
    q=face.at(0,.498,.065)
    q.plate((0,0,0),(.757,.066,.072),'rubber',.012,.002)
    q.plate((0,0,.035),(.623,.024,.017),'dim',.009,.002)
    # Flush optical visor on the console. No cone is drawn in the vacuum.
    box.plate((0,.597,1.729),(1.573,.302,.136),'indigo',.054,.005)
    box.plate((0,.654,1.671),(1.361,.157,.059),'rubber',.031,.004)
    for side in (-1,1):
        x=side*1.119
        box.plate((x,.051,1.779),(.597,.739,.026),'indigo',.041,.004)
        box.plate((x,.035,1.794),(.526,.609,.024),'slate',.033,.003)
        box.studs(x,.035,1.807,.449,.528,.011,hero=True)
        box.stripes(x,.041,1.809,.352,.092,'lane',6)
        for i in (-1,1):
            box.line((x-.194,.041+i*.135),(x+.194,.041+i*.135),1.81,.019,'perlite')
    part('DarkMarks')
    box.plate((0,.663,1.644),(1.213,.122,.039),'soft',.022,.003)
    part('Pedestal')


def base():
    TOP.radial((0,0,0),[(1.13,.445),(1.279,.523),(1.343,.618),
                         (1.343,1.571),(1.416,1.643)],'graphite',24)
    for i,(z,h,r,mt) in enumerate(((.57,.122,1.411,'iron'),(.682,.088,1.405,'bay'),
            (1.588,.143,1.431,'indigo'),(1.676,.058,1.424,'satin'),
            (1.751,.119,1.332,'rubber'),(1.844,.092,1.382,'iron'),
            (1.917,.071,1.291,'slate'))):
        TOP.disc((0,0,z),r,h,mt,48,.006)
    TOP.disc((0,0,1.956),1.238,.0198,'iron',48,.002)
    # Converter service covers around the fixed pedestal.
    for i in range(10):
        a=i*tau/10
        q=Basis(TOP.p(1.306*sin(a),-1.306*cos(a),1.153),
                X*cos(a)+Y*sin(a),Z)
        q.plate((0,0,.027),(.741,.81,.113),'indigo',.068,.008)
        if i in (2,4,6,8):
            q.plate((0,0,.083),(.675,.747,.062),'perlite',.055,.004)
            q.studs(0,0,.118,.583,.638,.017,hero=True)
            crest(q,0,.102,.121,.316,'graphite')
            q.stripes(0,-.202,.119,.423,.072,'bay',6)
        else:
            for k in range(-3,4):
                q.plate((k*.079,0,.145),(.019,.55,.138),'iron',.008,.002,1)
            mesh(q.at(0,0,.215),.639,.738)
        q.plate((0,.548,.044),(.382,.087,.071),'bay',.014,.004)
        if i in (0,3,7):
            p=q.at(0,.052,.271)
            p.plate((0,0,0),(.476,.672,.084),'iron',.053,.007)
            p.plate((0,0,.039),(.419,.617,.047),'rubber',.042,.004)
            for j,(node,_,glow) in enumerate(plan.STATES):
                part(node)
                p.plate((0,.179*(1-j),.066),(.302,.121,.033),glow,.031,.004)
            part('Pedestal')
    f=wall('y',-1,1.487,0,1.803)
    f.plate((0,0,-.107),(.831,.142,.367),'indigo',.044,.005)
    f.plate((0,-.059,.016),(.745,.086,.136),'coal',.024,.003)
    part('DarkMarks')
    f.plate((0,-.093,.017),(.673,.044,.081),'soft',.013,.002)
    part('Pedestal')


def build():
    for name,pos in plan.SOCKETS.items():
        marker(name,plan.blender(pos))
    legs()
    base()
    interface()
