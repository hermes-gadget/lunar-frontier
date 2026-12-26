"""S13 continuous steel guideway. Cross-sections are unwrapped by rail distance."""
from math import atan,degrees,hypot,pi
from fabricate import X,Y,Z,V,TOP,Basis,part,bar,rod,wall
import fabricate as fab
from metallurgy import control
from hardware import solid
from track import arrow
from cold import stencil
import route


def station(x):
    return Basis((x,0,route.height(x)),X+route.grade(x)*Z,Y)


def section(seg,profile,mat,y=0.,smooth=False):
    """Sweep a closed YZ silhouette. The head surface uses the surveyed samples."""
    previous=None
    loop_length=[0.]
    for a,b in zip(profile,profile[1:]+profile[:1]):
        loop_length.append(loop_length[-1]+hypot(b[0]-a[0],b[1]-a[1]))
    for x in route.cuts(seg):
        g=station(x)
        length=route.chainage(x)
        loop=fab.ACTIVE.loop(g.p(0,y+offset,z) for offset,z in profile)
        if previous:
            fab.connect(previous,loop,mat,smooth,uv=(loop_length,last,length))
        else:
            fab.ACTIVE.face(loop[::-1],mat)
        previous,last=loop,length
    fab.ACTIVE.face(loop,mat)


def strip(seg,y,z,w,h,mat,fillet=.015):
    a,b=w*.5,h*.5
    c=min(a*.71,b*.71,fillet)
    edge=[(-a+c,-b),(a-c,-b),(a,-b+c),(a,b-c),(a-c,b),(-a+c,b),(-a,b-c),(-a,-b+c)]
    section(seg,[(u,v+z) for u,v in edge],mat,y,True)


def crown(seg):
    # A continuous flat 114 mm wearing strip and a flared foot at each rail.
    for k in (-1,1):
        web=[(-.075,-.211),(.075,-.211),(.079,-.194),(.063,-.173),
             (.027,-.163),(.019,-.087),(.048,-.071),(.065,-.065),
             (.065,-.024),(.058,-.014),(-.058,-.014),(-.065,-.024),
             (-.065,-.065),(-.048,-.071),(-.019,-.087),(-.027,-.163),
             (-.063,-.173),(-.079,-.194)]
        section(seg,web,'iron',k*route.RACK)
        cap=[(-.065,-.025),(.065,-.025),(.065,-.011),
             (.057,0.),(-.057,0.),(-.065,-.011)]
        section(seg,cap,'bright',k*route.RACK)
        strip(seg,k*.219,-.174,.054,.158,'graphite',.007)
        strip(seg,k*.219,-.094,.039,.024,'copper',.004)
    strip(seg,0,-.206,.373,.231,'slate')


def rack(seg):
    """Magnetic traction blocks and the centreline anti-runback rack."""
    count=24 if seg=='span' else 36
    a,b=route.cuts(seg)[0],route.cuts(seg)[-1]
    for i in range(count):
        x=a+(i+.5)*(b-a)/count
        g=station(x)
        g.plate((0,0,-.272),(.144,1.332,.124),'iron',.012,0,1)
        g.plate((0,0,-.097),(.444,.319,.051),'rubber',.018,0,1)
        for k in (-1,1):
            g.plate((0,.321*k,-.184),(.113,.081,.06),'satin',.007,0,1)
            g.stud(0,.32*k,-.151,.02,'bright','iron')
            if i%3==0:
                g.plate((0,k*.136,-.065),(.346,.031,.019),'bay',.005,0,1)
        if i%3==0:
            q=g.at(0,0,-.068,-pi*.5)
            arrow(q,0,-.087,0,.119,.172,'orange')
            arrow(q,0,.073,0,.119,.172,'orange')
        else:
            for j in (-1,1):
                g.plate((j*.106,0,-.063),(.114,.211,.026),'titanium',.009,0,1)
                g.plate((j*.106,0,-.048),(.056,.182,.008),'graphite',0,0)


def deck(seg):
    part(seg.title()+'Deck')
    # Bent return edges, an underfloor services void and two external bus ducts.
    profile=[(-.714,-.758),(.714,-.758),(.931,-.517),(.931,-.328),
             (.826,-.237),(.676,-.237),(.604,-.298),(-.604,-.298),
             (-.676,-.237),(-.826,-.237),(-.931,-.328),(-.931,-.517)]
    section(seg,profile,'indigo')
    strip(seg,0,-.776,1.371,.101,'graphite')
    for k in (-1,1):
        strip(seg,.904*k,-.421,.153,.152,'slate')
        strip(seg,.969*k,-.412,.078,.076,'apricot')
        strip(seg,.793*k,-.159,.197,.196,'graphite',.024)
        strip(seg,.793*k,-.091,.204,.083,'satin')
        strip(seg,.605*k,-.224,.087,.055,'iron')
    part(seg.title()+'Rail')
    crown(seg)
    rack(seg)


