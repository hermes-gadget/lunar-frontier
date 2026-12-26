"""G01. Bermed observation gallery and pressurised approach."""
from math import pi,sin,cos,tau
from random import Random
import fabricate as fab
from fabricate import X,Y,Z,TOP,V,Basis,part,wall,rod,bar,hose,flex
from common import marker,status,vent
from metallurgy import control,axis,lamps_on,arms
from hatches import pipe_union,crest
from hardware import solid,sign,foot,lamp,lightbar
from cold import stencil
import flight,gallery_lock,gallery_furnish

FLOOR=flight.G_FLOOR
BACK=-flight.G_INNER
FRONT=-flight.G_WINDOW
MIDDLE=(FRONT+BACK)*.5


def deck():
    part('GalleryDeck')
    p=TOP.at(0,MIDDLE)
    p.plate((0,0,.136),(10.036,6.138,.272),'graphite',.397,.022,6)
    p.plate((0,0,.231),(9.894,6.084,.179),'iron',.359,.014)
    p.plate((0,0,.397),(9.701,5.837,.253),'indigo',.317,.009)
    p.plate((0,0,.497),(9.762,5.913,.137),'orange',.311,.007)
    p.plate((0,0,.565),(9.618,5.796,.124),'graphite',.305,.007)
    for i in range(9):
        for j in range(5):
            g=TOP.at((i-4)*.989,-4.039+j*1.036)
            g.plate((0,0,.617),(.978,1.024,.046),'slate' if i in (0,8) else 'indigo',.034,.004,2)
            g.plate((0,0,.635),(.921,.956,.013),'marine' if i!=4 else 'slate',.028,.002,2)
            for k in [-1,1]:
                g.stud(.416*k,.423*k,.645,.012)
    for k in [-1,1]:
        p.plate((k*.559,.517,.644),(.032,3.414,.007),'apricot',.009,.001)
        for j in range(8):
            p.line((k*.624,j*.43-1.167),(k*.624,j*.43-.893),.648,.019,'linen')
        h=TOP.at(k*2.796,.202)
        h.plate((0,0,.651),(2.481,.271,.023),'rubber',.022,.002)
        for j in range(22):
            h.plate(((j-10.5)*.104,0,.664),(.044,.21,.018),'iron',.007,.001,1)
    solid('GalleryFloor',p.p(0,0,.32),(9.639,5.812,.64))


def viewports():
    """Three single glazing layers, with a completely clear centre sightline."""
    part('GalleryWall')
    g=TOP.at(0,FRONT)
    g.plate((0,0,.943),(9.361,.483,.821),'indigo',.169,.012)
    g.plate((0,0,1.312),(9.371,.499,.297),'thermalgrey',.122,.011)
    g.plate((0,0,1.423),(9.398,.46,.102),'graphite',.071,.007)
    g.plate((0,0,3.574),(9.461,.542,.283),'graphite',.131,.011)
    for i,(x,w) in enumerate([(-3.191,2.384),(0,3.696),(3.191,2.384)]):
        f=wall('y',1,FRONT,-x,2.452)
        f.frame((0,0,0),(w+.252,2.214,.244),(w+.021,1.971),'indigo',.206,.118,.011,5)
        for k in [-1,1]:
            h=wall('y',k,k*FRONT,-k*x,2.452)
            h.frame((0,0,.132),(w+.209,2.136,.107),(w+.019,1.965),
                    'satin',.178,.107,.007,5)
            h.frame((0,0,.131),(w+.082,2.023,.087),(w,1.941),
                    'rubber',.128,.098,.006,5)
            for j in [-1,1]:
                for u in [-1,0,1]:
                    h.stud((w*.5+.069)*j,u*.842,.189,.021,hero=True)
        part('GalleryGlass')
        f.ink([(-w/2-.038,-1.),(w/2+.038,-1.),(w/2+.038,1.),(-w/2-.038,1.)],0,'optics')
        part('GalleryWall')
    for k in [-1,1]:
        for x in (1.924,4.528):
            h=g.at(k*x)
            h.plate((0,0,2.412),(.156 if x<3 else .291,.302,2.309),'iron',.031,.004)
        h=wall('y',-1,-FRONT,2.848*k,.945)
        h.plate((0,0,.244),(2.515,.551,.093),'thermalgrey',.069,.009)
        h.plate((0,0,.286),(2.348,.383,.056),'graphite',.043,.004)
        h.stripes(0,0,.316,2.171,.147,'orange',15)
        q=g.at(k*4.577)
        bar(q.p(0,.11,1.039),q.p(0,-.687,3.747),.247,.289,'indigo',.031,.006)
    sign(wall('y',-1,-FRONT+.274,0,.915),'G01 / OBSERVATION',2.901,.643)
    solid('Glazing',(0,FRONT,2.471),(9.291,.203,2.046))
    solid('WindowSill',(0,FRONT,1.064),(9.32,.498,.842))
    solid('WindowLintel',(0,FRONT,3.568),(9.458,.519,.294))


