"""P01 sintering press with exposed transfer anvil and opposed hydraulic rams."""
from math import pi,tau,sin,cos
from fabricate import TOP,X,Y,Z,V,Basis,wall,part,rod,bar,hose,flex
from hatches import pipe_union,crest
from common import moving,marker,vent,status,panel_name,beacon,fence,machine_base

THROAT=1.264
STROKE=.479


def platform():
    part('PressFrame')
    # The loaded rail remains clear behind the die and under the crosspiece.
    for side in [-1,1]:
        x=2.027*side
        for end in [-1,1]:
            y=1.166*end
            TOP.plate((x,y,1.788),(.513,.848,2.538),'graphite',.086,.018,5)
            TOP.plate((x,y,1.05),(.667,.929,.816),'blue',.073,.013,4)
            TOP.plate((x,y,1.407),(.693,.942,.115),'bay',.047,.01,4)
            TOP.plate((x,y,2.512),(.619,.907,.409),'iron',.061,.01,4)
            TOP.plate((x,y,2.707),(.686,.946,.178),'linen',.051,.008)
            f=wall('x',side,2.288,side*y)
            f.plate((0,1.894,.013),(.721,.782,.113),'linen',.046,.009)
            f.frame((0,1.907,.068),(.578,.669,.046),(.492,.541),
                    'blue',.046,.035,.006,4)
            for j in range(6):
                f.plate((0,1.726+j*.071,.08),(.413,.036,.037),'slate',.013,.003,1)
            f.studs(0,1.886,.071,.635,.699,.016,hero=True)
            f.handhold(0,1.16,.074,.488,.111,.021,'orange')
            f.plate((0,.883,.074),(.562,.151,.068),'iron',.024,.006)
            f.stripes(0,.883,.111,.467,.101,'orange',7)
        TOP.plate((x,0,2.816),(.697,3.336,.337),'slate',.067,.012)
        TOP.plate((x,0,2.966),(.621,3.279,.169),'blue',.058,.011)
        TOP.plate((x,0,2.626),(.41,1.291,.104),'iron',.041,.011)
        TOP.plate((x,0,2.574),(.218,1.07,.041),'soft',.024,.004)
        f=wall('x',side,2.369)
        f.plate((0,2.819,.033),(1.611,.281,.067),'shell',.044,.005)
        for i in range(3):
            u=-.576+i*.153
            for t in [-1,1]:
                f.line((u-side*.037,2.821+t*.067),(u+side*.043,2.821),.069,.033,'bay')
        f.label('OUTPUT' if side>0 else 'INPUT',.303,2.819,.069,.107,'ink',gap=.313,weight=.14)
        f.studs(0,2.828,.069,1.485,.164,.013)
    TOP.plate((0,0,2.817),(4.067,1.808,.376),'graphite',.087,.016)
    TOP.plate((0,0,3),(3.317,1.261,.122),'titanium',.043,.009)
    # Matching compound guide columns either side of the platen.
    for side in [-1,1]:
        x=side*1.299
        TOP.plate((x,1.174,1.952),(.697,.918,2.702),'blue',.082,.014)
        TOP.plate((x,1.282,1.68),(.562,.744,1.988),'shell',.068,.011)
        TOP.plate((x,1.309,1.053),(.631,.798,.684),'slate',.057,.011)
        TOP.plate((x,1.324,2.602),(.624,.77,.36),'iron',.036,.008)
        TOP.plate((x,1.321,2.693),(.693,.793,.077),'orange',.026,.005)
        f=wall('y',1,1.659,-x)
        f.plate((0,1.93,.021),(.497,.889,.067),'iron',.066,.009)
        f.plate((0,1.935,.047),(.398,.761,.068),'graphite',.045,.006)
        for k in range(10):
            f.plate((0,1.639+k*.063,.078),(.324,.033,.035),'titanium',.009,.003,1)
        f.studs(0,1.944,.061,.431,.817,.012,hero=True)
        f.handhold(0,1.174,.061,.341,.106,.018,'orange')
        f.plate((0,.892,.051),(.382,.112,.066),'blue',.018,.005)
        f.stripes(0,.893,.086,.32,.069,'saffron',6)
        # The four guides are polished sleeves, capped outside the tooling.
        for k in [-1,1]:
            y=THROAT+k*.332
            u=.944*side
            rod((u,y,.848),(u,y,3.196),.065,'bright',18)
            for z in (1.203,2.77):
                rod((u,y,z-.116),(u,y,z+.116),.107,'iron',16)
                rod((u,y,z-.057),(u,y,z+.057),.116,'copper',16)
    # Back plate and ceramic isolation layer terminate before the rail corridor.
    TOP.plate((0,.756,2.009),(2.167,.169,1.947),'slate',.054,.013)
    TOP.plate((0,.821,2.021),(1.753,.074,1.533),'chute',.053,.009)
    for k in range(10):
        TOP.plate(((k-4.5)*.159,.872,2.016),(.123,.058,1.378),'iron',.018,.005)
    marker('OperatorPanel',(2.024,1.792,1.863))


