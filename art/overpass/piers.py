"""Bearing shoes, tapered piers and approach stringers for S13."""
from math import atan2,degrees,hypot
from fabricate import TOP,X,Y,Z,V,Basis,part,wall,bar,rod,flex
import fabricate as fab
from hardware import solid,sign
from metallurgy import control
from cold import stencil
import route
from trackway import station


def stay(name,a,b,width,deep):
    """Oriented player collision on the braces outside the central opening."""
    dx,dy,dz=b-a
    length=hypot(dx,dz)
    solid(name,(a+b)*.5,(length+.013,width+abs(dy)+.014,deep+.011),
          rotation=[0.,0.,degrees(atan2(dz,dx))])


def tapered(p,rows,mat):
    prev=None
    for z,w,d,r in rows:
        loop=fab.ACTIVE.loop(p.p(a,b,z) for a,b in fab.rect_loop(w,d,r,2))
        if prev:
            fab.connect(prev,loop,mat,False)
        else:
            fab.ACTIVE.face(loop[::-1],mat)
        prev=loop
    fab.ACTIVE.face(prev,mat)


def sill(p,w,d,h):
    p.plate((0,0,.052),(w,d,.104),'graphite',.062,.007)
    p.plate((0,0,.128),(w-.066,d-.054,.079),'slate',.051,.006)
    p.plate((0,0,.177),(w-.148,d-.168,.061),'satin',.037,.005)
    if h>.33:
        p.plate((0,0,.234),(w-.227,d-.243,.113),'indigo',.044,.005)
        p.plate((0,0,.271),(w-.253,d-.271,.065),'orange',.023,.003)
    for i in (-1,1):
        for j in (-1,1):
            q=p.at((w*.5-.075)*i,(d*.5-.197)*j,.163)
            q.disc((0,0,.035),.059,.113,'iron',8,.004)
            q.disc((0,0,.092),.043,.038,'bright',6,.003)


def bearing(x,number):
    # Bearings follow the gradient, their legs and foundations remain vertical.
    h=route.height(x)
    crown=h-.913
    p=TOP.at(x)
    g=station(x)
    short=abs(x)>21.
    w,d=(.933,1.922) if short else (1.104,2.536)
    sill(p,w,d,crown)
    g.plate((0,0,-.824),(.711,1.934,.097),'satin',.047,.004)
    if short:
        g.plate((0,0,-.927),(.573,1.417,.151),'indigo',.036,.004)
        solid(number,p.p(0,0,.267),(.992,1.957,.534))
        return
    g.plate((0,0,-.916),(.597,1.864,.11),'graphite',.032,.003)
    g.plate((0,0,-.968),(.501,1.628,.071),'bay',.027,.002)
    p.plate((0,0,crown-.092),(.687,2.066,.159),'indigo',.051,.004)
    top=crown-.151
    for k in (-1,1):
        q=p.at(0,.801*k)
        tapered(q,[(.247,.648,.582,.063),(.413,.588,.533,.059),
            (top-.298,.299,.307,.038),(top,.493,.464,.058)],'slate')
        q.plate((0,0,.387),(.61,.572,.084),'perlite',.048,.003)
        q.plate((0,0,top-.084),(.459,.445,.088),'satin',.041,.003)
        if k==1:
            bar(q.p(0,0,.407),q.p(0,-1.599,top-.182),.103,.114,'iron',.011,.002)
        else:
            bar(q.p(0,0,.408),q.p(0,1.599,top-.179),.093,.098,'iron',.011,.002)
        for j in (-1,1):
            a=q.p(.078*j,0,.42+.007*j)
            b=q.p(1.572*j,0,route.height(x+1.572*j)-.597)
            bar(a,b,.128,.136,'graphite',.014,.002)
            stay(number+'Brace'+str(k)+'_'+str(j),a,b,.128,.136)
        g=wall('y',k,1.041,-k*x,.596)
        g.plate((0,0,0),(.401,.279,.147),'indigo',.038,.003)
        g.stripes(0,0,.076,.328,.114,'lane',5)
        g.studs(0,0,.073,.322,.207,.013)
    solid(number,p.p(0,0,crown*.5),(w,d,crown))


