"""Three inhabited alcoves, three project stations and their shared dayroom."""
from math import pi,tau,sin,cos,sqrt
from random import Random
import fabricate as fab
from fabricate import X,Y,Z,V,TOP,Basis,wall,part,rod,bar,hose,flex,sheet
from cabin import bedding,travel_mug,cargo_drawer,photo
from life import grow
from hatches import crest,pipe_union
from shared import PEOPLE,WALL,bay,surface,anchor,marker,lamp,hitbox,plate_label,screen,keys,sample_bottle,louver


def snapshot(g,x,y,z,width,angle,kind):
    """Original 3-colour expedition prints, folded under a retaining clip."""
    h=g.at(x,y,z,angle)
    if kind=='field':
        photo(g,x,y,z,width,angle,('blue','saffron','shadow','graphite'))
        return
    w=width
    h.plate((0,0,0),(w,w*1.244,.009),'sheet',.011,.002,2)
    h.plate((0,.062*w,.006),(.893*w,.927*w,.006),'ocean' if kind=='orbit' else 'blue',.008,.002)
    if kind=='orbit':
        h.disc((.065*w,.172*w,.011),.243*w,.004,'sky',32,.001)
        h.disc((.052*w,.169*w,.013),.236*w,.004,'earth',32,.001)
        for outline in [[(-.117,.304),(-.073,.169),(.006,.123),(.049,.035),(.073,.131),
                         (.047,.209),(.123,.298),(.037,.355),(-.069,.361)],
                        [(.181,.285),(.12,.204),(.183,.136),(.159,.07),(.232,.121),(.244,.221)]]:
            h.ink([(a*w,b*w) for a,b in outline],.016,'sage')
        for j in range(4):
            k=j-1.5
            h.line((-.106*w,(.161+k*.043)*w),(.173*w,(.117+k*.051)*w),.017,.012*w,'white')
        for k in range(2):
            outline=[(-.44,-.39),(.44,-.39)]
            for i in range(13):
                a=i/12
                outline.append((.44-.88*a,-.122-.054*k+.053*sin(a*4+k)+.033*sin(19*a+2*k)))
            h.ink([(a*w,b*w) for a,b in outline],.018+.001*k,'shadow' if not k else 'slate')
    elif kind=='eclipse':
        h.disc((0,.103*w,.012),.246*w,.003,'gold',36,0)
        h.disc((.016*w,.121*w,.016),.24*w,.003,'graphite',36,0)
        for i in range(16):
            a=tau*i/16
            for d in [.261,.288]:
                h.line((d*w*cos(a),(.103+d*sin(a))*w),
                       ((d+.013)*w*cos(a),(.103+(d+.013)*sin(a))*w),.017,.014*w,'saffron')
        h.ink([(-.444*w,-.397*w),(.443*w,-.397*w),(.443*w,-.241*w),
               (.213*w,-.176*w),(.066*w,-.267*w),(-.296*w,-.19*w),(-.444*w,-.246*w)],.018,'shadow')
    else:
        h.disc((.168*w,.321*w,.013),.118*w,.005,'saffron',20,.001)
        for s in (-1,1):
            for k in range(3):
                f=h.at(.007*w,(-.217+k*.173)*w,.018+.001*k,-s*(.574+.138*k))
                f.ink([(0,0),(.075*w,.165*w),(.059*w,.229*w),(0,.338*w),
                       (-.061*w,.218*w),(-.052*w,.089*w)],0,'sage' if s<0 else 'leaf')
                f.line((0,0),(0,.282*w),.003,.016*w,'sheet')
        h.line((0,-.347*w),(0,.28*w),.024,.027*w,'sage')
    h.plate((0,.594*w,.01),(.391*w,.118*w,.01),'quilt',.006,.002)
    h.label({'orbit':'LUNA','garden':'BLOOM','eclipse':'UMBRA'}[kind],0,-.502*w,
            .007,.067*w,'ink',gap=.319)


