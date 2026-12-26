"""Meridian's optical converter, tracking camera and radial heat rejector."""
from math import sin,cos,tau,pi,sqrt,hypot
from random import Random
from fabricate import Basis,wall,part,bar,flex
from cold import stencil
from common import marker,moving
import blueprint as plan


def sector(f,start,end,r0,r1,z,t,material,steps=8):
    angles=[start+(end-start)*i/steps for i in range(steps+1)]
    shape=[(r1*cos(a),r1*sin(a)) for a in angles]
    shape.extend((r0*cos(a),r0*sin(a)) for a in reversed(angles))
    f.patch(shape,z,t,material)


def trimmed_cell(points,radius):
    """Trim peripheral cells at the circular seal. All cuts in tangent planes."""
    for i in range(72):
        normal=cos(i*tau/72),sin(i*tau/72)
        output=[]
        for a,b in zip(points[-1:]+points[:-1],points):
            da=a[0]*normal[0]+a[1]*normal[1]-radius
            db=b[0]*normal[0]+b[1]*normal[1]-radius
            if da*db<0.:
                k=da/(da-db)
                output.append((a[0]+(b[0]-a[0])*k,a[1]+(b[1]-a[1])*k))
            if db<=0.:
                output.append(b)
        points=output
    return points


def convert(face):
    """A packed mosaic with isolated bus contacts and a split medial trace."""
    rng=Random(1142)
    pitch=.119
    radius=pitch-.0027
    cut=1.947
    count=0
    tones=('nightcell','nightcell','nightcell','indigocell','bluecell')
    for row in range(-12,13):
        for col in range(-10,11):
            x=pitch*sqrt(3.)*(col+.5*(row%2))
            y=pitch*row*1.5
            d=hypot(x,y)
            if d>cut+radius-.012:
                continue
            if hypot(x-1.238,y-1.071)<.101 or d<.1:
                continue
            corners=[(x+radius*cos((k+.5)*tau/6),y+radius*sin((k+.5)*tau/6))
                     for k in range(6)]
            trimmed=d+radius>cut
            if trimmed:
                corners=trimmed_cell(corners,cut)
                if len(corners)<3:
                    continue
            count+=1
            face.patch(corners,.132,.026,rng.choice(tones))
            if trimmed:
                continue
            g=face.at(x,y,0)
            for s in (-1,1):
                g.line((s*.036,-.089),(s*.036,.089),.1462,.0034,'trace')
                g.line((s*.036,-.008),(s*.036,.008),.1475,.0057,'contact')
            for j in (-1,0,1):
                g.line((-.094,j*.049),(.094,j*.049),.147,.0024,'gate')
    assert 290<count<390,count
    print('Conversion tiles',count,flush=True)


def collectors(f):
    """Six independent sector buses lead into the replaceable outer cassettes."""
    f.disc((0,0,.122),.124,.101,'graphite',6,.004,pi/6)
    f.disc((0,0,.172),.089,.042,'iron',6,.003,pi/6)
    f.disc((0,0,.197),.061,.012,'rubber',6,.002,pi/6)
    f.disc((0,0,.201),.032,.014,'opticblue',12,.002)
    for i in range(6):
        a=(i+.11)*tau/6
        g=f.at(0,0,0,a-pi/2)
        g.plate((0,1.027,.151),(.043,1.856,.017),'coal',.005,.001,1)
        for sign in (-1,1):
            g.plate((sign*.013,1.027,.159),(.008,1.846,.009),'contact',0.,0.)
        g.plate((0,1.906,.176),(.129,.144,.047),'satin',.018,.004)
        g.plate((0,1.925,.211),(.089,.12,.052),'bay',.013,.003)
        for h in (.546,1.042,1.538):
            g.plate((0,h,.164),(.051,.061,.021),'iron',.007,.001,1)


def guide(f):
    """Independent guide imager on a blackened, baffled sunshade."""
    q=f.at(1.238,1.071,.152)
    q.disc((0,0,0),.237,.053,'coal',20,.006)
    q.plate((0,0,.037),(.386,.394,.071),'perlite',.074,.008)
    q.studs(0,0,.075,.282,.296,.016,hero=True)
    q.radial((0,0,0),[(.173,.065),(.174,.131),(.154,.169),
                      (.161,.259),(.172,.288)],'slate',32)
    q.rim((0,0,.151),.183,.152,.039,'bay',32,.004)
    q.rim((0,0,.211),.169,.149,.028,'satin',32,.002)
    q.rim((0,0,.286),.177,.129,.084,'graphite',32,.004)
    q.rim((0,0,.322),.177,.145,.022,'perlite',32,.002)
    q.disc((0,0,.289),.131,.012,'void',32,0)
    q.rim((0,0,.299),.12,.104,.012,'gilt',32,0)
    q.disc((0,0,.311),.098,.038,'opticblue',36,.012)
    q.disc((0,0,.329),.068,.009,'opticdark',32,.003)
    q.rim((0,0,.337),.045,.039,.01,'lens',24,.002)
    q.disc((0,0,.343),.034,.007,'smoke',24,.001)
    q.disc((-.039,.042,.339),.012,.004,'crystalwhite',12,0)
    marker('GuideCamera',q.p(0,0,.349))
    q.plate((-.174,0,.132),(.069,.198,.082),'coal',.017,.003)
    part('FaceMarks',f.o)
    q.plate((-.174,0,.173),(.03,.131,.013),'guide',.009,.002)
    part('Elevation')