def rear():
    part('GalleryWall')
    for k in [-1,1]:
        x=3.401*k
        h=TOP.at(x,BACK)
        h.plate((0,0,1.97),(2.511,.354,3.243),'indigo',.092,.012)
        f=wall('y',1,BACK+.198,-x,1.931)
        f.plate((0,0,0),(2.299,2.941,.142),'perlite',.124,.01)
        f.plate((0,0,.068),(2.134,2.703,.056),'thermalgrey',.101,.008)
        for i in [-1,1]:
            f.plate((i*.913,0,.097),(.108,2.38,.047),'graphite',.016,.003)
            h=f.at(i*.914,.036,.117)
            for j in [-1,0,1]:
                h.plate((0,j*.844,0),(.114,.216,.081),'orange',.011,.003)
                h.stud(0,j*.844,.043,.022)
        f=wall('y',-1,-BACK+.184,x,1.986)
        f.plate((0,0,0),(2.468,3.063,.122),'shell',.114,.009)
        f.plate((0,.864,.067),(2.231,.277,.061),'graphite',.044,.005)
        f.plate((0,.868,.096),(1.948,.128,.023),'indigo',.019,.003)
        stencil(f,'FLIGHT' if k<0 else 'STORES',0,.871,.112,.08,'white',.394)
        solid('RearWall'+str(k),(x,BACK,2.029),(2.517,.508,3.285))
        if k<0:
            p=wall('y',1,BACK+.336,-x,1.972)
            sign(p,'G01',1.542,1.096,'indigo','white','orange',.58)
            sign(p.at(0,-.856),'OBSERVATION',1.649,.447,'graphite','white',None,.284)
            crest(p,0,.929,.013,.436,'indigo')
        else:
            p=wall('y',1,BACK+.336,-x,1.972)
            vent(p,0,.417,0,1.487,1.384,9)
            sign(p.at(0,-.676),'AIR RETURN',1.368,.512,'indigo')
            for j in [-1,1]:
                pipe_union(p,j*.447,-1.149,.038,.111,'bay' if j>0 else 'teal')
        # An insulated service run connects the two rear walls to the lock.
        for j in [-1,1]:
            cx=3.623*k+j*.179
            flex([(cx,1.132,.956),(cx,1.518,.875),(cx,1.719,.362),
                  (2.762*k,1.82,.279+j*.063),(2.374*k,1.923,.497),
                  (2.127*k,1.952,.771+j*.066)],.064,'copper' if j>0 else 'rubber',10,4)