def personal_berth(name,y,color,role):
    key='Crew'+name+'Berth'
    f=bay(1,y)
    part(key)
    accent={'Inez':'silt','Sam':'willow','Noor':'iris'}[name]
    cloth={'Inez':'sand','Sam':'sprout','Noor':'mist'}[name]
    kind={'Inez':'field','Sam':'garden','Noor':'orbit'}[name]
    # A full-height monocoque, with independent liner, rail and lower lockers.
    f.frame((0,2.215,.601),(2.137,2.611,1.147),(1.967,1.292),'linen',
            .134,.097,.016,7,(0,-.098))
    f.frame((0,2.122,1.176),(2.11,1.437,.094),(1.988,1.284),'blue',
            .159,.108,.012,6)
    f.frame((0,2.122,1.222),(2.066,1.395,.039),(2.009,1.339),color,
            .142,.121,.007,6)
    f.plate((0,2.145,.023),(2.077,1.421,.089),accent,.067,.013)
    for i in range(7):
        f.plate(((i-3)*.266,2.153,.088),(.247,1.194,.092),'grip',.059,.029,4)
    f.plate((0,1.488,.615),(1.961,.198,1.037),'sheet',.066,.054,5)
    f.plate((0,1.538,.628),(1.967,.019,1.06),accent,.008,.004)
    # Change the bedspread and restraint materials without duplicating the
    # detailed seam geometry or distorting its UVs.
    group=fab.BATCHES[key]
    first=len(group.surfaces)
    bedding(f)
    palette={'indigo':accent,'pale':cloth}
    group.surfaces[first:]=[(palette.get(mat,mat),shaded)
                            for mat,shaded in group.surfaces[first:]]
    for i in [-1,1]:
        cargo_drawer(f,.479*i,1.167,1.176,.919,.4,'KIT' if i<0 else 'PERSONAL',
                     'shadow' if i<0 else 'linen',color)
        f.plate((i*.966,2.867,1.187),(.114,.684,.082),'iron',.027,.006)
        f.studs(i*.974,3.024,1.235,.063,.254,.013,hero=True)
    f.plate((0,3.162,1.169),(1.804,.524,.088),'blue',.066,.011)
    f.plate((-.443,3.162,1.216),(.826,.409,.033),color,.048,.005)
    f.label(name.upper(),-.443,3.174,1.235,.145,'white',weight=.143,gap=.19)
    f.label(role,.394,3.23,1.217,min(.065,.889/(len(role)*.975)),'white',gap=.292,weight=.138)
    f.plate((.388,3.084,1.219),(.837,.101,.041),'chute',.021,.004)
    for i in range(3):
        f.plate((.106+i*.071,3.086,1.244),(.042,.046,.019),'aqua',.009,.002)
    f.plate((.534,3.087,1.248),(.413,.021,.021),'iron',.006,.002)
    f.plate((0,2.752,.634),(1.533,.046,.133),'graphite',.014,.003)
    f.plate((0,2.728,.633),(1.363,.027,.073),'soft' if name!='Noor' else 'sky',.009,.003)
    # Personal snapshots, a reading lamp and a partially drawn fabric screen.
    part('Crew'+name+'Photos')
    snapshot(f,-.259,2.33,.141,.278,.097,kind)
    snapshot(f,.029,2.252,.141,.216,-.108,
             {'Inez':'eclipse','Sam':'field','Noor':'eclipse'}[name])
    part(key)
    f.plate((-.719,2.414,.147),(.248,.216,.099),'iron',.029,.006)
    f.disc((-.721,2.412,.207),.043,.044,color,16)
    flex([f.p(-.723,2.404,.211),f.p(-.731,2.507,.345),f.p(-.698,2.48,.485),
          f.p(-.661,2.359,.493)],.014,'titanium')
    h=Basis(f.p(-.661,2.342,.493),f.u,f.n)
    h.radial((0,0,0),[(.034,-.046),(.047,-.029),(.079,.031),(.078,.046)],color,20)
    h.disc((0,0,.049),.071,.018,'soft',18)
    rod(f.p(-.937,2.698,1.062),f.p(.921,2.698,1.062),.018,'iron',12)
    part('Crew'+name+'Curtain')
    spread={'Inez':.113,'Sam':.192,'Noor':.34}[name]
    def p(u,v):
        x=.669+.259*u-spread*v*v*(1-u)+.063*exp_gate(v)*(1-u)
        z=1.065+.041*sin(9*pi*u+.537*cos(9*v))*(1-.511*exp_gate(v))
        return f.p(x,1.561+1.091*v-.036*sin(5*u)*(1-v),z)
    cloth_rows=[[p(i/24,j/17) for i in range(25)] for j in range(18)]
    sheet(cloth_rows,accent)
    sheet(cloth_rows,accent,True)
    hose([r[0] for r in cloth_rows],.008,'sheet',6)
    f.plate((.811,2.011,1.108),(.25,.079,.028),color,.014,.004)
    f.plate((.816,2.011,1.123),(.053,.077,.011),'iron',.007,.002)
    for k in range(5):
        g=Basis(p(k/4,1)+Z*.038,f.n,f.v)
        g.rim((0,0,0),.044,.026,.018,'titanium',14)
    anchor(name+'Rest',(2.03,y,.9),'stand',[1,0,0])
    anchor(name+'Bunk',(3.143,y,1.648),'lie_feet',[0,0,1],name+'Rest')
    marker(name+'Pillow',(3.143,y+.711,1.688))
    lamp(name+'Bed',(3.13,y,2.625),(3.197,y,1.491),
         (1,.58,.345) if name!='Noor' else (.67,.83,1),16,(.399,1.275))
    hitbox(name+'Pod',(3.081,y,2.204),(1.225,2.142,2.608))