def jaws():
    part('PressAnvil')
    p=TOP.at(0,THROAT,0)
    p.plate((0,0,.831),(2.17,1.094,.289),'iron',.06,.014)
    p.plate((0,0,1.011),(1.976,1.026,.307),'blue',.082,.015)
    p.plate((0,0,1.152),(1.949,.994,.104),'orange',.052,.011)
    p.plate((0,0,1.248),(1.724,.859,.126),'graphite',.047,.009)
    p.plate((0,0,1.346),(1.589,.806,.121),'titanium',.039,.008)
    p.plate((0,0,1.416),(1.463,.734,.056),'iron',.031,.007)
    f=wall('y',1,1.784)
    f.plate((0,.974,.008),(1.846,.227,.088),'graphite',.041,.007)
    f.plate((0,.981,.053),(1.419,.139,.026),'saffron',.023,.004)
    f.stripes(0,.98,.068,1.38,.119,'ink',15)
    for s in (-1,1):
        f.stud(s*.825,.964,.057,.026,hero=True)
        p.plate((s*.71,0,1.389),(.097,.644,.211),'slate',.019,.005)
        for k in (-1,1):
            p.stud(s*.702,.242*k,1.497,.021,hero=True)
    # Material disappears after the completed plate clears the die.
    moving('PressBlank',(0,THROAT,1.444),
           'Toggle for a live workpiece. Do not raise with Platen.')
    p.plate((0,0,1.486),(1.242,.652,.084),'ember',.051,.009)
    p.plate((0,0,1.507),(1.224,.639,.041),'brass',.039,.006)
    p.frame((0,0,1.531),(1.103,.566,.012),(.985,.448),'hot',.024,.02,.003,3)
    for k in range(6):
        p.plate(((k-2.5)*.16,0,1.53),(.076,.386,.011),'copper',.013,.002)
    marker('Anvil',(0,THROAT,1.444))
    channel='Drive local Y from the rest position down by 0.479 m. Use one shared phase for Platen and both pistons.'
    moving('Platen',(0,THROAT,2.043),channel)
    p.plate((0,0,2.066),(1.313,.716,.077),'titanium',.037,.008)
    p.plate((0,0,2.134),(1.654,.762,.097),'iron',.028,.006)
    p.plate((0,0,2.227),(1.738,.789,.142),'graphite',.039,.009)
    p.plate((0,0,2.297),(1.699,.806,.054),'bay',.023,.005)
    p.plate((0,0,2.347),(1.619,.72,.086),'linen',.042,.009)
    f=wall('y',1,THROAT+.394)
    f.plate((0,2.224,.015),(1.421,.12,.049),'slate',.022,.004)
    f.label('KEEP CLEAR',0,2.227,.042,.055,'white',gap=.478,weight=.143)
    for s in [-1,1]:
        f.stripes(.512*s,2.225,.042,.221,.078,'orange',4)
        p.disc((s*.428,0,2.396),.223,.079,'iron',22)
        p.disc((s*.428,0,2.438),.153,.05,'copper',20)
        for k in [-1,1]:
            h=p.at(s*.944,k*.332)
            h.rim((0,0,2.236),.128,.07,.184,'slate',20)
            h.rim((0,0,2.22),.137,.102,.054,'bay',20)
        p.studs(s*.411,0,2.396,.611,.517,.021,hero=True)
    for s,label in [(-1,'Left'),(1,'Right')]:
        moving('Piston'+label,(s*.428,THROAT,2.438),channel)
        h=p.at(s*.428,0)
        h.disc((0,0,2.944),.122,1.038,'bright',28,.006)
        h.disc((0,0,2.513),.143,.059,'graphite',20)
        h.disc((0,0,2.57),.135,.054,'titanium',22)