def sides():
    for k in [-1,1]:
        part('GalleryWall')
        g=TOP.at(4.625*k,MIDDLE)
        g.plate((0,0,2.021),(.426,5.741,3.21),'graphite',.091,.012)
        for j in range(4):
            y=MIDDLE+(j-1.5)*1.322
            f=wall('x',-k,-4.444,-k*y,2.142)
            f.plate((0,0,0),(1.301,3.042,.119),'linen',.087,.009)
            f.plate((0,0,.061),(1.191,2.923,.052),'shell',.074,.007)
            f.plate((0,.963,.093),(1.124,.257,.057),'indigo',.041,.004)
            f.plate((0,.964,.126),(.972,.103,.026),'graphite',.017,.003)
            f.plate((0,-1.169,.091),(1.082,.142,.052),'slate',.016,.002)
            f.studs(0,0,.086,1.081,2.719,.018)
        solid('CrewWall'+str(k),g.p(0,0,2.098),(.521,5.68,3.128))
        f=wall('x',k,4.804,k*MIDDLE,2.171)
        f.plate((0,0,0),(5.441,3.168,.257),'indigo',.229,.012,5)
        f.plate((0,.847,.142),(5.263,1.329,.106),'perlite',.162,.011)
        sign(f.at(0,1.146,.232),'G01',1.071,.571,'indigo')
        for j in [-1,1]:
            f.plate((j*1.421,1.119,.208),(1.427,.304,.073),'graphite',.035,.004)
            f.stripes(j*1.421,1.119,.25,1.227,.119,'orange',11)


def berm(k):
    """Layered fill between four steel retaining ribs, with individual seams."""
    part('GalleryBerm')
    rng=Random(1162+k)
    g=TOP.at(k*4.81,MIDDLE,0,0 if k>0 else pi)
    for i in range(4):
        q=g.at(0,(i-1.5)*1.433)
        contours=[(-.061,.002),(1.467,.004),(1.541,.343),
                  (1.413,1.219),(1.055,2.161),(.689,2.73),(.331,3.087),(-.064,3.079)]
        # Rings are CCW when viewed from −Y. Connect in that direction.
        prev=None
        for row in range(8):
            pts=[]
            for j,(x,z) in enumerate(contours):
                d=.046 if row not in (0,7) and 2<=j<=5 else .003
                pts.append(q.p(x+rng.uniform(-d,d),.694-.1983*row,z+rng.uniform(-d,d)))
            loop=fab.ACTIVE.loop(pts)
            if prev:
                fab.connect(prev,loop,'gravel' if row%3 else 'cenere',False)
            else:
                fab.ACTIVE.face(loop[::-1],'gravel')
            prev=loop
        fab.ACTIVE.face(prev,'cenere')
        for j in range(4):
            d=q.at(1.509-j*.052,0,.654+.196*j)
            d.plate((0,0,0),(.053,1.299,.079),'basalt',.021,.002)
    for j in range(5):
        q=g.at(0,(j-2)*1.433)
        points=[q.p(1.549,0,.167),q.p(1.49,0,1.21),
                q.p(1.149,0,2.229),q.p(.733,0,2.846),q.p(.281,0,3.219)]
        for a,b in zip(points,points[1:]):
            bar(a,b,.104,.158,'indigo',.013,.002)
        bar(points[-1],q.p(.149,0,3.639),.122,.201,'satin',.019,.004)
        q.plate((.192,0,3.583),(.403,.278,.148),'indigo',.041,.006)
        q.plate((.303,0,3.577),(.281,.209,.104),'orange',.022,.003)
        q.plate((1.486,0,.137),(.381,.277,.267),'satin',.034,.005)
        q.plate((1.493,0,.265),(.309,.233,.146),'orange',.026,.004)
    for side in [-1,1]:
        f=Basis(g.p(0,2.844*side,0),-side*g.u,g.n)
        outline=[(.021,.151),(1.373,.151),(1.411,.342),(1.267,1.214),
                 (.95,2.093),(.559,2.653),(.235,2.978),(.021,2.978)]
        points=[(-side*x,z) for x,z in outline]
        f.patch(points[::-1] if side>0 else points,.013,.105,'indigo')
        for j,(x,z,l) in enumerate([(.613,.413,1.092),(.57,.778,.988),(.527,1.143,.914),
                                    (.478,1.508,.81),(.417,1.873,.685),(.343,2.238,.539)]):
            h=f.at(-side*x,z,.083)
            h.plate((0,0,0),(l,.291,.066),'thermalgrey',.029,.004)
            h.plate((0,0,.033),(l-.091,.183,.041),'slate',.02,.003)
            if j==1:
                h.stripes(0,0,.056,l-.191,.101,'lane',8)
            else:
                h.plate((0,0,.053),(l-.211,.059,.022),'indigo',.011,.001)
            for u in [-1,1]:
                h.stud((l*.5-.093)*u,0,.056,.019)
    solid('FillBase'+str(k),g.p(.762,0,.722),(1.697,5.845,1.413))
    solid('FillShoulder'+str(k),g.p(.524,0,2.117),(1.21,5.884,1.469))


