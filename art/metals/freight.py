"""Six kinds of loaded T01 pallet. Detail and distant silhouettes share the same feet."""
from math import sin,cos,pi,tau
from random import Random
import fabricate as fab
from fabricate import TOP,X,Y,Z,Basis,V,wall,part,rod,bar,hose,flex,sheet
from common import marker
from cargo import pallet as shoe,nugget
from distant import block
from metallurgy import PALETTES


def ticket(f,title,x,y,z,w,h,col):
    f.plate((x,y,z),(w,h,.021),'graphite',.018,.004)
    f.plate((x,y,z+.012),(w-.021,h-.022,.013),col,.016,.003)
    size=min(h*.458,(w-.067)/(.962*len(title)))
    f.label(title,x,y+.003,z+.021,size,'ink' if col=='saffron' else 'white',
            gap=.236,weight=.151)
    for k in (-1,1):
        f.stud(x+(w*.5-.022)*k,y,z+.019,.009)


def fines(far,ilmenite):
    """An open quartz skip and a pair of magnetically restrained dark ore bins."""
    rng=Random(11784 if ilmenite else 3947)
    mt='brick' if ilmenite else 'saffron'
    title='ILMENITE' if ilmenite else 'SILICA'
    minerals=['blackstone','spinel','oxide','iron'] if ilmenite else ['quartz','chalk','sand','linen']
    centers=(-.243,.243) if ilmenite else (0.,)
    depth=.463 if ilmenite else .962
    roof=.588 if ilmenite else .535
    if far:
        block((0,0,.364),(.657,.986,.48),'slate' if ilmenite else 'linen',.023)
        block((0,0,.421),(.67,.997,.124),mt)
        block((0,0,roof),(.686,1.006,.112),mt,.023)
        block((0,0,roof+.057),(.601,.913,.067),minerals[0])
        for side in (-1,1):
            for j in [-1,1]:
                block((side*.312,j*.468,.373),(.089,.099,.48),'graphite')
        if ilmenite:
            block((0,0,.669),(.686,.078,.239),'brick')
        for j in range(4):
            for i in range(3):
                x=(i-1)*.171
                y=(j-1.5)*.229
                h=roof+.196+rng.uniform(-.053,.044)+.034*(i==1)
                TOP.radial((x,y,0),[(.121,roof+.039),(.101,h-.064),(.049,h)],
                           minerals[(i+2*j)%3],5,True,False)
        return
    TOP.plate((0,0,roof*.5+.051),(.629,.967,roof-.073),'graphite',.063,.014)
    for side in (-1,1):
        f=wall('x',side,.314)
        f.plate((0,.34,0),(.977,.419,.043),'slate' if ilmenite else 'linen',.039,.006)
        for i in range(7):
            x=(i-3)*.127
            f.plate((x,.288,.026),(.108,.244,.028),'graphite' if ilmenite else 'shadow',.022,.004)
            f.plate((x,.269,.037),(.028,.138,.017),'iron',.009,.002,1)
        ticket(f,title,0,.397,.024,.574,.143,mt)
        f=wall('y',side,.474)
        f.plate((0,.336,0),(.604,.424,.052),'graphite' if ilmenite else 'shadow',.032,.007)
        ticket(f,title,0,.374,.026,.492,.139,mt)
        f.stripes(0,.216,.029,.499,.04,'white' if ilmenite else 'ink',9)
        for j in (-1,1):
            h=TOP.at(side*.309,.462*j)
            h.plate((0,0,.35),(.082,.096,.442),'blue',.016,.004)
            h.plate((0,0,roof),(.097,.122,.113),mt,.018,.006)
            h.stud(0,0,roof+.059,.02,hero=True)
    for y0 in centers:
        g=TOP.at(0,y0)
        g.frame((0,0,roof-.034),(.687,depth+.019,.119),(.586,depth-.071),mt,.044,.018,.007,4)
        g.frame((0,0,roof+.016),(.665,depth+.004,.043),(.617,depth-.039),'bright',.026,.017,.004,2)
        def height(x,y):
            return roof+.038+.138*max(0,(1-(x/.304)**2)*(1-(y/(depth*.5))**2))
        rows=[]
        for i in range(10):
            y=(i/9-.5)*(depth-.051)
            row=[]
            for j in range(8):
                x=(j/7-.5)*.602
                row.append(g.p(x,y,height(x,y)+rng.uniform(-.014,.013)))
            rows.append(row)
        sheet(rows,minerals[0],smooth=False)
        # Use the shared chipped-rock section, with a different mineral for each face.
        first=len(fab.ACTIVE.surfaces)
        for i in range(44 if ilmenite else 86):
            r=rng.uniform(.031,.084)
            x=rng.uniform(-.269+r,.269-r)
            y=rng.uniform(-depth*.44+r,depth*.44-r)
            nugget(g.p(x,y,height(x,y)+.216*r),r,rng)
        for i in range(5):
            x=rng.uniform(-.142,.129)
            y=rng.uniform(-depth*.174,depth*.181)
            nugget(g.p(x,y,height(x,y)+.044),rng.uniform(.089,.113),rng)
        remap=dict(zip(('basalt','gravel','dust','ore'),minerals))
        old=fab.ACTIVE.surfaces[first:]
        fab.ACTIVE.surfaces[first:]=[(remap.get(m,m),smooth) for m,smooth in old]
    if ilmenite:
        f=wall('y',1)
        f.frame((0,.488,0),(.712,.746,.067),(.624,.639),'brick',.044,.024,.008,3)
        f.plate((0,.858,0),(.36,.023,.092),'bright',.008,.002)
        TOP.plate((0,0,.883),(.204,.081,.024),'graphite',.014,.003)
        TOP.stripes(0,0,.896,.173,.044,'white',4)
    else:
        for side in [-1,1]:
            f=wall('x',side,.313)
            f.plate((0,.503,.023),(.725,.039,.022),'saffron',.009,.002)


