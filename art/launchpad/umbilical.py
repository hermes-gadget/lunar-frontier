"""Cryogenic service tower. Each dry-break head retracts into its own sleeve."""
from math import pi,tau,cos,sin
from fabricate import TOP,X,Y,Z,V,Basis,wall,rod,bar,part,hose,flex
from common import status,beacon,vent
from cold import stencil
from metallurgy import axis,control,lamps_on,arms
from hatches import pipe_union
from hardware import solid,lightbar,lamp,sign,foot,signal_pair,handrail
import flight

CENTRE=9.71
FRONT=1.68
LEG=1.148
TOWER='LaunchTower'


def base():
    part(TOWER)
    g=TOP.at(CENTRE)
    g.plate((0,0,.169),(4.621,6.017,.227),'graphite',.483,.017,6)
    g.plate((0,0,.273),(4.565,5.981,.154),'perlite',.489,.009,5)
    g.plate((0,0,.384),(4.229,5.435,.172),'slate',.344,.009)
    g.plate((0,0,.65),(3.736,4.886,.452),'iron',.333,.011)
    g.plate((0,0,.874),(3.80,4.943,.182),'graphite',.327,.009)
    g.plate((0,0,.957),(3.753,4.857,.098),'orange',.293,.007)
    for s in [-1,1]:
        f=wall('x',s,CENTRE*s+1.867)
        for k in [-1,0,1]:
            h=f.at(k*1.402,.644,.014)
            h.plate((0,0,0),(1.329,.34,.089),'indigo',.041,.009)
            h.stripes(0,0,.048,1.09,.156,'lane',10)
        for k in [-1,1]:
            h=g.at(LEG*s,FRONT*k)
            h.plate((0,0,1.304),(.706,.72,.644),'perlite',.113,.009)
            h.plate((0,0,1.566),(.721,.731,.161),'graphite',.094,.009)
            h.plate((0,0,1.736),(.661,.681,.257),'orange',.081,.007)
            bar(h.p(0,0,1.989),h.p(.521*s,.607*k,.384),.133,.186,'satin',.016,.004)
            h.studs(0,0,1.871,.522,.518,.024)
    # The right-front cabinet remains accessible from the inspection route.
    y=3.941
    h=TOP.at(10.09,y)
    h.plate((0,0,.145),(2.062,1.397,.198),'iron',.168,.008)
    h.plate((0,0,.819),(1.896,1.199,1.402),'indigo',.172,.011)
    h.plate((0,0,1.341),(1.974,1.289,.279),'thermalgrey',.164,.01)
    h.plate((0,0,1.529),(1.872,1.184,.124),'graphite',.132,.009)
    f=wall('y',1,4.552,-10.09,.82)
    f.plate((0,0,0),(1.719,.811,.162),'perlite',.089,.01)
    f.plate((0,0,.079),(1.594,.724,.081),'graphite',.067,.005)
    for k in [-1,1]:
        vent(f,k*.522,0,.12,.417,.568,5)
    for k in [-1,1]:
        pipe_union(f,k*.132,.023,.119,.104,'bay' if k<0 else 'teal')
    stencil(f,'POWER',0,.243,.124,.103,'white')
    sign(f.at(0,.531,.035),'L01 / SERVICE',1.503,.277)
    signal_pair(f.at(0,-.24,.157),TOWER,.654)
    for k in [-1,1]:
        x=10.09+k*.254
        flex([(x,y,.586),(x,3.211,.586),(x,2.84,.518),
              (x-.33,2.749,.427),(x-.33,2.315,.429)],.077,'bay' if k>0 else 'rubber',10,4)
    solid('PowerUnit',(10.09,y,.829),(2.062,1.36,1.558))
    solid('TowerBase',g.p(0,0,.532),(4.579,5.899,1.023))