def exp_gate(v):
    return 1/(1+((v-.407)/.103)**2)


def seat(y,color):
    """Cushion top 0.467 m above deck. Leave the knees and elbows unimpeded."""
    part('CrewChairs')
    x=-2.397
    g=TOP.at(x,y)
    g.radial((0,0,0),[(.199,.901),(.215,.918),(.202,.934),(.123,.952),
                      (.069,.977),(.064,1.114)],'slate',22)
    g.disc((0,0,1.147),.049,.268,'bright',20)
    g.disc((0,0,1.197),.061,.092,'iron',16)
    g.plate((0,0,1.263),(.414,.437,.077),'blue',.1,.011,5)
    g.plate((0,0,1.324),(.43,.452,.086),'indigo',.102,.033,6)
    g.plate((.204,0,1.347),(.031,.363,.034),color,.014,.004)
    for sign in [-1,1]:
        flex([g.p(.074,.167*sign,1.233),g.p(.208,.167*sign,1.246),
              g.p(.248,.167*sign,1.461),g.p(.274,.167*sign,1.718)],.017,'iron',10)
    h=Basis(g.p(.258,0,1.679),Y,Z+X*.147)
    h.plate((0,0,0),(.443,.407,.077),'indigo',.074,.029,5)
    h.plate((0,0,.041),(.401,.366,.047),'slate',.076,.009)
    h.plate((0,.081,.066),(.265,.051,.029),color,.017,.004)
    h.studs(0,0,.067,.323,.28,.012)


def display(g,name):
    """Each workstation has a different survey drawing and tool arrangement."""
    g.label({'Inez':'MOBILITY','Sam':'ROOT LOOP','Noor':'ASCENT'}[name],-.324,.147,
            .001,.029,'aqua',-1,gap=.283,weight=.132)
    g.label(name.upper(),.329,.148,.001,.024,'white',1)
    g.line((-.331,.113),(.331,.113),.002,.004,'dim')
    if name=='Inez':
        for k in [-1,1]:
            for i in range(3):
                u=-.274+i*.111
                g.rim((u,-.038+k*.068,.004),.031,.021,.003,'crest',16,.0005)
                g.disc((u,-.038+k*.068,.006),.012,.002,'gold' if i==1 else 'aqua',8,0)
                g.line((u,-.038+k*.068),(u,-.038),.002,.006,'white')
        g.line((-.316,-.038),(.015,-.038),.003,.011,'dim')
        g.label('DISPATCH',.038,.054,.002,.027,'gold',-1,gap=.279)
    if name=='Sam':
        for i in range(8):
            u=-.307+.036*i
            a=.084+.046*cos(i*.67)
            g.plate((u,-.107+a*.5,.005),(.023,a,.004),'crest' if i<5 else 'leaflight',0,0)
            g.line((u-.009,-.134),(u+.008,-.134),.003,.004,'white')
        g.label('RETURN',.036,.054,.002,.027,'leaflight',-1)
    if name=='Noor':
        g.disc((-.188,-.032,.006),.051,.008,'earth',24,.001)
        for i in range(2):
            f=g.at(-.188,-.032,.006,.496 if i==1 else -.36)
            p=[]
            for j in range(31):
                angle=tau*j/30
                p.append((.141*cos(angle),.072*sin(angle)))
            for a,b in zip(p,p[1:]):
                f.line(a,b,.006,.004,'gold' if i==1 else 'crest')
            f.disc((.135,.019,.009),.008,.004,'soft',10,.001)
        g.label('WINDOW',.036,.054,.002,.028,'gold',-1)
    for j in range(5):
        g.line((.036,-.017-j*.029),(.314-.043*(j%3),-.017-j*.029),.004,
               .009,'dim' if j!=2 else 'aqua')
    g.plate((-.173,-.175,.006),(.266,.012,.007),'crest',.004,.001,1)


