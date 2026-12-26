"""Three recognisable load silhouettes on a single keyed pallet standard."""
from math import cos,sin,tau,pi,sqrt
from random import Random
import fabricate as fab
from fabricate import X,Y,Z,TOP,Basis,V,wall,rod,bar,flex,hose,part,connect,sheet
from common import marker,crest


def pallet(color):
    TOP.plate((0,0,.039),(.676,1.027,.078),'iron',.042,.008)
    TOP.plate((0,0,.087),(.714,1.064,.064),'graphite',.043,.008)
    TOP.plate((0,0,.117),(.682,1.028,.037),color,.037,.006)
    TOP.studs(0,0,.137,.584,.907,.017,hero=True)
    for s in (-1,1):
        f=wall('x',s,.327)
        f.plate((0,.078,.011),(.798,.045,.024),'orange',.011,.002)
        for j in (-1,1):
            f.plate((j*.294,.063,.018),(.136,.071,.026),'rubber',.013,.003)
            f.stud(j*.294,.067,.032,.019,hero=True)
    marker('Base',(0,0,0))


def nugget(p,r,rng):
    """An irregular solid with a chipped edge and several mineral facets."""
    a=rng.uniform(0,tau)
    g=TOP.at(*p,angle=a)
    n=rng.randint(6,9)
    sv=rng.uniform(.58,1.18)
    sh=rng.uniform(.68,1.25)
    lean=rng.uniform(-.31,.31)
    values=[rng.uniform(.78,1.14) for _ in range(n)]
    m=rng.choice(['gravel','gravel','basalt','basalt','dust','ore'])
    prev=None
    for i,(radius,h) in enumerate([(.61,-.66),(.94,-.1),(.736,.446),(.356,.714)]):
        pts=[]
        for k in range(n):
            t=tau*(k+rng.uniform(-.136,.136))/n
            scale=r*radius*values[k]*rng.uniform(.834,1.13)
            height=r*(h+rng.uniform(-.131,.131))*sh
            pts.append(g.p(scale*cos(t)+height*lean,scale*sv*sin(t),height))
        ring=fab.ACTIVE.loop(pts)
        if prev is not None:
            for j in range(n):
                k=(j+1)%n
                coat=m if i<3 or rng.random()<.79 else 'ore'
                fab.ACTIVE.face((prev[j],prev[k],ring[k]),coat)
                fab.ACTIVE.face((prev[j],ring[k],ring[j]),coat)
        else:
            fab.ACTIVE.face(ring[::-1],m)
        prev=ring
    fab.ACTIVE.face(ring,m)


def ore():
    part('OreCrate')
    pallet('bay')
    TOP.plate((0,0,.289),(.606,.924,.351),'graphite',.047,.012)
    for s in (-1,1):
        g=wall('x',s,.314)
        g.plate((0,.321,0),(.981,.418,.044),'blue',.047,.009)
        g.plate((0,.467,.023),(.936,.091,.027),'bay',.013,.004)
        for i in range(7):
            g.plate(((i-3)*.131,.272,.022),(.106,.177,.028),'slate',.027,.004,2)
        g.plate((0,.364,.037),(.342,.133,.018),'shell',.013,.003)
        g.label('ORE',0,.368,.048,.074,'ink',gap=.347,weight=.15)
        f=wall('y',s,.476)
        f.plate((0,.301,0),(.599,.367,.047),'linen',.027,.006)
        f.plate((0,.378,.026),(.494,.138,.025),'graphite',.023,.004)
        f.label('ORE',0,.378,.041,.071,'white',gap=.282,weight=.144)
        f.stripes(0,.199,.025,.488,.057,'ink',9)
        for j in (-1,1):
            TOP.plate((j*.313,s*.464,.337),(.089,.096,.488),'iron',.018,.004)
            TOP.plate((j*.313,s*.464,.548),(.095,.106,.072),'bay',.018,.005)
            TOP.stud(j*.313,s*.464,.587,.021)
    TOP.frame((0,0,.528),(.68,1.013,.065),(.574,.911),'bay',.031,.021,.006,3)
    TOP.frame((0,0,.562),(.661,.994,.019),(.616,.94),'saffron',.027,.014,.004,2)
    part('OreAggregate')
    def height(x,y):
        return .544+.147*max(0,(1-(x/.296)**2)*(1-(y/.464)**2))
    rows=[]
    rng=Random(4732)
    for k in range(13):
        row=[]
        for j in range(10):
            x=(j/9-.5)*.594
            y=(k/12-.5)*.943
            row.append(V((x,y,height(x,y)+rng.uniform(-.022,.022))))
        rows.append(row)
    sheet(rows,'basalt',smooth=False)
    for i in range(74):
        r=rng.uniform(.037,.089) if i<56 else rng.uniform(.012,.039)
        x=rng.uniform(-.281+r,.281-r)
        y=rng.uniform(-.438+r,.438-r)
        nugget((x,y,height(x,y)+r*.335),r,rng)
    for k in range(8):
        x=rng.uniform(-.153,.153)
        y=rng.uniform(-.274,.274)
        nugget((x,y,height(x,y)+.056),rng.uniform(.07,.101),rng)
    marker('Pickup',(0,0,.894))