def crash_protection(x,k):
    """A readable pedestrian-scale bumper with height ticks facing the road."""
    s=1 if x>0 else -1
    h=wall('x',-s,-6.019,-s*k*1.024)
    h.plate((0,1.123,0),(.672,1.823,.212),'graphite',.051,.006)
    h.plate((0,1.127,.089),(.547,1.749,.102),'orange',.047,.005)
    for j in range(4):
        q=h.at(0,.531+j*.381,.139)
        q.plate((0,0,0),(.471,.257,.074),'rubber',.038,.005)
        q.stripes(0,0,.039,.347,.113,'lane',4)
        for k2 in (-1,1):
            q.stud(k2*.189,0,.038,.015)
    g=wall('x',-s,-6.21,-s*k*1.036)
    g.plate((0,3.178,0),(.402,2.532,.208),'slate',.042,.004)
    g.plate((0,3.179,.111),(.294,2.409,.084),'indigo',.022,.002)
    for i in range(20,44):
        w=.117 if i%5==0 else .059
        g.line((-.114,i*.1),(-.114+w,i*.1),.155,.019,'white')
        if i%10==0:
            stencil(g,str(i//10),.068,i*.1,.156,.069,'lane')


def portal(x,name):
    prefix='Inbound' if x<0 else 'Outbound'
    part(prefix+'Portal')
    p=TOP.at(x)
    h=route.height(x)
    s=1 if x>0 else -1
    sill(p,1.337,3.451,h)
    p.plate((0,0,.345),(1.073,2.973,.207),'graphite',.064,.008)
    p.plate((0,0,4.556),(.963,2.813,.293),'indigo',.061,.006)
    p.plate((0,0,4.667),(.877,2.709,.147),'satin',.047,.004)
    p.plate((0,0,4.789),(.764,2.354,.134),'rubber',.039,.004)
    p.plate((0,0,4.836),(.732,2.252,.114),'iron',.038,.003)
    for k in (-1,1):
        q=p.at(0,1.038*k)
        tapered(q,[(.383,.971,.791,.079),(.922,.867,.748,.071),
                   (1.775,.707,.623,.053),(3.773,.663,.543,.053),
                   (4.146,.872,.687,.053),(4.471,.956,.776,.061)],'perlite')
        q.plate((0,0,4.391),(.973,.847,.211),'graphite',.047,.004)
        q.plate((0,0,.704),(.987,.798,.124),'bay',.031,.004)
        q.plate((0,0,4.307),(.977,.823,.099),'orange',.033,.003)
        # The flying knee lies entirely on the approach side.
        a,b=q.p(s*.29,0,1.494),q.p(s*2.693,-k*.123,route.height(x+s*2.693)-.544)
        bar(a,b,.219,.277,'indigo',.032,.004)
        stay(name+'Knee'+str(k),a,b,.219,.277)
        a,b=q.p(s*.341,0,2.096),q.p(s*1.964,-k*.103,route.height(x+s*1.964)-.612)
        bar(a,b,.098,.113,'satin',.014,.002)
        stay(name+'Brace'+str(k),a,b,.098,.113)
        p.plate((.298*s,k*1.041,1.616),(.358,.677,.43),'slate',.037,.004)
        q=wall('y',k,1.347,-k*x,2.549)
        q.plate((0,0,0),(.536,3.024,.147),'indigo',.062,.007)
        q.plate((0,0,.043),(.371,2.933,.136),'slate',.044,.004)
        q.plate((0,0,.104),(.283,2.648,.053),'graphite',.023,.004)
        q.plate((0,0,.131),(.126,2.458,.041),'lane',.021,.003)
        for j in (-1,1):
            h=q.at(0,1.239*j,.147)
            h.plate((0,0,0),(.439,.212,.092),'iron',.023,.003)
            for t in (-1,1):
                h.stud(.153*t,0,.046,.034,hero=True)
        sign(q.at(0,-.632,.153),'S13',.662,.379,'coal',letter=.36)
        d=q.at(0,.583,.156)
        d.plate((0,0,0),(.396,.793,.118),'rubber',.058,.007)
        d.plate((0,0,.047),(.329,.718,.068),'iron',.048,.005)
        d.plate((0,0,.079),(.217,.619,.027),'graphite',.036,.003)
        control(prefix+'PortalLight','Illuminated pier outlines below the headway limit.')
        for i in (-1,0,1):
            d.plate((0,.184*i,.091),(.159,.132,.037),'warm',.019,.003)
        part(prefix+'Portal')
        crash_protection(x,k)
    p.plate((0,0,2.513),(.327,1.997,3.983),'indigo',.051,.004)
    q=wall('x',-s,-abs(x)+.157,0,2.319)
    q.plate((0,0,0),(1.671,3.409,.126),'iron',.071,.005)
    q.plate((0,0,.058),(1.393,3.278,.091),'graphite',.061,.004)
    sign(q.at(0,.59,.118),'S13',1.176,.773,'indigo',letter=.507)
    sign(q.at(0,-.073,.117),'4.8 M',1.137,.46,'lane','coal',None,.415)
    for j in range(6):
        q.plate((0,-.534-.131*j,.126),(1.147,.081,.073),'slate',.015,.003)
    solid(name,p.p(0,0,2.435),(1.463,3.488,4.87))


def braced_deck(seg):
    """Long side members with tapered cover plates and expansion joints."""
    s=-1 if seg=='inbound' else 1
    prefix=seg.title()
    part(prefix+'Brace')
    for k in (-1,1):
        for start,end in ((6.06,8.02),(8.02,12.063),(12.063,16.706),(16.706,21.96),(21.96,23.82)):
            a=station(s*start)
            b=station(s*end)
            p=a.p(0,k*.972,-.149)
            q=b.p(0,k*.972,-.149)
            bar(p,q,.209,.34,'indigo',.024,.004)
            bar(p+.127*Z,q+.127*Z,.214,.063,'perlite',.009,.002)
            bar(p-.191*Z,q-.191*Z,.167,.134,'iron',.017,.003)
            center=(p+q)*.5
            u=V(q-p).normalized()*(-s*k)
            n=Y*k
            f=Basis(center,u,n.cross(u))
            width=(q-p).length
            count=max(1,round(width/1.21))
            tile=width/count
            for j in range(count):
                g=f.at((j-.5*(count-1))*tile,0,.113)
                g.plate((0,0,0),(tile-.043,.237,.061),'perlite',.021,.002,2)
                g.plate((0,0,.021),(tile-.151,.128,.044),'slate',.018,.002)
                g.line((-.36*tile,0),(.36*tile,0),.045,.036,'indigo')
                for i in (-1,1):
                    g.stud((tile*.5-.095)*i,0,.041,.019)
            h=a.p(0,k*.972,-.103)
            TOP.plate(h,(.191,.261,.447),'orange',.026,.004)
    # Raised cable guards at either end, never bridging the open road.
    for i in (8.42,12.03,15.83,19.45):
        p=station(i*s)
        p.plate((0,0,-.497),(.181,2.045,.261),'graphite',.042,.005)
        for k in (-1,1):
            h=p.p(0,k*.863,-.524)
            rod(h-.126*p.u,h+.126*p.u,.08,'bay',10,.003)


def build(seg):
    prefix=seg.title()
    poles=route.POLES[:4] if seg=='inbound' else route.POLES[4:][::-1]
    part(prefix+'Legs')
    for i,x in enumerate(poles[:3]):
        bearing(x,prefix+'Leg'+str(i))
    portal(poles[3],prefix+'Pier')
    braced_deck(seg)