def mineral(g,x,y,r,index):
    """A small rock in a labelled socket, rather than a repeating geometric token."""
    f=g.at(x,y,0)
    f.disc((0,0,.009),r*1.17,.021,'iron',16)
    f.disc((0,0,.023),r,.019,'rubber',16)
    rng=Random(1301+index)
    pts=[.77+.31*rng.random() for _ in range(9)]
    last=None
    for k,(radius,h) in enumerate([(.59,.036),(1,r*.49+.02),(.81,r*1.17),(.37,r*1.57)]):
        vertices=[]
        for i in range(9):
            a=i*tau/9+k*.103
            v=r*radius*pts[i]
            vertices.append(f.p(v*cos(a)+.051*r*k,v*sin(a)*.853,h+rng.uniform(-.11,.11)*r))
        loop=fab.ACTIVE.loop(vertices)
        mt=['regolith','rock','vein','titanium'][index%4]
        if last:
            fab.connect(last,loop,mt)
        else:
            fab.ACTIVE.face(loop[::-1],mt)
        last=loop
    fab.ACTIVE.face(last,'rock' if index%2 else 'regolith')


def service_tools(g):
    f=g.at(-.632,-.53,.004)
    f.plate((0,0,.014),(.566,.469,.024),'grip',.039,.006)
    f.rim((-.061,.014,.066),.158,.104,.086,'titanium',32,.006)
    f.rim((-.061,.014,.106),.131,.108,.041,'iron',28)
    f.rim((-.061,.014,.056),.088,.051,.059,'blue',22)
    for j in range(10):
        q=f.at(-.061,.014,.06,tau*j/10)
        q.plate((.103,0,-.019),(.061,.019,.022),'bright',.006,.002,1)
        q.stud(.138,0,.052,.011,hero=True)
    h=f.at(.194,-.029,.043,.236)
    h.plate((0,-.029,0),(.046,.298,.029),'titanium',.017,.005)
    h.rim((0,-.151,0),.032,.019,.031,'iron',12)
    for k in [-1,1]:
        h.at(.024*k,.107,0,-k*.329).plate((0,0,0),(.019,.078,.031),'bright',.007,.002,1)
    for k in range(4):
        f.stud(-.148+k*.059,-.193,.033,.016,hero=True)
    f=g.at(.618,-.42,.002,-.063)
    f.plate((0,0,.021),(.553,.339,.047),'blue',.039,.009)
    f.plate((0,0,.046),(.502,.286,.018),'linen',.027,.004)
    for k in range(3):
        x=(k-1)*.158
        mineral(f.at(0,0,.052),x,.017,[.065,.053,.064][k],k)
        f.label('0'+str(k+1),x,-.093,.057,.024,'ink')
    f.label('FIELD FINDS',0,-.151,.049,.013,'white',gap=.491)
    travel_mug(g,.793,-.767,'inez',.38)