def rim(face):
    face.disc((0,0,-.006),2.104,.256,'rubber',96,.012)
    face.rim((0,0,.035),2.193,1.962,.329,'iron',96,.011)
    face.rim((0,0,.139),1.993,1.951,.029,'copper',96,.003)
    face.rim((0,0,.183),2.035,1.982,.044,'coal',96,.004)
    face.rim((0,0,.211),2.188,2.147,.042,'satin',96,.003)
    for i in range(12):
        angle=(i+.5)*tau/12
        a0,a1=angle-.253,angle+.253
        sector(face,a0,a1,2.003,2.158,.226,.064,
               'bay' if i in (1,6,10) else 'perlite')
        sector(face,a0+.009,a1-.009,2.175,2.21,.036,.189,'coal')
        g=face.at(0,0,0,angle-pi*.5)
        for k in (-1,1):
            g.stud(k*.406,2.046,.259,.024,hero=True)
            g.line((k*.278,2.02),(k*.288,2.094),.261,.014,'ink')
        if i in (0,2,4,6,8,10):
            g.plate((0,2.081,.257),(.418,.103,.044),'coal',.036,.005)
            part('FaceMarks',face.o)
            g.plate((0,2.081,.284),(.341,.046,.016),'guide',.017,.002,2)
            sector(face,angle-.073,angle+.073,2.206,2.218,.047,.058,'soft',5)
            part('Elevation')
        else:
            for k in range(-4,5):
                m=face.at(0,0,0,angle-pi*.5+k*.021)
                m.line((0,2.03),(0,2.085 if k else 2.129),.26,.017,'ink')
    q=face.at(0,-2.061,.246)
    q.plate((0,0,.036),(.761,.172,.074),'graphite',.032,.005)
    stencil(q,'O11',0,0,.076,.099,'white',.254,.156)
    for side in (-1,1):
        q.stripes(side*.249,0,.077,.113,.069,'orange',3)


def rejector(g):
    """Twelve exposed heat-pipe sectors with progressively wider fins."""
    g.rim((0,0,.131),2.186,1.983,.162,'perlite',96,.01)
    g.rim((0,0,.171),2.204,2.144,.053,'bay',96,.004)
    g.rim((0,0,.199),2.112,2.051,.047,'graphite',96,.005)
    for i in range(12):
        a=i*tau/12
        q=g.at(0,0,0,a-pi/2)
        sector(g,a-.231,a+.231,.539,2.031,.175,.101,'rad',8)
        for k in range(8):
            r=.671+.178*k
            t=2*(r-.064)*.187
            blade=Basis(q.p(0,r,.281),q.u,q.v*.853+q.n*.522)
            blade.plate((0,0,0),(t,.172,.038),'finblade',.024,.002,1)
            blade.line((-t*.457,.061),(t*.457,.061),.0196,.011,'slate')
        for k in (-1,1):
            tangent=a+.215*k
            p=g.at(0,0,0,tangent-pi/2)
            bar(p.p(0,.498,.272),p.p(0,2.018,.272),.044,.089,'iron',.008,.002)
            flex([p.p(0,.433,.354),p.p(0,.637,.371),p.p(0,1.723,.371),
                  p.p(0,1.957,.342),p.p(0,2.038,.195)],.024,'copper',8,2)
        q.plate((0,1.988,.236),(.37,.096,.133),'perlite',.021,.004)
        q.studs(0,1.988,.3,.285,.052,.012)
    g.disc((0,0,.224),.622,.189,'slate',36,.009)
    g.rim((0,0,.328),.614,.485,.101,'iron',36,.009)
    g.radial((0,0,0),[(.464,.309),(.464,.385),(.378,.493),(.329,.526)],'perlite',36)
    g.disc((0,0,.509),.307,.096,'graphite',32,.004)
    for i in range(12):
        q=g.at(0,0,0,i*tau/12)
        q.stud(0,.542,.38,.026,hero=True)
    g.rim((0,0,.561),.242,.207,.026,'bay',32,.002)
    stencil(g,'O11',0,0,.562,.133,'white',.151,.149)


def build():
    centre=(0.,0.,plan.PIVOT_Y)
    moving('Elevation',centre,'Absolute Godot local X elevation, 15 through 90 degrees.')
    f=wall('y',1,0,0,plan.PIVOT_Y)
    rim(f)
    convert(f)
    collectors(f)
    guide(f)
    rejector(wall('y',-1,0,0,plan.PIVOT_Y))
    for s in (-1,1):
        h=wall('x',s,2.119,0,plan.PIVOT_Y)
        h.disc((0,0,.037),.249,.139,'iron',24,.005)
        h.disc((0,0,.114),.203,.078,'bay',24,.004)
        h.disc((0,0,.207),.129,.181,'satin',24,.005)
    marker('Sightline',f.p(0,0,.146))
