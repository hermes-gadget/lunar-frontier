"""Traction units, reduction drums and field control at the uphill portal."""
from math import pi,tau
from fabricate import TOP,X,Y,Z,V,Basis,part,wall,bar,rod,flex
from common import beacon,status,vent
from metallurgy import axis,control,lamps_on
from hatches import pipe_union,crest
from hardware import solid,sign
from cold import stencil
import route


def drum(sign_x):
    """Both outer handles share the same physical through shaft."""
    prefix='Inbound' if sign_x<0 else 'Outbound'
    coat='bay' if sign_x<0 else 'cerulean'
    x=20.272*sign_x
    y=route.height(x)-.51
    g=TOP.at(x)
    part(prefix+'Gear')
    g.plate((0,0,.065),(1.063,2.554,.13),'graphite',.074,.005)
    g.plate((0,0,.135),(.952,2.477,.088),'satin',.058,.004)
    g.plate((0,0,.219),(.826,2.363,.113),'indigo',.047,.003)
    for side in (-1,1):
        q=g.at(0,.926*side)
        q.plate((0,0,(y+.154)*.5),(.543,.477,y-.313),'indigo',.059,.008)
        for k in (-1,1):
            r=q.at(k*.253)
            r.plate((0,0,y*.517),(.11,.492,y*.605),'slate',.021,.003)
            bar(r.p(k*.129,0,.184),r.p(0,0,y-.269),.128,.124,'satin',.016,.002)
        f=wall('y',side,1.162,-x*side,y)
        vent(f,0,-.711,.022,.388,.377,4)
        f.disc((0,0,-.116),.391,.384,'graphite',24,.008)
        f.disc((0,0,.012),.366,.218,coat,24,.009)
        f.rim((0,0,.128),.427,.321,.189,'iron',24,.008)
        f.rim((0,0,.196),.446,.351,.108,'perlite',24,.006)
        f.disc((0,0,.12),.331,.034,'rubber',24,.003)
        for j in range(10):
            r=f.at(0,0,0,tau*j/10)
            r.stud(.394,0,.251,.019,hero=True)
    solid(prefix+'Motor',g.p(0,0,(y+.456)*.5),(1.09,2.994,y+.456))
    axis(prefix+'Drum',(x,0,y),'rotate','Z',
         'Rotate the reduction shaft by minus rail distance / 0.238 in radians while the rack is driving.')
    rod((x,-1.391,y),(x,1.391,y),.098,'iron',20,.004)
    for side in (-1,1):
        f=wall('y',side,1.321,-x*side,y)
        f.disc((0,0,0),.259,.039,'slate',24,.004)
        f.rim((0,0,.042),.292,.216,.091,'graphite',24,.005)
        f.rim((0,0,.085),.271,.243,.032,'satin',24,.003)
        f.disc((0,0,.051),.139,.123,coat,18,.005)
        f.disc((0,0,.102),.086,.074,'satin',10,.004)
        f.stud(0,0,.141,.044,hero=True)
        for j in range(6):
            q=f.at(0,0,0,tau*j/6)
            q.plate((.166,0,.058),(.143,.058,.086),'iron',.012,.002)
            q.plate((.176,0,.106),(.077,.038,.017),'white' if j==0 else coat,.007,.001)


def panel():
    """A field switch box on the outer shoulder of the incoming rail."""
    part('InboundPanel')
    p=TOP.at(-22.341,1.276)
    p.plate((0,0,.116),(2.113,1.098,.232),'indigo',.126,.009)
    p.plate((0,0,.217),(1.994,1.046,.107),'satin',.081,.007)
    p.plate((0,0,.266),(1.842,.943,.104),'bay',.054,.006)
    p.plate((0,0,1.059),(1.762,.768,1.544),'indigo',.119,.013,5)
    p.plate((0,0,1.817),(1.912,.907,.166),'graphite',.089,.008)
    p.plate((0,0,1.939),(1.871,.842,.168),'perlite',.084,.011)
    p.plate((0,0,2.001),(1.618,.664,.087),'slate',.061,.005)
    p.plate((-.042,-.05,2.108),(.431,.487,.164),'indigo',.051,.006)
    for k in (-1,1):
        p.plate((k*.726,-.193,1.996),(.154,.184,.152),'bay',.028,.003)
        q=wall('x',k,-k*22.341+.866,k*1.263,1.108)
        q.plate((0,0,0),(.599,1.253,.074),'perlite',.071,.007)
        q.handhold(0,-.176,.037,.556,.103,.022,'bay',True)
        crest(q,0,.42,.038,.231,'graphite')
        q.studs(0,0,.037,.482,1.131,.014)
    q=wall('y',1,1.637,22.341,1.018)
    q.plate((0,0,0),(1.688,1.452,.069),'perlite',.089,.008)
    q.plate((0,-.001,.036),(1.547,1.337,.061),'slate',.056,.006)
    q.studs(0,0,.073,1.437,1.241,.016)
    sign(q.at(.471,.348,.087),'S13',.467,.483,'indigo',letter=.309)
    vent(q,-.231,-.361,.068,.826,.474,6)
    a=q.at(-.389,.36,.073)
    a.plate((0,0,0),(.613,.532,.121),'indigo',.043,.006)
    a.plate((0,.061,.052),(.501,.279,.043),'rubber',.031,.003)
    stencil(a,'CROSSING',0,.089,.078,.057,'white')
    a.line((-.189,.007),(.181,.007),.079,.017,'dim')
    for i in range(4):
        b=a.at((i-1.5)*.137,-.147,.057)
        b.plate((0,0,.011),(.112,.116,.044),'graphite',.016,.003)
        b.plate((0,0,.034),(.084,.086,.039),'orange' if i<1 else 'linen',.013,.002)
    f=q.at(.572,-.272,.064)
    f.plate((0,0,.028),(.349,.471,.117),'graphite',.038,.004)
    pipe_union(f,0,0,.092,.106,'bay')
    stencil(f,'PWR',0,.183,.091,.041,'white')
    q.plate((0,.021,.081),(1.267,.116,.036),'indigo',.018,.002)
    q.stripes(0,.021,.103,1.155,.057,'lane',11)
    status(q,-.234,.023,.113,'Overpass',.617)
    part('InboundPanel')
    x,y,z=route.blender(route.PORTS['StatusLamp'])
    beacon(x,y,z-.231,'Overpass')
    lamps_on('Overpass')
    solid('FieldPanel',p.p(0,.019,1.071),(2.113,1.134,2.14))
    # Protected flexible conduit, from the field box to the reduction motor.
    part('InboundGear')
    for j in (-1,1):
        flex([(-21.494,1.215,.541+j*.084),(-21.192,1.261,.342+j*.079),
              (-20.963,1.184,.298+j*.073),(-20.712,1.126,.393+j*.062),
              (-20.524,1.077,.471+j*.063)],.043,'copper' if j<0 else 'rubber',10,3)


def build(segment):
    drum(-1 if segment=='inbound' else 1)
    if segment=='inbound':
        panel()