def botanical_tools(g):
    f=g.at(-.677,-.438,.004)
    f.plate((0,0,.023),(.536,.434,.041),'slate',.046,.007)
    f.plate((0,0,.077),(.478,.386,.101),'linen',.048,.009)
    g0=f.at(0,0,.117)
    grow(g0,6831)
    for j in range(4):
        sample_bottle(g,.433+.136*j,-.463,.001,[.226,.198,.244,.203][j],
                      ['seaglass','linen','mint','greenhouse'][j])
    f=g.at(.599,-.784,.002,.098)
    f.plate((0,0,.012),(.383,.221,.017),'greenhouse',.014,.004)
    f.plate((0,0,.021),(.341,.193,.016),'sheet',.011,.003)
    f.label('SEED LOG',-.137,.061,.032,.021,'ink',-1)
    for i in range(5):
        f.line((-.136,.022-i*.021),(.144,.022-i*.021),.032,.003,'slate')
        f.line((-.112,.027-i*.021),(-.044+.029*(i%3),.027-i*.021),.033,.004,'greenhouse')
    rod(f.p(.087,-.067,.042),f.p(.133,.106,.042),.007,'orange',10)
    travel_mug(g,-.724,-.828,'sam',.16)


def camera(g):
    """Compact orbital camera and focusing rings on a table tripod."""
    for j in range(3):
        h=g.at(0,0,0,tau*j/3+.3)
        rod(h.p(.148,0,.018),h.p(.021,0,.196),.014,'iron',10)
        h.disc((.148,0,.016),.022,.029,'rubber',12)
    g.disc((0,0,.193),.058,.056,'titanium',16)
    g.plate((0,0,.258),(.247,.188,.141),'graphite',.034,.008)
    g.plate((0,-.09,.265),(.193,.047,.103),'slate',.021,.005)
    f=Basis(g.p(0,.071,.289),-g.u,g.n)
    f.radial((0,0,.008),[(.078,0),(.078,.061),(.063,.082),(.063,.171),
             (.081,.226),(.081,.291)],'iron',28)
    for j in range(6):
        f.disc((0,0,.089+j*.029),.072,.021,'rubber',22)
    f.disc((0,0,.265),.083,.029,'orange',22)
    f.rim((0,0,.306),.089,.065,.036,'graphite',28)
    f.disc((0,0,.314),.064,.014,'seal',26)
    g.disc((.068,0,.342),.027,.027,'titanium',12)
    h=Basis(g.p(0,-.114,.271),g.u,g.n)
    h.plate((0,0,.005),(.162,.079,.023),'smoke',.009,.002)
    h.disc((-.028,.014,.019),.014,.004,'sky',12)
    h.line((-.071,-.028),(.067,-.019),.021,.005,'crest')


def flight_tools(g):
    camera(g.at(-.657,-.694,.004,.353))
    # Two broad album pages support the prints.
    g.plate((.528,-.683,.009),(.461,.329,.021),'plum',.029,.005)
    g.plate((.525,-.684,.024),(.446,.319,.011),'canvas',.019,.003)
    for i,kind in enumerate(('eclipse','orbit')):
        snapshot(g,.412+i*.225,-.681,.035,.193,.061-i*.139,kind)
    f=g.at(.79,-.492,.002)
    f.disc((0,0,.047),.088,.091,'slate',22)
    f.rim((0,0,.096),.089,.068,.021,'titanium',24)
    f.disc((0,0,.091),.067,.012,'seal',20)
    g.plate((.423,-.336,.019),(.243,.107,.036),'blue',.018,.005)
    g.label('WINDOW',.426,-.336,.04,.029,'gold')
    travel_mug(g,.841,-.819,'noor',.217)