def billets(far):
    """Cut stock lies along the direction of travel, held by two field bands."""
    f=Basis((0,0,0),-X,Z)
    for j in range(4):
        for i in range(3-(j%2)):
            x=.187*(i-1+.5*(j%2))
            z=.236+.165*j
            if far:
                f.disc((x,z,0),.092,.976-(i%2)*.043,'billet' if j%2 else 'titanium',8,0)
                continue
            length=.476-.017*(i%2)
            f.radial((x,z,0),[(.079,-length),(.092,-length+.01),
                     (.092,length-.01),(.079,length)],'billet',14,True,False,pi/14)
            for k in (-1,1):
                h=wall('y',k,length).at(x*k,z)
                h.rim((0,0,.001),.073,.063,.006,'iron',14,.001)
                h.disc((0,0,.002),.037,.008,'titanium',12)
                h.line((-.018,-.008),(.023,.014),.008,.007,'blue')
    if far:
        for j in [-1,1]:
            for side in [-1,1]:
                block((side*.328,j*.281,.471),(.041,.104,.681),'cobalt')
            block((0,j*.281,.856),(.69,.113,.071),'cobalt')
            block((j*.342,0,.521),(.033,.519,.134),'cobalt')
        return
    for k in [-1,1]:
        f=wall('y',k,.286)
        f.frame((0,.503,0),(.696,.762,.103),(.571,.681),'cobalt',.058,.026,.009,4)
        f.frame((0,.503,.044),(.681,.748,.024),(.647,.714),'bright',.043,.027,.003,3)
        TOP.plate((0,k*.284,.855),(.623,.08,.024),'graphite',.011,.003)
        for side in [-1,1]:
            g=TOP.at(.247*side,k*.287)
            g.plate((0,0,.882),(.109,.151,.067),'iron',.027,.006)
            g.stud(0,0,.918,.023,hero=True)
        g=wall('x',k,.313)
        g.plate((0,.48,.019),(.739,.263,.035),'graphite',.031,.007)
        ticket(g,'TITANIUM',0,.48,.031,.658,.164,'cobalt')
        for i in (-1,1):
            f.stud(i*.316,.319,.053,.019,hero=True)
            f.stud(i*.316,.669,.053,.019,hero=True)
        f=wall('y',k,.479)
        f.plate((0,.16,.007),(.508,.071,.041),'cobalt',.011,.003)
        f.label('BILLET',0,.162,.029,.038,'white',gap=.32)


