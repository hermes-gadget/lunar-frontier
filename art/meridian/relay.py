"""Orbital utility. A long-span twin blanket bus and a steered optical terminal."""
from math import sin,cos,pi
from fabricate import TOP,part,rod,bar,wall
from cold import stencil
from common import moving,marker
import blueprint as plan


def blanket(f,bay):
    """One contiguous optical surface. Electrical tracks share wafer edges."""
    def panel(x0,y0,x1,y1,material):
        f.ink([(x0,y0),(x1,y0),(x1,y1),(x0,y1)],.053,material)
    w,h=.581,.523
    for i in range(7):
        u=(i-3)*w
        panel(u-.0175,-4*h-.018,u+.0175,4*h+.018,
              'coal' if i not in (1,5) else 'contact')
    for col in range(6):
        u=(col-2.5)*w
        for j in range(9):
            v=(j-4)*h
            panel(u-.273,v-.018,u+.273,v+.018,'coal')
        for row in range(8):
            v=(row-3.5)*h
            panel(u-.273,v-.2435,u+.273,v+.2435,
                  'solar' if (bay+col+row*5)%7 else 'solar2')


def array(side):
    anchor=side*plan.WING_X
    key='StarboardWing' if side>0 else 'PortWing'
    moving(key,(anchor,0.,0.),'Absolute local X roll about the solar wing spar.')
    g=wall('x',side,plan.WING_X)
    g.disc((0,0,.187),.237,.371,'satin',16,.026)
    g.disc((0,0,.284),.279,.103,'goldfoil',16,.011)
    g.disc((0,0,9.764),.122,19.128,'iron',10,0)
    for i in range(5):
        x0=2.877+3.717*(i+.5)
        for h in (-1,1):
            x=side*x0
            f=wall('y',1,0,-x,h*2.427)
            f.frame((0,0,0),(3.624,4.357,.151),(3.507,4.205),'satin',.066,.017,.004,1)
            blanket(f,i)
            for j in (-1,1):
                q=f.at(.987*j,-2.203*h)
                q.plate((0,0,0),(.134,.36,.142),'goldfoil',.026,.003,1)
            back=wall('y',-1,0,x,h*2.427)
            back.plate((0,0,.062),(3.53,4.261,.07),'indigo',.045,.003,1)
            for k in (-1,1):
                back.line((1.694*k,2.097),(-1.694*k,-2.097),.111,.082,'satin')
        tip=wall('x',side,x0+1.829)
        tip.disc((0,0,0),.191,.191,'perlite',12,.008)
    g.disc((0,0,19.101),.183,.203,'goldfoil',10,0)


def spine():
    part('Truss')
    TOP.plate((0,-.113,0),(3.267,2.738,3.471),'indigo',.277,.039,3)
    for i in (-1,1):
        f=wall('x',i,1.597)
        f.plate((0,0,.03),(2.327,2.937,.17),'goldfoil',.163,.017,2)
        f.disc((0,0,.217),.711,.407,'iron',20,.034)
        f.disc((0,0,.433),.681,.111,'perlite',16,.013)
        f.disc((0,0,.607),.412,.397,'coal',16,.013)
        f.disc((0,0,.821),.35,.104,'satin',20,.012)
        for side in (-1,1):
            f.plate((0,1.086*side,.107),(1.887,.549,.104),'slate',.057,.006,2)
            f.plate((0,1.086*side,.161),(1.681,.306,.037),'perlite',.04,.003,2)
        p=wall('y',1,1.183,1.231*i)
        p.plate((0,0,.089),(.682,3.237,.361),'perlite',.076,.014)
        for j in (-1,1):
            q=p.at(0,1.105*j,.201)
            q.plate((0,0,.081),(.479,.793,.175),'goldfoil',.056,.007,2)
            q.disc((0,0,.189),.186,.134,'graphite',16,.012)
            q.disc((0,0,.249),.119,.068,'opticdark',16,.006)
            q.rim((0,0,.271),.111,.084,.037,'satin',16,.003)
        p.plate((0,0,.28),(.515,.829,.023),'coal',.047,.002)
        p.stripes(0,0,.294,.373,.649,'bay',4)
    front=wall('y',1)
    front.plate((0,0,1.279),(2.01,3.26,.211),'goldfoil',.114,.011)
    front.disc((0,0,1.492),1.09,.312,'graphite',32,.021)
    front.disc((0,0,1.683),.937,.187,'perlite',32,.014)
    front.rim((0,0,1.941),.77,.526,.364,'goldfoil',32,.009)
    front.rim((0,0,2.141),.683,.467,.167,'iron',32,.007)
    front.plate((0,1.342,1.419),(1.517,.393,.138),'coal',.037,.004)
    stencil(front,'MERIDIAN',0,1.341,1.493,.176,'white',.254)
    back=wall('y',-1)
    back.plate((0,0,1.51),(2.961,3.223,.25),'perlite',.187,.022)
    back.disc((0,0,1.691),1.137,.191,'goldfoil',24,.013)
    back.rim((0,0,1.843),1.092,.977,.192,'iron',24,.011)
    back.disc((0,0,1.781),.974,.136,'coal',24,.005)
    for h in (-1,1):
        for k in (-1,1):
            p=back.at(.421*h,.421*k,1.812)
            p.radial((0,0,0),[(.287,0),(.309,.241),(.347,.302)],'slate',16)
            p.disc((0,0,.303),.299,.006,'rubber',16,0)
            p.rim((0,0,.324),.246,.207,.074,'satin',16,.005)
            q=back.at(1.183*h,1.286*k,1.673)
            q.disc((0,0,.067),.211,.268,'iron',12,.016)
            q.disc((0,0,.23),.163,.214,'coal',12,.008)