def station(name,y,color,role):
    f=bay(-1,y)
    part('Crew'+name+'Desk')
    # The seat and keycap heights are shared with the indoor rig author.
    f.plate((0,1.742,.502),(2.108,.076,1.014),'blue',.033,.009,4)
    f.plate((0,1.766,.503),(2.079,.028,.998),'shell',.013,.006,4)
    f.plate((0,1.739,1.015),(1.916,.036,.017),color,.013,.003)
    for side in (-1,1):
        x=side*.753
        f.plate((x,1.279,.451),(.579,.743,.791),'slate',.047,.011)
        for j in range(3):
            cargo_drawer(f,x,1.077+.199*j,.849,.519,.179,'','linen' if j!=2 else 'shadow',color,.162)
        f.plate((x,1.642,.577),(.566,.119,.602),'graphite',.029,.007)
        f.plate((x,1.629,.883),(.241,.029,.017),'aqua',.009,.002)
    g=surface(f,1.78)
    keys(g,0,-.848,.001,.533,4)
    g.plate((0,-.346,.021),(.429,.241,.036),'iron',.081,.008)
    rod(g.p(0,-.336,.023),g.p(0,-.345,.357),.036,'titanium')
    flex([g.p(-.177,-.723,.013),g.p(-.194,-.541,.011),g.p(-.206,-.403,.051),
          g.p(-.175,-.339,.329)],.008,'rubber',9,4)
    h=screen(f,0,2.118,.422,.729,.396,.171)
    part('Crew'+name+'Kit')
    display(h,name)
    part('Crew'+name+'Desk')
    f.plate((0,3.194,.227),(1.808,.174,.401),'blue',.061,.012)
    plate_label(f,name.upper()+' / '+role,0,3.202,.437,1.633,.139,'graphite','white',color)
    f.plate((0,3.109,.287),(1.591,.039,.216),'task',.013,.003)
    for side in (-1,1):
        f.plate((side*.982,2.385,.074),(.128,1.387,.157),'slate',.029,.007)
        f.handhold(side*.982,2.463,.13,.821,.109,.015,'titanium',True)
    part('Crew'+name+'Kit')
    if name=='Inez':
        service_tools(g)
    elif name=='Sam':
        botanical_tools(g)
    else:
        flight_tools(g)
    seat(y,color)
    anchor(name+'Work',(-1.78,y,.9),'stand',[-1,0,0])
    anchor(name+'Seat',(-2.397,y,1.367),'sit',[-1,0,0],name+'Work')
    marker(name+'Pad',(-2.898,y,1.821))
    marker(name+'Display',(-3.254,y,2.118))
    lamp(name+'Desk',(-3.154,y,3.017),(-3.19,y,1.81),
         (.791,.906,1) if name=='Noor' else (1,.836,.597),21,(.407,1.443))
    hitbox(name+'Bench',(-3.245,y,1.342),(1.026,2.083,.89))
    hitbox(name+'Chair',(-2.406,y,1.382),(.355,.474,.969))


def dish(g,seed):
    """A magnetic dinner tray, sectioned dish and tied-down spoon and fork."""
    rng=Random(seed)
    g.plate((0,0,.007),(.437,.352,.019),'indigo',.047,.006,5)
    g.frame((0,0,.014),(.418,.333,.019),(.393,.309),'slate',.033,.026,.004,3)
    h=g.at(-.036,0,.018)
    h.radial((0,0,0),[(.087,0),(.116,.006),(.132,.031),(.13,.04),(.121,.039),
                      (.107,.016),(.047,.016)],'shell',28)
    h.disc((0,0,.019),.108,.011,'sand',22)
    for k in range(3):
        f=h.at(.019,-.037,.034+.013*k,k*.241-.33)
        f.plate((0,0,0),(.134,.058,.023),'quilt' if k<2 else 'sand',.022,.007,4)
        for j in range(3):
            f.line(((j-1)*.03,-.017),((j-1)*.03+.012,.017),.012,.004,'silt')
    for i in range(14):
        x=rng.uniform(-.074,.069)
        y=rng.uniform(.019,.083)
        if x*x+y*y>.01:
            y*=.5
        h.at(x,y,.037+rng.uniform(0,.014),rng.uniform(-1.2,1.2)).plate(
              (0,0,0),(.027,.031,.019),['peach','sage','greenhouse','leaf'][i%4],.009,.004,1)
    for k in range(2):
        x=.122+k*.038
        rod(g.p(x,-.096,.036),g.p(x,.041,.036),.006,'titanium',8,0)
        g.plate((x,-.071,.036),(.016,.09,.012),'bright',.005,.002,1)
        if k==0:
            g.plate((x,.067,.036),(.029,.052,.011),'bright',.013,.004,3)
        else:
            for i in (-1,0,1):
                rod(g.p(x+.008*i,.042,.036),g.p(x+.009*i,.091,.036),.003,'bright',6,0)