def cassette():
    part('CassetteStack')
    pallet('slate')
    for k in range(4):
        z=.176+k*.153
        TOP.plate((0,0,z),(.674,1.017,.102),'slate',.057,.009)
        TOP.plate((0,0,z+.057),(.657,.998,.093),'linen',.049,.009)
        TOP.frame((0,0,z+.093),(.622,.97,.033),(.529,.852),
                  'bright',.04,.022,.005,3)
        for s in (-1,1):
            f=wall('x',s,.328)
            f.plate((0,z+.041,.004),(.879,.083,.026),'graphite',.014,.003)
            f.plate((0,z+.039,.017),(.328,.043,.018),'mint',.008,.002)
            for j in (-1,1):
                f.stud(j*.398,z+.041,.021,.014)
            f=wall('y',s,.51)
            f.plate((0,z+.044,.006),(.482,.081,.013),'blue',.016,.002)
            f.plate((0,z+.044,.013),(.353,.045,.016),'white',.008,.002)
            for i in (-1,1):
                f.stud(i*.223,z+.044,.013,.012)
    z=.746
    TOP.plate((0,0,z),(.528,.842,.036),'blue',.047,.006,4)
    for s in (-1,1):
        h=TOP.at(0,0,z+.023,s*.38)
        h.plate((0,0,0),(.067,.82,.032),'titanium',.013,.003)
    TOP.plate((0,0,z+.042),(.357,.212,.035),'shell',.026,.005)
    TOP.label('FRAME',0,0,z+.061,.058,'ink',weight=.163)
    for s in (-1,1):
        TOP.plate((0,.289*s,.477),(.716,.098,.654),'bay',.018,.007)
        TOP.plate((0,.289*s,.804),(.721,.076,.023),'orange',.009,.002)
        TOP.frame((0,.289*s,.819),(.137,.128,.021),(.079,.072),
                  'iron',.019,.009,.003,3)
        for i in (-1,1):
            f=wall('x',s,.358)
            f.plate((.289*i,.542,.003),(.124,.164,.014),'graphite',.016,.003)
            f.stripes(.289*i,.536,.012,.098,.066,'white',3)
    marker('Pickup',(0,0,.87))


def ice():
    part('IceDrums')
    pallet('mint')
    for s in (-1,1):
        center=.245*s
        g=TOP.at(0,center)
        g.radial((0,0,0),[(.159,.128),(.197,.144),(.214,.184),(.217,.231),
                 (.217,.716),(.209,.759),(.172,.802),(.111,.825),(.092,.844)],'ice',30)
        for z in (.236,.716):
            g.disc((0,0,z),.233,.091,'graphite',26)
            g.disc((0,0,z+.022),.236,.029,'bright',26)
            g.disc((0,0,z-.013),.234,.038,'mint',26)
        g.disc((0,0,.477),.221,.167,'blue',30)
        g.disc((0,0,.853),.105,.057,'slate',18)
        g.disc((0,0,.894),.077,.052,'brass',12)
        g.disc((0,0,.921),.083,.041,'mint',12)
        for i in (-1,1):
            # Clip to the exposed side of the restraint. Keep the identifier
            # outside the handle, readable from beside the track.
            f=wall('x',i,.283,i*center)
            f.plate((0,.472,.018),(.243,.164,.039),'mint',.023,.004)
            f.label('ICE',0,.478,.041,.067,'white',gap=.273,weight=.146)
        f=wall('y',s,.449)
        f.plate((0,.469,.014),(.273,.151,.029),'shell',.026,.004)
        f.label('H2O',0,.47,.032,.062,'blue',weight=.15)
        for i in (-1,1):
            rod(g.p(.269*i,0,.125),g.p(.269*i,0,.87),.027,'titanium',14)
            for h in [.293,.673]:
                g.plate((.257*i,0,h),(.138,.097,.057),'iron',.021,.005)
        hose([g.p(-.268,0,.826),g.p(-.269,0,.92),g.p(-.241,0,.963),
              g.p(-.179,0,.981),g.p(.179,0,.981),g.p(.241,0,.963),
              g.p(.269,0,.92),g.p(.268,0,.826)],.027,'mint',12)
        g.plate((0,0,.981),(.337,.082,.063),'blue',.016,.005)
        g.plate((0,0,1.016),(.197,.049,.014),'ice',.01,.002)
    marker('Pickup',(0,0,1.025))