def radiators():
    """Split white radiators, edge pipes and a darker shadow-side coating."""
    for k in (-1,1):
        for side in (-1,1):
            p=TOP.at(.839*side,-.853,4.025*k)
            f=wall('y',1,-.853,-.839*side,4.025*k)
            f.plate((0,0,0),(1.513,3.749,.168),'perlite',.163,.013,2)
            for j in range(6):
                q=f.at(0,(j-2.5)*.58)
                q.plate((0,0,.077),(1.352,.537,.03),'linen',.024,.002,1)
                q.line((-.582,0),(.582,0),.094,.027,'slate')
            for j in (-1,1):
                a=p.p(j*.716,.119,-2.474*k)
                b=p.p(j*.716,.119,1.787*k)
                rod(a,b,.044,'copper',8,0)
                a=p.p(j*.499,0,-2.519*k)
                b=p.p(j*.499,0,-1.361*k)
                bar(a,b,.137,.143,'iron',.019,.004)
            for j in (-1,1):
                f.plate((0,1.74*j,-.089),(1.48,.084,.187),'iron',.019,.003,1)
        p=TOP.at(0,-.831,5.868*k)
        p.plate((0,0,0),(3.267,.491,.159),'graphite',.047,.005)
        for j in (-1,1):
            p.plate((1.554*j,0,0),(.223,.506,.181),'goldfoil',.038,.004)


def optic():
    pivot=-plan.OPTIC_Z
    moving('Steering',(0.,pivot,0.),'Tip optical axis from local -Z through 22 degrees both ways.')
    p=wall('y',1,pivot)
    profile=[(.431*sin(a*pi/18),-.431*cos(a*pi/18)) for a in range(1,18)]
    p.radial((0,0,0),profile,'iron',32)
    p.radial((0,0,0),[(.323,.267),(.441,.482),(.597,.616),(.812,.837),
                      (.844,1.226),(.979,1.347)],'perlite',36)
    p.rim((0,0,.902),.88,.774,.178,'goldfoil',36,.007)
    p.rim((0,0,1.286),.989,.815,.153,'graphite',36,.007)
    p.rim((0,0,1.512),1.067,.823,.339,'iron',36,.011)
    p.rim((0,0,1.692),1.038,.932,.114,'perlite',36,.009)
    p.disc((0,0,1.433),.837,.179,'coal',36,.009)
    p.rim((0,0,1.548),.823,.704,.089,'gilt',36,.007)
    p.disc((0,0,1.542),.694,.114,'opticblue',36,.011)
    p.disc((0,0,1.589),.561,.044,'opticdark',36,.006)
    p.rim((0,0,1.607),.411,.384,.021,'lens',32,.002)
    for i in range(4):
        q=p.at(0,0,0,i*pi/2+pi/4)
        q.plate((0,.985,1.116),(.201,.217,.892),'perlite',.049,.011,2)
        q.plate((0,.918,.821),(.211,.322,.093),'satin',.03,.008,2)
        q.plate((0,1.098,1.11),(.132,.052,.324),'bay',.021,.003,1)
        q.line((0,.109),(0,.834),1.633,.029,'satin')
    p.disc((0,0,1.632),.186,.096,'graphite',24,.005)
    p.disc((0,0,1.69),.135,.058,'satin',20,.004)
    marker('TransmitOptic',p.p(0,0,1.756))


def build():
    spine()
    radiators()
    optic()
    for side in (-1,1):
        array(side)