def dining():
    part('CrewMess')
    x=-2.602
    y=3.465
    g=TOP.at(x,y)
    for k in [-1,1]:
        h=g.at(0,k*.457)
        h.disc((0,0,.931),.177,.061,'iron',22)
        h.disc((0,0,1.234),.057,.579,'bright')
        h.disc((0,0,1.513),.126,.071,'blue')
        h.rim((0,0,.982),.107,.082,.061,'slate',18)
        h.studs(0,0,.963,.189,.189,.014)
    g.plate((0,0,1.532),(.911,1.601,.076),'blue',.168,.012,6)
    g.plate((0,0,1.569),(.953,1.641,.061),'linen',.171,.017,7)
    g.plate((0,0,1.604),(.932,1.621,.021),'shell',.163,.006,6)
    settings={(-1,-1):('Inez','inez'),(-1,1):('Sam','sam'),
              (1,1):('Noor','noor'),(1,-1):('Engineer','slate')}
    for side in (-1,1):
        for k in (-1,1):
            p=g.at(.716*side,k*.419)
            p.disc((0,0,.924),.157,.046,'slate',16)
            p.disc((0,0,1.118),.047,.391,'titanium',18)
            p.plate((0,0,1.276),(.406,.447,.071),'blue',.101,.014,4)
            p.plate((0,0,1.329),(.413,.442,.084),'sand',.084,.034,5)
            for j in [-1,1]:
                h=p.at(0,.157*j)
                bar(h.p(.129*side,0,1.246),h.p(.243*side,0,1.581),.037,.042,'iron',.008,.003)
            back=Basis(p.p(.214*side,0,1.594),Y*side,Z+X*side*.179)
            back.plate((0,0,0),(.421,.351,.063),'indigo',.071,.022,4)
            back.plate((0,0,.032),(.389,.316,.031),'slate',.051,.007)
            back.handhold(0,.087,.046,.205,.032,.011,'bright')
            marker('DiningSeat'+str(1+2*int(side>0)+int(k>0)),p.p(0,0,1.371))
            name=settings[side,k][0]
            anchor(name+'Dine',(-1.103 if side<0 else -1.179,y+k*(.673 if side<0 else .214),.9),
                   'stand',[-1,0,0])
            anchor(name+'DiningSeat',p.p(0,0,1.371),'sit',[-side,0,0],name+'Dine')
            marker(name+'Plate',g.p(.259*side,.358*k,1.656))
    tabletop=g.at(0,0,1.616)
    for i,((side,k),(name,color)) in enumerate(settings.items()):
        part('Crew'+name+'Meal')
        h=tabletop.at(.259*side,.358*k,0,pi/2*side)
        dish(h,2026+i)
        travel_mug(tabletop,.177*side,.658*k,color,.41*k)
    # A tiny bouquet is anchored between the dishes.
    part('CrewHospitality')
    h=tabletop.at(0,.037)
    h.radial((0,0,0),[(.044,0),(.061,.014),(.059,.092),(.024,.128),(.024,.162)],'mint',18)
    h.rim((0,0,.162),.029,.017,.017,'iron',18)
    for i in range(6):
        f=h.at(0,0,0,tau*i/6)
        z=.267+.046*cos(i*4)
        rod(f.p(0,0,.148),f.p(.067,0,z),.004,'twig',6,0)
        q=Basis(f.p(.067,0,z),f.u,f.v*.812+f.n*.583)
        q.disc((0,0,0),.014,.009,'saffron',9)
        for j in range(5):
            q.at(0,0,0,tau*j/5).plate((.019,0,.004),(.023,.015,.009),'sheet',.006,.002,1)
    for k in [-1,1]:
        sample_bottle(tabletop,0,.432*k,.002,.179,'mint' if k<0 else 'linen')
    marker('Meal',(x,y,1.615))
    hitbox('MessTable',(x,y,1.271),(1.985,1.734,.742))
    lamp('Dinner',(x,y,2.944),(x,y,1.617),(1,.687,.376),35,(.864,1.289))
    # Divided overhead pendant. No obstruction between the window and the table.
    part('CrewMess')
    for k in [-1,1]:
        rod(g.p(0,.467*k,3.116),g.p(0,.467*k,3.749),.018,'iron',12)
    g.plate((0,0,3.154),(.344,1.391,.136),'blue',.114,.026,6)
    g.plate((0,0,3.096),(.307,1.317,.056),'brass',.063,.011,5)
    g.plate((0,0,3.072),(.236,1.237,.039),'soft',.051,.009,5)
    # The communal board fills in one print at a time as a new resident arrives.
    part('CrewArchive')
    f=wall('y',-1,-4.65,-2.89,2.334)
    f.plate((0,0,.028),(1.179,.643,.064),'blue',.053,.008,5)
    f.plate((0,0,.058),(1.113,.577,.029),'grip',.033,.006)
    f.studs(0,0,.066,1.092,.555,.011,hero=True)
    f.label('FROM HOME',0,.212,.075,.053,'white',gap=.388)
    for side in (-1,1):
        f.line((.305*side,.207),(.498*side,.207),.075,.009,'bright')
    for i,(name,kind,angle) in enumerate(
            [('Inez','field',-.096),('Sam','garden',.083),('Noor','orbit',-.137)]):
        part('Crew'+name+'Photos')
        x=(i-1)*.326
        snapshot(f,x,-.044,.077,.276,angle,kind)
        f.disc((x-.154*sin(angle),.118,.094),.014,.014,name.lower(),14)