def truss():
    part(TOWER)
    g=TOP.at(CENTRE)
    for i in [-1,1]:
        for j in [-1,1]:
            q=g.at(LEG*i,FRONT*j)
            q.plate((0,0,7.757),(.404,.403,12.153),'indigo',.047,.006)
            for s in [-1,1]:
                q.plate((s*.186,0,7.817),(.091,.473,11.911),'satin',.014,.003)
            for z in [2.038,3.639,5.271,7.834,9.047,11.63,13.604]:
                q.plate((0,0,z),(.489,.534,.263),'perlite',.032,.006)
                q.plate((0,0,z+.081),(.502,.541,.089),'orange',.026,.004)
            f=wall('y',j,FRONT+.212,-j*(CENTRE+i*LEG))
            for n,z in enumerate([2.827,4.481,6.581,8.407,10.332,12.703]):
                f.plate((0,z,.014),(.249,1.118 if n%2==0 else .748,.073),'perlite',.042,.006)
                f.plate((0,z,.055),(.153,.431,.031),'orange' if n in (2,4) else 'slate',.01,.002)
        h=g.at(0,i*FRONT)
        levels=(1.856,3.593,5.309,7.884,9.025,11.602,13.606)
        for n,(a,b) in enumerate(zip(levels,levels[1:])):
            s=-1 if n%2 else 1
            h.plate((0,0,a),(2.222,.216,.192),'indigo',.017,.003)
            bar(h.p(-s*1.01,0,a),h.p(s*1.01,0,b),.126,.192,'perlite',.019,.003)
            bar(h.p(-s*1.01,0,a),h.p(-s*.599,0,a+.199*(b-a)),.168,.231,'orange',.017,.003)
        # White pipe and twin insulated return lines break up the silhouette.
        g.disc((.044,i*.836,7.169),.182,12.629,'bright',18,.005)
        g.disc((.591,i*.846,7.269),.259,12.79,'thermalgrey',18,.005)
        g.disc((.835,i*.428,7.199),.119,12.683,'copper',14,.003)
        for z in (2.811,6.114,9.471,12.301):
            g.disc((.591,i*.846,z),.269,.282,'oxy' if i>0 else 'hydro',16,.003)
            g.disc((.591,i*.846,z+.15),.278,.062,'iron',16,.003)
            g.plate((.492,i*.73,z-.182),(1.426,.911,.138),'indigo',.076,.005)
    # Inboard service landings and a high-level identification plate.
    for i,height in enumerate((5.318,8.972,12.099)):
        g.plate((-.211,0,height),(3.877,4.316,.279),'indigo',.221,.009)
        g.plate((-.246,0,height+.131),(3.831,4.281,.104),'perlite',.217,.006)
        g.plate((-.296,0,height+.176),(3.619,4.039,.079),'slate',.207,.005)
        for k in [-1,1]:
            f=wall('y',k,2.134,-k*(CENTRE-.182),height)
            f.plate((0,0,.017),(3.298,.21,.079),'graphite',.018,.003)
            f.stripes(0,0,.061,2.99,.103,'lane',19)
            handrail(g.p(-1.863,1.937*k,height+.231),g.p(1.364,1.937*k,height+.231),
                     .813,3,skirt=False)
        h=wall('x',-1,-CENTRE+2.14,0,height)
        h.plate((0,0,.051),(3.679,.219,.117),'graphite',.022,.003)
        h.stripes(0,0,.112,3.401,.113,'orange',17)
    for k in [-1,1]:
        f=wall('y',k,1.968,-k*CENTRE)
        sign(f.at(0,11.411,.034),'L01',2.513,1.201,'thermalgrey','graphite','bay',.649)
        sign(f.at(0,4.401,.034),'SERVICE',2.079,.751)
        t=f.at(0,2.759)
        t.plate((0,0,0),(1.833,1.263,.241),'slate',.114,.011)
        t.plate((0,0,.121),(1.652,1.038,.107),'graphite',.084,.006)
        for i in [-1,1]:
            vent(t,.381*i,0,.178,.674,.865,8)
        status(t,0,-.567,.148,'Launch',.868)
        part(TOWER)
    solid('ServiceTower',g.p(-.109,0,7.412),(3.669,4.204,13.113))