def glide(seg):
    """Side brake housings and insulated live guide lights."""
    prefix=seg.title()
    a,b=route.cuts(seg)[0],route.cuts(seg)[-1]
    n=6 if seg=='span' else 9
    for i in range(n):
        x=a+(b-a)*(i+.5)/n
        g=station(x)
        for k in (-1,1):
            q=Basis(g.p(0,k*.803,-.083),-k*g.u,g.n)
            part(prefix+'Brake')
            q.plate((0,.113,0),(.746,.268,.164),'indigo',.048,.005,2)
            q.plate((0,.132,.071),(.634,.139,.043),'perlite',.026,.003,2)
            q.plate((0,.131,.094),(.428,.068,.018),'graphite',.021,.002)
            for side in (-1,1):
                q.stud(.274*side,.133,.094,.014)
            q.plate((0,.231,0),(.454,.076,.152),'slate',.021,.003,2)
            control(prefix+'Signal','Guide strips along the live side of this section.')
            q.plate((0,.131,.104),(.336,.029,.013),'guide',.008,.001)
            q.plate((0,.269,.006),(.403,.017,.107),'guide',.009,.001)


def end_face(sign):
    """Ground-level rail keys use the same amber intake and cyan delivery pairing."""
    prefix='Inbound' if sign<0 else 'Outbound'
    tone='bay' if sign<0 else 'cerulean'
    part(prefix+'Apron')
    g=wall('x',sign,23.889,0,.635)
    g.plate((0,0,0),(1.88,.597,.124),'graphite',.071,.009)
    g.plate((0,0,.043),(1.692,.477,.073),tone,.051,.005)
    g.plate((0,0,.063),(1.096,.546,.035),'indigo',.026,.003)
    for k in (-1,1):
        q=g.at(k*.683,0,.073)
        q.plate((0,0,0),(.227,.37,.016),'rubber',.023,.003)
        q.disc((0,0,.008),.084,.019,'satin',12,.002)
        q.disc((0,0,.016),.053,.015,'graphite',10,.002)
        for j in (-1,1):
            q.stud(0,j*.138,.008,.017)
    for k in (-1,1):
        y=k*.796
        p=station(sign*23.291).at(0,y,0,-pi*.5)
        p.plate((0,0,-.061),(.214,1.321,.238),'graphite',.022,.004)
        p.plate((0,0,.047),(.189,1.299,.061),tone,.013,.002)
        for j in range(5):
            arrow(p,0,(j-2)*.221,.079,.131,.124,'white')
        h=wall('y',k,1.128,-k*sign*23.65,.812)
        h.plate((0,0,-.096),(.607,.591,.206),'iron',.031,.005)
        h.plate((0,0,0),(.652,.691,.067),'satin',.063,.005)
        h.plate((0,0,.033),(.594,.633,.061),'graphite',.044,.005)
        h.plate((0,.047,.064),(.538,.304,.022),tone,.019,.002)
        stencil(h,'IN' if sign<0 else 'OUT',0,.045,.078,.157,'white')
        h.stripes(0,-.191,.068,.411,.091,tone,5)
        h.studs(0,0,.063,.501,.535,.017)


def collision(seg):
    """A continuous solid below the moving shuttle, including both eased ends."""
    a,b=route.cuts(seg)[0],route.cuts(seg)[-1]
    if seg=='span':
        solid('SpanDeck',(0,0,route.CROWN-.323),(12.,2.356,1.112))
        return
    span=[a,a+1.,a+2.,b-2.,b-1.,b]
    for i,(x0,x1) in enumerate(zip(span,span[1:])):
        y0,y1=route.height(x0),route.height(x1)
        length=hypot(x1-x0,y1-y0)
        angle=atan((y1-y0)/(x1-x0))
        g=Basis(((x0+x1)*.5,0,(y0+y1)*.5),V((x1-x0,0,y1-y0)),Y)
        solid(seg.title()+'Deck'+str(i),g.p(0,0,-.306),
              (length+.031,2.281,1.044),rotation=[0.,0.,degrees(angle)])


def build(segment):
    deck(segment)
    glide(segment)
    collision(segment)
    if segment!='span':
        end_face(-1 if segment=='inbound' else 1)