def panes(far):
    """Interleaved optical blanks with milky edges and protective corner shoes."""
    for j in range(5):
        x=(j-2)*.126
        h=.798+.046*(2-abs(j-2))
        if far:
            block((x,0,h/2+.062),(.072,.911,h-.126),'crystal' if j%2==0 else 'polish',.017)
            block((x,0,h),(.078,.916,.047),'jade')
        else:
            f=wall('x',1,x)
            f.plate((0,(h+.156)/2,0),(.908,h-.156,.059),'crystal',.041,.011,5)
            f.frame((0,(h+.156)/2,0),(.916,h-.153,.064),
                    (.893,h-.177),'polish',.039,.027,.002,5)
            f.plate((0,h-.004,0),(.793,.018,.059),'ice',.006,.002)
            for sign in [-1,1]:
                f.plate((.393*sign,h-.024,0),(.142,.066,.087),'jade',.018,.004)
                f.plate((.242*sign,h-.007,0),(.067,.041,.076),'white',.008,.003)
    for k in [-1,1]:
        if far:
            block((.331*k,0,.356),(.049,1.002,.438),'jade')
            block((0,.455*k,.282),(.721,.087,.298),'linen')
            block((.345*k,0,.393),(.036,.57,.156),'white')
            continue
        g=wall('x',k,.31)
        g.plate((0,.328,.016),(.972,.396,.036),'jade',.037,.006)
        g.plate((0,.383,.031),(.881,.186,.029),'graphite',.024,.004)
        ticket(g,'GLASS',0,.381,.034,.578,.158,'jade')
        g.plate((0,.515,.041),(.938,.059,.032),'bright',.014,.004)
        for side in [-1,1]:
            TOP.plate((k*.325,side*.431,.409),(.072,.129,.56),'iron',.021,.004)
            TOP.plate((k*.325,side*.431,.696),(.083,.144,.066),'jade',.016,.003)
            TOP.stud(k*.325,side*.431,.731,.019,hero=True)
        f=wall('y',k,.466)
        f.plate((0,.293,.008),(.642,.311,.073),'linen',.031,.006)
        f.plate((0,.45,.023),(.676,.043,.061),'blue',.013,.004)
        ticket(f,'GLASS',0,.313,.04,.414,.134,'jade')
        f.plate((0,.644,.017),(.651,.079,.056),'titanium',.022,.005)
        for j in range(5):
            f.plate(((j-2)*.126,.633,.046),(.078,.09,.019),'jade',.014,.004)
            f.stud((j-2)*.126,.636,.057,.011,hero=True)


def valves(far):
    """Two upright stop valves. Bonnet bolts, welded flanges and red hand wheels."""
    for side in (-1,1):
        g=TOP.at(0,side*.247)
        through=Basis(g.p(0,0,.371),Y,Z)
        if far:
            g.disc((0,0,.384),.162,.488,'brass',10,0)
            g.disc((0,0,.704),.087,.29,'billet',8,0)
            through.disc((0,0,0),.114,.657,'titanium',8,0)
            for k in (-1,1):
                through.disc((0,0,.294*k),.172,.073,'carmine',8,0)
            g.rim((0,0,.89),.216,.149,.081,'carmine',14,0)
            for j in range(3):
                g.at(0,0,0,j*tau/3).plate((.081,0,.89),(.168,.027,.055),'carmine',0,0,1)
            continue
        g.plate((0,0,.168),(.631,.276,.076),'slate',.037,.009)
        for j in [-1,1]:
            g.plate((.212*j,0,.236),(.117,.206,.149),'iron',.033,.007)
        through.disc((0,0,0),.113,.597,'titanium',22)
        for j in [-1,1]:
            f=Basis(g.p(.283*j,0,.371),j*Y,Z)
            f.disc((0,0,0),.166,.088,'brass',24)
            f.rim((0,0,.038),.171,.108,.04,'titanium',24)
            f.disc((0,0,.052),.108,.042,'carmine',16)
            f.disc((0,0,.071),.076,.018,'graphite',20)
            for i in range(8):
                f.at(0,0,0,i*tau/8).stud(.139,0,.06,.013,hero=True)
        g.radial((0,0,0),[(.089,.168),(.144,.238),(.164,.327),(.156,.421),
                 (.139,.478),(.103,.51),(.101,.587)],'gilt',22)
        g.disc((0,0,.562),.149,.067,'iron',24)
        g.disc((0,0,.604),.158,.041,'bright',24)
        for j in range(8):
            g.at(0,0,0,tau*j/8).stud(.129,0,.623,.016,hero=True)
        g.disc((0,0,.683),.07,.164,'copper',14)
        g.disc((0,0,.792),.046,.151,'bright',14)
        for j in range(4):
            g.disc((0,0,.771+.019*j),.054,.009,'titanium',16,.001)
        g.disc((0,0,.881),.088,.107,'carmine',14)
        g.disc((0,0,.938),.041,.026,'titanium',6)
        g.rim((0,0,.904),.219,.169,.066,'carmine',28,.011)
        for j in range(4):
            f=g.at(0,0,0,tau*j/4+side*.311)
            f.plate((.127,0,.895),(.155,.046,.052),'carmine',.014,.007)
        f=wall('y',side,.396)
        ticket(f,'VALVES',0,.398,.021,.318,.126,'carmine')
        f.plate((0,.426,-.022),(.357,.216,.073),'blue',.033,.007)
    if not far:
        for side in (-1,1):
            f=wall('x',side,.313)
            for j in (-1,1):
                f.plate((j*.247,.547,-.014),(.057,.118,.063),'iron',.018,.004)
            f.plate((0,.609,.001),(.628,.099,.049),'slate',.026,.005)
            ticket(f,'VALVES',0,.608,.024,.473,.124,'carmine')