def crown():
    part('PressHeadstock')
    p=TOP.at(0,THROAT)
    p.plate((0,-.116,3.159),(3.467,1.273,.536),'iron',.111,.022,6)
    p.plate((0,-.102,3.214),(3.562,1.309,.427),'blue',.101,.021,6)
    p.plate((0,-.109,3.443),(3.452,1.257,.173),'shell',.072,.014,6)
    p.plate((0,-.1,3.541),(3.294,1.103,.092),'graphite',.066,.009)
    f=wall('y',1,1.818)
    f.plate((0,3.197,.006),(2.172,.331,.086),'linen',.041,.011,4)
    f.label('SINTERING PRESS',0,3.205,.052,.115,'ink',gap=.287,weight=.145)
    f.plate((0,2.995,.018),(1.537,.066,.061),'graphite',.014,.003)
    f.plate((0,2.991,.058),(1.367,.028,.035),'soft',.009,.002)
    for s in [-1,1]:
        f.stud(s*.996,3.202,.053,.026,hero=True)
        f.plate((s*1.369,3.213,.018),(.427,.284,.057),'graphite',.037,.006)
        for k in range(5):
            f.plate((s*1.369+(k-2)*.074,3.204,.049),(.037,.172,.021),'iron',.009,.003,1)
        g=p.at(s*.428)
        g.disc((0,0,2.984),.244,.434,'slate',24)
        g.rim((0,0,2.791),.23,.131,.112,'titanium',26)
        g.rim((0,0,2.749),.161,.121,.063,'rubber',24)
        g.disc((0,0,3.603),.332,.127,'iron',26)
        g.radial((0,0,0),[(.256,3.649),(.272,3.711),(.272,4.153),(.246,4.203),
                          (.163,4.237),(.129,4.268)],'bay',32)
        for h in (3.731,4.115):
            g.disc((0,0,h),.288,.079,'graphite',24)
            g.disc((0,0,h+.024),.29,.025,'bright',26)
        g.disc((0,0,4.263),.172,.059,'slate',12)
        for i in range(6):
            q=g.at(0,0,0,tau*i/6)
            q.disc((.276,0,3.919),.012,.471,'titanium',8,.002)
            q.stud(.28,0,4.158,.019,hero=True)
        x=s*.428
        for j in [-1,1]:
            a=x+j*.054
            b=x+s*.429+j*.116
            flex([(a,THROAT,4.272),(a,1.143,4.441),(x+.161*s, .779,4.507),
                  (b,.334,4.138),(b,.212,3.686),(b,-.246,3.599)],.037,
                 'rubber' if j<0 else 'copper',12)
        p.plate((s*1.277,-.138,3.669),(.479,.837,.222),'slate',.059,.015)
        p.plate((s*1.277,-.138,3.808),(.47,.81,.074),'linen',.048,.007)
        p.studs(s*1.277,-.138,3.852,.369,.676,.019)
        p.handhold(s*1.277,-.138,3.849,.508,.084,.023,'orange',True)
    beacon(-1.278,.344,3.689,'Press')


