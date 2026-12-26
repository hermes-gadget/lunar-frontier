"""A 12 m through-girder with a hollow underdeck and sighted lane markings."""
from math import pi
from fabricate import X,Y,Z,V,TOP,Basis,part,wall,bar,rod,hose
from metallurgy import control
from hardware import solid,lamp,lightbar,sign
from cold import stencil
from track import arrow
import route

H=route.CROWN


def chord(k):
    part('SpanArc')
    # A shallow cambered upper chord passes above eight alternating webs.
    # The centre stays open to the sky. Deck fittings are all outside the gauge.
    xys=[(-5.94,.107),(-4.49,.678),(-2.994,1.027),(-1.497,1.274),(0.,1.345),
         (1.497,1.274),(2.994,1.027),(4.49,.678),(5.94,.107)]
    bends=[V((x,1.042*k,H+h)) for x,h in xys]
    for a,b in zip(bends,bends[1:]):
        bar(a,b,.253,.309,'perlite',.033,.004)
        bar(a+.103*Z,b+.103*Z,.258,.068,'orange',.011,.002)
        bar(a-.149*Z,b-.149*Z,.208,.087,'iron',.013,.002)
    # Bottom flange, laced web and gusset plates on the outer faces.
    p=TOP.at(0,1.037*k,H)
    p.plate((0,0,-.318),(11.981,.263,.519),'indigo',.026,.004)
    p.plate((0,0,-.092),(11.968,.286,.071),'iron',.016,.004)
    p.plate((0,0,-.514),(11.954,.304,.122),'perlite',.021,.004)
    p.plate((0,0,-.627),(11.914,.268,.143),'graphite',.021,.004)
    p.plate((0,0,-.671),(11.842,.279,.031),'orange',.008,.002)
    for j,top in enumerate(bends):
        bottom=V((top.x,k*1.042,H-.255))
        bar(bottom,top,.147,.174,'slate',.018,.003)
        if j<8:
            other=bends[j+1]
            a=bottom if j<4 else top
            b=other if j<4 else V((other.x,k*1.042,H-.218))
            bar(a,b,.131,.174,'graphite',.015,.002)
            bar(a+k*.057*Y,b+k*.057*Y,.059,.109,'satin',.011,.002)
        q=wall('y',k,1.159,-k*top.x,top.z)
        if 0<j<8:
            q.plate((0,-.113,0),(.252,.442,.061),'indigo',.038,.004,2)
            q.plate((0,-.093,.019),(.152,.304,.048),'slate',.024,.004,2)
            for side in (-1,1):
                q.stud(0,-.089+side*.073,.047,.027,'satin','iron')
        else:
            q.plate((0,-.179,0),(.106,.644,.083),'orange',.017,.002)
    f=wall('y',k,1.192,0,H-.301)
    for i in range(13):
        q=f.at((i-6)*.871)
        q.plate((0,0,-.021),(.839,.227,.086),'slate',.021,.002)
        q.plate((0,0,.018),(.772,.149,.031),'graphite',.011,.002)
        if i%3!=0:
            q.stripes(0,0,.036,.604,.096,'orange',6)
        else:
            q.line((-.278,0),(.279,0),.035,.059,'lane')
    h=wall('y',k,1.209,0,H+.491)
    h.plate((0,0,-.091),(3.156,.982,.18),'iron',.104,.011,4)
    sign(h,'S13 / CROSSING',3.079,.891,'coal',letter=.291)
    for side in (-1,1):
        h.plate((1.58*side,-.373,-.179),(.139,.933,.14),'slate',.019,.003)
    solid('SpanArch'+str(k),p.p(0,0,.563),(11.988,.399,1.916))


def underside():
    part('SpanTies')
    for i in range(9):
        x=(i-4)*1.327
        h=TOP.at(x)
        h.plate((0,0,H-.716),(.162,2.134,.212),'slate',.021,.002)
        h.plate((0,0,H-.816),(.206,2.177,.059),'iron',.009,.002)
        for k in (-1,1):
            bar(h.p(0,k*.627,H-.793),h.p(0,k*.991,H-.552),.118,.086,'satin',.009,.002)
    for k in (-1,1):
        rod((-5.982,k*.876,H-.69),(5.982,k*.876,H-.69),.072,'iron',12,.002)
        for i in range(4):
            p=TOP.at((i-1.5)*2.651,.876*k,H-.684)
            rod(p.p(-.066),p.p(.066),.088,'orange',12,.002)
    for i,x in enumerate([*route.LANES,route.PATH]):
        g=Basis((x,0,H-.753),Y,X)
        lightbar(g,1.454 if i<2 else .926,'SpanRoadLight','warm')
        part('SpanTies')
        lamp('RoadLight'+str(i),(x,0,H-.951),(x,0,.016),'FFE4C9',1.548,5.12)


def warning(k,x):
    """Guarded 4.8 m clearance plate over each approach."""
    part('SpanSigns')
    h=wall('y',k,1.222,-k*x,H+.162)
    for sign in (-1,1):
        h.plate((.431*sign,-.164,-.089),(.082,.951,.113),'graphite',.016,.003)
    h.plate((0,0,0),(1.28,.673,.119),'graphite',.081,.008)
    h.plate((0,0,.06),(1.212,.608,.029),'lane',.059,.003)
    h.plate((0,0,.071),(1.152,.547,.017),'indigo',.043,.002)
    stencil(h,'4.8 M',0,0,.084,.198,'white',.206)
    for j in (-1,1):
        h.line((-.082,j*.222),(0,j*.159),.088,.027,'lane')
        h.line((.082,j*.222),(0,j*.159),.088,.027,'lane')
        for s in (-1,1):
            h.stud(.528*s,.201*j,.084,.015)


def lane(k,x,foot=False):
    part('SpanSigns')
    g=wall('y',k,1.209,-k*x,H-.513)
    g.plate((0,0,0),(.971,.558,.145),'graphite',.073,.007)
    g.plate((0,0,.047),(.932,.496,.104),'iron',.061,.005)
    g.plate((0,0,.099),(.839,.417,.035),'rubber',.039,.004)
    g.studs(0,0,.098,.874,.413,.019)
    if foot:
        stencil(g,'EVA',0,.014,.119,.191,'lane',.3)
        g.line((-.301,-.137),(.301,-.137),.12,.022,'orange')
    else:
        # Both vehicular lanes work in either direction.
        for i in (-1,1):
            q=g.at(.224*i)
            q.plate((0,0,.123),(.099,.301,.027),'slate',.041,.003)
            control('SpanGuide','Two turquoise edge strips over each open vehicle lane.')
            q.plate((0,0,.141),(.059,.252,.019),'aqua',.021,.002)
            part('SpanSigns')
        arrow(g.at(0,0,.123,pi),0,0,0,.197,.261,'white')


def build():
    underside()
    for k in (-1,1):
        chord(k)
        for x in route.LANES:
            lane(k,x)
        lane(k,route.PATH,True)
        warning(k,-3.612*k)