def coupler(oxygen):
    h=flight.OXYGEN if oxygen else flight.HYDROGEN
    label='LOX' if oxygen else 'LH2'
    tone='oxy' if oxygen else 'hydro'
    light='oxy_light' if oxygen else 'hydro_light'
    key='OxygenBoom' if oxygen else 'HydrogenBoom'
    part('LaunchSleeves')
    g=wall('x',-1,-7.299,0,h)
    g.rim((0,0,-1.353),.497,.332,2.837,'indigo',24,.012)
    g.rim((0,0,-.629),.54,.416,1.365,'perlite',24,.009)
    g.rim((0,0,.076),.578,.319,.184,'graphite',26,.009)
    g.rim((0,0,.139),.582,.456,.093,tone,26,.007)
    g.rim((0,0,.163),.419,.331,.071,'satin',26,.005)
    arms(g,.515,.188,12,.023)
    for z in [-.219,-1.053,-1.654]:
        g.rim((0,0,z),.581,.467,.139,'iron',22,.005)
    for k in [-1,1]:
        p=TOP.at(8.412,k*.659,h)
        p.plate((0,0,-.693),(.457,.451,1.361),'indigo',.058,.008)
        p.plate((0,0,-.21),(.493,.507,.111),'satin',.049,.006)
        p.plate((0,0,.037),(.491,.508,.342),tone,.055,.007)
        f=wall('y',k,.863,-8.477*k,h+.031)
        sign(f,label,1.375,.644,tone,'white',None,.501)
        # Flexible outside the translating receiver. The shutter and its bore
        # remain clear all the way along the X axis.
        flex([(8.504,.763*k,h-.227),(8.48,1.086*k,h-.338),
              (8.825,1.378*k,h-.411),(9.467,1.208*k,h-.422),
              (9.763,.884*k,h-.267)],.081,'satin',12,5)
    g.disc((0,0,-2.774),.712,.344,'graphite',24,.007)
    g.disc((0,0,-2.914),.562,.346,tone,24,.009)
    # A 400 mm coupling flange remains concentric with the tanker socket.
    axis(key,(6.6,0,h),'translate','X',
         'Translate by −2.4 m after flight hardware is secure. Retract before ascent.',[-2.4,0.])
    q=wall('x',-1,-6.6,0,h)
    q.disc((0,0,-1.537),.236,2.913,'satin',26,.007)
    q.disc((0,0,-.311),.257,.43,tone,24,.006)
    q.disc((0,0,-.248),.264,.057,'thermalgrey',22,.004)
    q.disc((0,0,-.436),.272,.083,'iron',24,.006)
    q.disc((0,0,-.139),.279,.139,'graphite',26,.006)
    q.disc((0,0,-.071),.232,.056,'bright',26,.004)
    q.rim((0,0,-.026),.200,.124,.052,'rubber',28,.002)
    q.rim((0,0,-.038),.123,.071,.067,'brass',22,.003)
    q.disc((0,0,-.063),.073,.027,'chute',20,.003)
    for i in range(6):
        p=q.at(0,0,0,tau*i/6)
        p.plate((.25,0,-.139),(.084,.111,.174),tone,.012,.003)
        p.stud(.249,0,-.05,.017)
    for k in [-1,1]:
        q.disc((.264*k,0,-1.605),.039,2.891,'iron',12,.002)
    # The lamps belong to the fixed receiver and therefore need no animation.
    p='OxygenFlow' if oxygen else 'HydrogenFlow'
    control(p,'Light the '+label+' flow indicators while transferring liquid.')
    g.rim((0,0,.196),.471,.45,.032,light,26,.002)
    for k in [-1,1]:
        f=wall('y',k,.909,-8.477*k,h-.185)
        f.plate((0,0,.023),(.91,.039,.02),light,.006,.002)


def crest():
    part('LaunchTop')
    g=TOP.at(CENTRE)
    g.plate((0,0,13.794),(3.368,4.239,.352),'graphite',.316,.018,5)
    g.plate((0,0,13.986),(3.303,4.179,.174),'perlite',.277,.014)
    g.plate((0,0,14.097),(2.972,3.816,.137),'indigo',.224,.009)
    g.plate((0,0,14.318),(2.295,2.186,.439),'thermalgrey',.191,.013)
    g.plate((0,0,14.542),(2.113,2.057,.11),'orange',.132,.008)
    for k in [-1,1]:
        # Braced receiver fins and inward-facing hooded launch lights.
        q=g.at(0,k*1.354)
        q.plate((.144,0,14.654),(.319,.217,1.154),'satin',.041,.007)
        bar(q.p(.064,0,15.119),q.p(-1.607,0,14.141),.112,.21,'perlite',.017,.003)
        bar(q.p(.064,0,15.119),q.p(-.476,0,14.802),.141,.239,'orange',.017,.003)
        q.disc((.144,0,15.263),.176,.137,'graphite',18,.005)
        q.disc((.144,0,15.349),.123,.176,'brick',16,.004)
        q.disc((.144,0,15.426),.127,.061,'alert',14,.003)
        t=g.at(-1.557,k*1.21,13.579)
        t.plate((0,0,0),(.652,.94,.518),'iron',.093,.008)
        f=Basis(t.p(-.381,0,-.099),-Y,Z-X*.387)
        lightbar(f,.819)
        part('LaunchTop')
        lightbar(f.at(0,-.212),.819)
        part('LaunchTop')
    beacon(10.858,1.68,14.062,'Launch')
    lamps_on('Launch')
    lamp('TowerLight',(7.509,0,13.211),(0,0,6.832),'FFF0DC',4.41,16.98)


def build():
    base()
    truss()
    coupler(True)
    coupler(False)
    crest()