def roof():
    part('GalleryRoof')
    g=TOP.at(0,MIDDLE)
    # Continuous return flange closes the seam above the rounded rear skins.
    g.plate((0,0,3.646),(9.473,5.889,.144),'graphite',.171,.008,4)
    g.plate((0,2.643,3.592),(9.473,.481,.148),'graphite',.112,.007,4)
    g.plate((0,0,3.786),(10.442,6.479,.296),'graphite',.411,.021,6)
    g.plate((0,0,3.922),(10.683,6.731,.259),'indigo',.478,.016,6)
    g.plate((0,0,4.057),(10.616,6.669,.118),'perlite',.462,.011,5)
    g.plate((0,0,4.142),(10.122,6.286,.111),'slate',.433,.009,5)
    for i in range(8):
        h=g.at((i-3.5)*1.177)
        h.plate((0,0,4.229),(1.155,5.984,.118),'thermalgrey',.091,.009)
        h.plate((0,0,4.274),(.946,5.674,.026),'linen',.091,.006)
        h.studs(0,0,4.29,1.037,5.643,.024)
        for k in [-1,1]:
            h.plate((0,k*2.427,4.285),(.713,.161,.057),'indigo',.021,.004)
    for k in [-1,1]:
        h=g.at(k*4.984)
        h.plate((0,0,4.189),(.523,5.946,.187),'iron',.127,.011,4)
        h.plate((0,0,4.266),(.236,5.811,.107),'orange',.048,.008)
    f=wall('y',-1,-FRONT+.546,0,3.843)
    f.plate((0,0,0),(10.199,.257,.202),'graphite',.039,.008)
    for k in [-1,1]:
        f.stripes(3.609*k,0,.11,2.341,.111,'orange',18)
    sign(f.at(0,0,.144),'G01 / RANGE',2.526,.341)
    # A light-tight ceiling with two rows of largely indirect task bars.
    for i in range(5):
        h=g.at((i-2)*1.714)
        h.plate((0,0,3.615),(1.667,5.218,.101),'linen',.084,.006)
        for k in [-1,1]:
            h.plate((0,1.29*k,3.572),(1.422,2.259,.069),'perlite',.149,.007)
    for k in [-1,1]:
        for j in [-1,1]:
            x=2.073*k
            y=MIDDLE+1.146*j
            lightbar(Basis((x,y,3.507),X,-Y),1.483,'GalleryLight','warm')
            part('GalleryRoof')
        lamp('CabinLight'+('L' if k<0 else 'R'),(2.123*k,-1.407,3.226),
             (2.117*k,-1.864,1.02),'FFE3BD',1.695,4.431)
    solid('Roof',g.p(0,0,3.906),(10.435,6.538,.776))
    solid('FrontHood',(0,FRONT-.456,3.869),(10.17,.484,.427))


def build():
    deck()
    rear()
    viewports()
    sides()
    for k in [-1,1]:
        berm(k)
    roof()
    gallery_lock.build()
    gallery_furnish.build()