def furnace():
    part('PressFurnace')
    # A concentric heat exchanger and service plenums sit behind the moving die.
    TOP.plate((0,-1.293,1.821),(3.644,1.135,2.478),'blue',.134,.023,6)
    TOP.plate((0,-1.258,2.793),(3.723,1.211,.484),'iron',.113,.021,5)
    TOP.plate((0,-1.21,3.11),(3.751,1.238,.311),'linen',.091,.017,5)
    TOP.plate((0,-.716,3.385),(2.996,1.991,.571),'graphite',.154,.023,5)
    for side in [-1,1]:
        x=side*.756
        TOP.plate((x,-.811,3.694),(1.384,1.493,.131),'iron',.096,.014,5)
        TOP.frame((x,-.812,3.754),(1.289,1.412,.082),(1.115,1.244),'slate',.069,.043,.009,4)
        TOP.plate((x,-.816,3.734),(1.174,1.304,.047),'chute',.049,.011)
        for k in range(15):
            q=k-7
            TOP.plate((x+q*.072,-.812,3.78),(.032,1.211,.077),'titanium',.009,.003,1)
        for sy in (-1,1):
            TOP.plate((x,-.813+sy*.316,3.827),(1.248,.057,.042),'iron',.009,.003)
        TOP.studs(x,-.811,3.798,1.197,1.309,.018)
        f=wall('y',-1,1.831)
        x=side*1.046
        f.plate((x,1.821,.024),(1.128,1.662,.093),'iron',.071,.013)
        vent(f,x,1.899,.071,.912,1.397,12,True)
        f.studs(x,1.83,.072,1.013,1.522,.017,hero=True)
        f.plate((x,1.088,.078),(.712,.131,.034),'graphite',.027,.004)
        f.label('CAUTION',x,1.089,.098,.059,'white',gap=.36)
        for s in [-1,1]:
            f.plate((x+.439*s,1.088,.084),(.076,.116,.051),'bay',.013,.003)
        # Top return headers are enclosed in the louvred side jacket.
        TOP.plate((2.025*side,-.627,3.423),(.617,2.037,.816),'graphite',.089,.019)
        TOP.plate((2.027*side,-.627,3.831),(.661,2.074,.133),'shell',.064,.013)
        f=wall('x',side,2.337,-.627*side)
        vent(f,0,3.429,.011,1.846,.647,6,True)
        fence((1.741*side,-1.437),(1.741*side,.236),3.885)
    f=wall('y',-1,1.861)
    f.plate((0,1.825,.017),(.842,1.664,.105),'slate',.061,.009)
    panel_name(f,0,2.124,.076,'P01','PRESS',.689,.733)
    f.plate((0,1.439,.081),(.61,.373,.051),'graphite',.035,.009)
    for i in range(3):
        f.plate((0,1.345+.096*i,.119),(.488,.046,.032),'orange' if i==2 else 'iron',.011,.004,1)
    f.label('HEAT',0,1.149,.079,.073,'white')
    status(f,0,2.806,.022,'Press',.719)
    # A separate emissive family can be darkened when the line stops.
    part('PressHeat')
    for s in (-1,1):
        p=TOP.at(s*.751,-.806)
        for j in range(14):
            p.plate(((j-6.5)*.072,0,3.762),(.03,1.176,.017),'ember',.007,.002,1)
    for i in range(9):
        TOP.plate(((i-4)*.159,.9,1.941),(.033,.018,.966),'ember',.009,.003,1)
    for x in (-.648,.648):
        TOP.plate((x,1.652,1.359),(.191,.039,.042),'hot',.011,.003)
    marker('HeatSource',(0,1.227,1.801))


def services():
    part('PressServices')
    f=wall('y',1,1.619)
    for s in [-1,1]:
        x=-2.024*s
        f.plate((x,1.979,.037),(.686,1.477,.206),'shell',.071,.013,5)
        f.plate((x,1.947,.143),(.546,1.281,.063),'graphite',.065,.009,5)
        f.studs(x,1.97,.156,.598,1.368,.017,hero=True)
        if s==-1:
            panel_name(f,x,2.096,.173,'P01','SINTER',.511,.627)
            status(f,x,1.576,.163,'Press',.477)
            part('PressServices')
        else:
            f.plate((x,2.033,.169),(.447,.627,.059),'linen',.031,.006)
            f.plate((x,2.074,.201),(.376,.378,.033),'smoke',.017,.004)
            f.label('PRESS',x,2.157,.221,.061,'aqua',gap=.29)
            for i in range(12):
                f.plate((x+(i-5.5)*.025,2.036,.222),(.014,.059,.007),
                        'gold' if i>=9 else 'dim',0,0)
            f.line((x-.142,1.957),(x+.143,1.957),.224,.009,'crest')
            for k in (-1,1):
                f.disc((x+.088*k,1.788,.207),.059,.033,'iron',16)
                f.disc((x+.088*k,1.788,.239),.046,.041,'orange' if k<0 else 'aqua',16)
            f.plate((x,1.572,.179),(.416,.138,.041),'blue',.029,.004)
            f.label('CYCLE',x,1.57,.202,.049,'white')
        f.handhold(x,.956,.076,.431,.124,.022,'orange')
        f.plate((x,1.171,.084),(.446,.095,.064),'slate',.016,.004)
        f.stripes(x,1.179,.12,.398,.067,'white',7)
        # Flexible stainless pressure lines below a removable shoulder cover.
        for k in (-1,1):
            a=V((s*2.037,.473+k*.065,3.525))
            b=V((s*1.688,1.172+k*.064,3.178))
            flex([a,a+Y*.268,a+Y*.452-Z*.063,b+X*s*.269+Z*.15,b],.042,
                 'copper' if k<0 else 'rubber',12)
        TOP.plate((s*2.021,1.079,3.014),(.578,1.289,.183),'linen',.071,.014)
        TOP.studs(s*2.021,1.079,3.108,.433,1.117,.021)
        TOP.handhold(s*2.021,1.134,3.109,.703,.147,.023,'orange',True)


def press():
    machine_base('Press',5,4)
    platform()
    jaws()
    crown()
    furnace()
    services()