def optics(far):
    """Matched survey objectives on a felted bed. The inner coating appears blue."""
    if far:
        block((0,0,.369),(.676,.976,.466),'iris',.023)
        block((0,0,.594),(.684,.991,.067),'chute',.024)
    else:
        TOP.plate((0,0,.369),(.673,.977,.488),'iris',.071,.016,5)
        TOP.plate((0,0,.59),(.697,.994,.096),'blue',.058,.011)
        TOP.plate((0,0,.627),(.652,.971,.046),'rubber',.057,.009)
    for k in [-1,1]:
        g=TOP.at(0,.244*k)
        h=Basis(g.p(0,0,.749),g.u,g.v*.866+g.n*.5*k)
        if far:
            h.disc((0,0,0),.215,.142,'iron',12,0)
            h.disc((0,0,.079),.181,.036,'lens',12,0)
            h.rim((0,0,.091),.211,.159,.036,'iris',12,0)
            block((.344*k,0,.416),(.032,.581,.119),'white')
            continue
        for j in [-1,1]:
            g.plate((.165*j,0,.694),(.108,.245,.149),'slate',.037,.008)
        g.disc((0,0,.669),.137,.044,'iron',22)
        h.radial((0,0,0),[(.144,-.119),(.181,-.088),(.209,-.044),(.213,.051),
                 (.194,.091)],'titanium',28)
        for j in range(3):
            h.rim((0,0,-.036+.043*j),.219,.193,.029,'iris' if j else 'iron',28)
        h.rim((0,0,.098),.206,.152,.052,'graphite',32,.005)
        h.rim((0,0,.12),.203,.179,.019,'bright',32,.003)
        h.rim((0,0,.122),.167,.152,.022,'brass',28,.003)
        h.radial((0,0,0),[(.151,.104),(.152,.121),(.133,.132),(.093,.147),
                 (.038,.156),(.011,.157)],'lens',36)
        h.rim((0,0,.143),.112,.106,.013,'optical',28,.001)
        h.disc((.041,.047,.157),.024,.009,'ice',18)
        h.disc((.067,.027,.151),.011,.008,'white',10)
        for i in range(8):
            h.at(0,0,0,i*tau/8).stud(.192,0,.131,.009,hero=True)
        f=wall('x',k,.312)
        f.plate((0,.348,.012),(.928,.335,.039),'blue',.043,.007)
        ticket(f,'LENSES',0,.378,.025,.549,.141,'iris')
        for j in [-1,1]:
            f.plate((.373*j,.378,.021),(.107,.465,.041),'bright',.017,.004)
            f.stud(.373*j,.538,.046,.018)
        f=wall('y',k,.477)
        ticket(f,'OPTICS',0,.396,.016,.418,.15,'iris')


def pallet(model,far):
    name,col,label=PALETTES[model]
    part(name)
    if far:
        marker('Base',(0,0,0))
        block((0,0,.057),(.711,1.058,.114),'graphite',.023)
        block((0,0,.124),(.697,1.037,.041),col)
    else:
        shoe(col)
    if model in ('silica','ilmenite'):
        fines(far,model=='ilmenite')
    else:
        {'glass':panes,'titanium':billets,'valves':valves,'lenses':optics}[model](far)
    marker('Pickup',(0,0,1.025))