def mess_wall():
    f=bay(1,3.51)
    part('CrewGalley')
    f.plate((0,1.278,.409),(2.089,.717,.813),'blue',.063,.012)
    f.plate((0,1.643,.433),(2.139,.147,.911),'slate',.057,.013)
    f.plate((0,1.727,.448),(2.104,.061,.922),'linen',.031,.011)
    for j in [-1,1]:
        for k in [0,1]:
            cargo_drawer(f,j*.494,1.118+k*.303,.816,.939,.271,
                         ['MEALS','TABLEWARE','RESERVE','WATER'][2*int(j>0)+k],'linen',
                         'mint' if j>0 else 'bay',.283)
    g=surface(f,1.759)
    # Two heated food slots, pressure reservoir and dispense valve.
    g.plate((-.619,-.357,.276),(.667,.516,.573),'slate',.063,.014)
    g.plate((-.619,-.377,.562),(.716,.599,.079),'shell',.029,.007)
    f.plate((-.619,2.062,.618),(.594,.399,.056),'chute',.043,.009)
    for h in [1.967,2.149]:
        f.plate((-.619,h,.654),(.493,.143,.036),'iron',.021,.005)
        f.plate((-.619,h,.676),(.438,.087,.029),'void',.017,.004)
        f.plate((-.621,h-.022,.71),(.302,.036,.091),'quilt',.013,.004)
    plate_label(f,'WARM',-.613,2.318,.666,.339,.082,'blue','white')
    g.plate((.64,-.306,.322),(.654,.393,.638),'blue',.066,.011)
    g.plate((.638,-.404,.536),(.702,.577,.218),'shell',.058,.013)
    f.plate((.628,2.304,.684),(.562,.142,.054),'graphite',.021,.004)
    f.label('DRINK',.569,2.313,.715,.052,'aqua',gap=.27)
    f.disc((.821,2.305,.724),.036,.029,'mint',14)
    for k in [-1,1]:
        x=.635+.144*k
        g.disc((x,-.579,.417),.047,.14,'iron',16)
        g.disc((x,-.579,.327),.032,.061,'bright',16)
        for j in range(3):
            g.plate((x+(j-1)*.064,-.602,.028),(.043,.227,.053),'iron',.013,.003,1)
        travel_mug(g.at(0,0,.054),x,-.585,'linen',k*.37)
    for i in range(3):
        g.radial((.036,-.517,.007+i*.044),[(.086,0),(.136,.051),(.141,.061),
                 (.127,.068),(.081,.016)],'sheet',22)
    f.plate((0,3.217,.223),(2.047,.263,.441),'blue',.051,.009)
    plate_label(f,'DAYROOM',0,3.213,.453,.986,.169,'slate','white','bay')
    f.plate((0,3.089,.249),(1.616,.052,.266),'soft',.017,.004)
    for k in [-1,1]:
        f.plate((.989*k,2.413,.041),(.177,1.375,.142),'blue',.031,.007)
        f.plate((.977*k,2.669,.116),(.147,.257,.042),'linen',.026,.005)
        pipe_union(f,.979*k,2.686,.137,.053,'mint' if k<0 else 'bay')
    lamp('Galley',(3.181,3.511,2.962),(3.141,3.516,1.857),(1,.721,.531),22,(.471,1.329))
    hitbox('FoodStation',(3.246,3.493,1.617),(.926,2.038,1.435))


def build():
    for name,y,color,role in PEOPLE:
        personal_berth(name,y,color,role)
        station(name,y,color,role)
    dining()
    mess_wall()
