"""A02. An enclosed turning bed at the front and a traveling optical inspection head."""
from math import pi,tau,cos,sin
from fabricate import X,Y,Z,TOP,wall,Basis,part,rod,bar,hose,flex
from hatches import pipe_union,crest
from common import marker,beacon,status,vent,panel_name
from metallurgy import axis,control,lamps_on,contact,operator,arms,warning_panel,saddle,fan

DEPTH=1.263
HEIGHT=1.784


def bed():
    part('AssemblerHousing')
    for side in (-1,1):
        for end in (-1,1):
            g=TOP.at(side*1.707,end*1.263)
            g.plate((0,0,.786),(1.069,1.084,.21),'graphite',.107,.015,5)
            g.plate((0,0,1.486),(1.021,1.009,1.377),'blue',.127,.013,5)
            g.plate((0,0,2.277),(1.15,1.112,.447),'linen',.132,.017,5)
            g.plate((0,0,2.451),(1.117,1.113,.206),'cobalt',.088,.011,5)
            h=wall('x',side,2.204,side*end*1.263)
            h.plate((0,1.632,0),(.869,1.31,.067),'shadow',.047,.011)
            h.plate((0,1.887,.034),(.761,.61,.059),'blue',.039,.007)
            h.studs(0,1.629,.037,.781,1.159,.019,hero=True)
            h.handhold(-side*end*.364,1.574,.058,.429,.109,.017,'orange',True)
            if end>0:
                h.label('A02',0,1.983,.067,.153,'white',gap=.181,weight=.141)
                h.label('PRECISION',0,1.769,.068,.057,'white',gap=.261,weight=.147)
            else:
                fan(h.at(.021,1.887,.059),.255)
            vent(h,.041,1.309,.051,.544,.393,5)
            # Two return vents also carry the machine state alongside moving cargo.
            q=wall('y',-end,-.759,side*end*1.703)
            q.plate((0,1.687,0),(.786,1.216,.069),'iron',.073,.008)
            q.plate((0,1.661,.037),(.091,.965,.066),'mint',.017,.005)
            for k in [-1,1]:
                q.plate((.251*k,1.643,.036),(.073,.807,.056),'slate',.023,.005)
        # High longitudinal cheeks carry the metrology beam over the rail.
        g=TOP.at(side*1.791)
        g.plate((0,0,2.647),(.886,3.274,.198),'graphite',.118,.013,5)
        g.plate((0,0,2.744),(.827,3.201,.128),'shadow',.081,.011)
        h=wall('x',side,2.226)
        h.plate((0,2.686,.021),(3.038,.298,.067),'linen',.057,.009)
        h.plate((0,2.68,.066),(1.831,.194,.063),'graphite',.034,.005)
        h.label('A02',0,2.693,.1,.104,'white',gap=.201,weight=.137)
        for j in [-1,1]:
            status(h,.562*j,2.679,.084,'Assembler',.537)
            part('AssemblerHousing')
    g=TOP.at(0,DEPTH)
    g.plate((0,0,.779),(2.621,1.044,.152),'slate',.079,.013)
    g.plate((0,0,.929),(2.526,.933,.202),'graphite',.063,.009)
    g.plate((0,0,1.039),(2.479,1.013,.082),'titanium',.047,.007)
    g.plate((0,-.507,1.776),(2.676,.112,1.523),'slate',.071,.009)
    for i in range(5):
        g.plate((0,-.448,1.289+i*.214),(2.131,.087,.083),'iron',.01,.004)
    for k in [-1,1]:
        f=g.at(.983*k)
        f.plate((0,0,1.383),(.429,.78,.651),'blue',.067,.008)
        f.plate((0,0,1.832),(.397,.765,.561),'slate',.081,.011,5)
        f.plate((0,.341,1.399),(.36,.222,.531),'graphite',.043,.009)
        f.plate((0,.444,1.413),(.298,.092,.373),'shadow',.031,.006)
        f.studs(0,.416,1.732,.211,.071,.015)
    for side in [-1,1]:
        h=wall('y',side,1.736)
        h.plate((0,.888,.016),(2.369,.297,.161),'graphite',.044,.008)
        h.plate((0,.906,.096),(2.219,.199,.057),'iron',.032,.005)
        h.plate((0,.906,.127),(.656,.112,.016),'shell',.013,.003)
        h.label('CHIPS' if side>0 else 'RETURN',0,.908,.138,.055,'ink',gap=.286,weight=.137)
        for k in [-1,1]:
            h.stripes(k*.742,.904,.131,.612,.091,'saffron',7)
            h.stud(k*1.076,.903,.131,.021,hero=True)


def spindle():
    """Three chuck jaws face a live centre. A nonuniform index stripe exposes rotation."""
    part('AssemblerHousing')
    for k in [-1,1]:
        n=-k
        h=wall('x',n,-1.078,n*DEPTH,HEIGHT)
        h.disc((0,0,0),.373,.318,'graphite',36,.011)
        h.disc((0,0,.123),.38,.079,'linen',36,.006)
        h.disc((0,0,.174),.362,.063,'iron',36,.006)
        arms(h,.322,.207,10,.017)
        if k==1:
            h.radial((0,0,.198),[(.266,0),(.242,.073),(.179,.098),
                     (.148,.116),(.136,.168),(.093,.199),(.022,.257)],'titanium',26)
            h.disc((0,0,.291),.177,.047,'slate',26)
            h.disc((0,0,.247),.246,.03,'cobalt',26)
    h=wall('x',1,-.849,DEPTH,HEIGHT)
    axis('AssemblerSpindle',h.o,'rotate','X','Spin about local X at 3.6 rad/s during turning.')
    h.disc((0,0,.029),.286,.101,'titanium',32,.006)
    h.rim((0,0,.078),.286,.207,.069,'graphite',32,.005)
    h.rim((0,0,.094),.211,.122,.039,'bright',32)
    for j in range(3):
        f=h.at(0,0,.113,tau*j/3)
        f.plate((.228,0,0),(.205,.119,.127),'iron',.016,.003)
        f.plate((.231,0,.063),(.176,.092,.071),'bay' if not j else 'shadow',.014,.004)
        f.stud(.249,0,.101,.016,hero=True)
    # The complete blank rotates with the chuck while preserving a separate visibility switch.
    axis('AssemblerBlank',h.o,'rotate','X','Use the same phase as AssemblerSpindle. Hide when idle.')
    h.radial((0,0,0),[(.107,.087),(.136,.214),(.136,.347),(.169,.384),(.169,1.227),
             (.144,1.301),(.144,1.461),(.129,1.508),(.096,1.551)],'gilt',30)
    for k,z in enumerate([.239,.361,.444,.813,1.163,1.314,1.416]):
        r=.187 if 1<=k<=4 else .164
        h.disc((0,0,z),r,.069 if k==3 else .039,'billet',28,.005)
    for j in range(10):
        p=h.at(0,0,0,tau*j/10)
        p.plate((.168,0,.632),(.012,.039,.229),'copper',.006,.002)
    marker('SpindleAxis',h.p(0,0,.841))


def carriage():
    part('AssemblerHousing')
    # Two parallel guide bars support a traveling cutter block entirely in front of the work.
    for i,z in enumerate([1.153,1.356]):
        rod((-1.023,1.712,z),(1.023,1.712,z),.048,'bright',14)
        for k in [-1,1]:
            x=.949*k
            h=wall('x',k,.948,k*1.713,z)
            h.disc((0,0,0),.088,.183,'iron',14)
            h.disc((0,0,.101),.061,.049,'bay',12)
    h=TOP.at(0,1.722,1.251)
    axis('AssemblerCarriage',h.o,'translate','X',
         'Traverse from -0.474 to +0.474 m along local X during a cut.',[-.474,.474])
    h.plate((0,0,.021),(.431,.219,.413),'slate',.051,.009)
    for k in [-1,1]:
        rod(h.p(-.276,0,.102*k),h.p(.276,0,.102*k),.078,'titanium',16)
    q=wall('y',1,1.813,0,1.283)
    q.plate((0,0,.029),(.372,.284,.083),'cobalt',.041,.009)
    q.plate((0,0,.076),(.274,.111,.033),'graphite',.022,.004)
    q.stripes(0,0,.096,.216,.076,'saffron',4)
    q.studs(0,0,.071,.303,.213,.013,hero=True)
    h.plate((0,-.033,.27),(.359,.289,.097),'titanium',.039,.007)
    h.plate((0,-.033,.39),(.282,.219,.183),'graphite',.047,.009)
    h.disc((0,-.039,.494),.119,.06,'iron',8)
    h.disc((0,-.041,.532),.082,.052,'orange',8)
    h.disc((0,-.041,.569),.039,.04,'titanium',6)
    h.plate((0,-.168,.518),(.11,.144,.081),'billet',.013,.003)
    h.patch([(-.051,-.213),(0,-.263),(.051,-.213),(.042,-.171),(-.04,-.171)],
            .527,.041,'brass')
    marker('ToolContact',h.p(0,-.263,.527))


def cover():
    part('AssemblerHousing')
    f=wall('y',1,1.742)
    for k in [-1,1]:
        h=f.at(1.694*k,1.638,0)
        h.plate((0,0,0),(1.034,1.531,.174),'linen',.111,.018,5)
        h.plate((.06*k,.027,.079),(.816,1.362,.053),'shadow',.069,.009)
        h.studs(0,.008,.089,.933,1.393,.023,hero=True)
        h.handhold(.401*k,.041,.112,.564,.079,.017,'orange',True)
        if k>0:
            h.plate((-.047,.057,.109),(.738,.938,.093),'blue',.044,.007)
            panel_name(h,-.047,.101,.161,'A02','ASSEMBLER',.663,.68)
            status(h,-.049,-.371,.152,'Assembler',.57)
            part('AssemblerHousing')
            warning_panel(h.at(-.051,.593,.123),'LIVE TOOL',.569,.108)
        else:
            operator(h.at(.062,.036,.061),'Assembler','TOOL OFFSET','blue',
                     ('LATHE','LENS'),(8,5))
            part('AssemblerHousing')
            h.plate((.039,-.479,.103),(.679,.166,.067),'blue',.024,.007)
            for i in range(3):
                h.plate(((i-1)*.196+.039,-.479,.139),(.121,.084,.026),'mint',.02,.004)
    # Two short transparent fragment screens leave the cutter visible in the middle.
    for k in [-1,1]:
        h=f.at(.981*k,1.782,.121)
        h.plate((0,0,.014),(.347,1.136,.026),'crystal',.039,.006)
        h.frame((0,0,.013),(.391,1.183,.063),(.311,1.088),'iron',.052,.028,.007)
        h.plate((-.178*k,.024,.054),(.04,.956,.032),'saffron',.013,.003)
        for j in [-1,1]:
            h.plate((.191*k,.407*j,.017),(.109,.127,.083),'iron',.019,.004)
            h.stud(.191*k,.407*j,.063,.021,hero=True)
    h=TOP.at(0,1.294,2.534)
    h.plate((0,0,.02),(2.81,1.047,.223),'blue',.071,.011)
    h.plate((0,.037,.15),(2.84,1.03,.141),'linen',.059,.009)
    h.frame((0,0,.234),(2.26,.817,.054),(2.091,.652),'titanium',.076,.044,.007)
    h.plate((0,0,.242),(2.093,.652,.023),'graphite',.051,.006)
    for j in range(14):
        h.plate(((j-6.5)*.139,0,.261),(.079,.552,.049),'slate',.018,.004,1)
    f.plate((0,2.561,.091),(2.394,.286,.106),'cobalt',.061,.009)
    f.plate((0,2.557,.147),(1.939,.193,.038),'blue',.029,.005)
    f.label('PRECISION CELL',0,2.568,.168,.097,'white',gap=.399,weight=.14)
    for k in [-1,1]:
        f.stud(1.107*k,2.559,.142,.022,hero=True)
    control('ToolLight','Enable cutting-bed lamps during a cycle.')
    h.plate((0,.017,-.102),(1.974,.226,.047),'spark',.021,.004)


def optical_bench():
    part('AssemblerBridge')
    # The upper gantry uses built-up cheeks, a screw drive and two fixed guide bars.
    for k in [-1,1]:
        g=TOP.at(k*1.769,-.238,2.793)
        g.plate((0,0,.112),(.739,1.087,.249),'iron',.069,.009,5)
        g.plate((0,0,.638),(.674,.912,1.014),'blue',.082,.013,4)
        g.plate((0,0,1.156),(.791,1.013,.222),'shell',.059,.011,5)
        g.plate((0,0,1.244),(.733,.942,.126),'cobalt',.047,.008,4)
        for j in [-1,1]:
            h=wall('y',j,-.238*j+.421,-1.773*j*k,3.434)
            h.plate((0,0,0),(.621,.878,.133),'linen',.057,.008)
            h.plate((0,.034,.069),(.479,.661,.071),'graphite',.042,.007)
            for v in range(6):
                h.plate((0,(v-2.5)*.087+.041,.119),(.362,.043,.056),
                        'slate' if v!=1 else 'mint',.012,.002)
            h.studs(0,0,.067,.529,.786,.017,hero=True)
        h=wall('x',k,2.086,-k*.238,3.433)
        h.plate((0,0,0),(.823,.862,.116),'graphite',.077,.009)
        fan(h.at(0,0,.061),.325)
        h.studs(0,0,.061,.711,.739,.02,hero=True)
    TOP.plate((0,-.491,3.441),(3.017,.331,.651),'iron',.067,.011,5)
    TOP.plate((0,-.593,3.427),(3.077,.108,.687),'shell',.049,.007)
    for z in [3.231,3.666]:
        rod((-1.466,-.187,z),(1.466,-.187,z),.06,'bright',18)
    g=wall('x',1,0,-.028,3.447)
    g.disc((0,0,0),.067,3.085,'iron',20)
    for j in range(32):
        g.disc((0,0,(j-15.5)*.092),.088,.051,'titanium',12,.002)
    # A moving coaxial lens under its own service cover.
    h=TOP.at(0,.204,3.444)
    axis('AssemblerScanner',h.o,'translate','X',
         'Travel along local X between -1.01 and +1.01 m for inspection.',[-1.01,1.01])
    h.plate((0,-.121,.031),(.602,.689,.713),'blue',.073,.011,5)
    h.plate((0,-.062,.348),(.676,.721,.186),'linen',.057,.008,4)
    h.plate((0,-.049,.419),(.504,.5,.136),'cobalt',.041,.009)
    h.plate((0,-.081,.471),(.314,.303,.061),'iron',.033,.005)
    h.disc((0,.144,-.329),.261,.138,'titanium',26)
    h.disc((0,.144,-.441),.213,.217,'graphite',26)
    for j in range(3):
        h.disc((0,.144,-.376-.066*j),.231,.037,'iron',24)
    h.rim((0,.144,-.539),.219,.157,.071,'brass',26)
    h.disc((0,.144,-.561),.143,.051,'lens',26)
    f=wall('y',1,.415,0,3.429)
    f.plate((0,0,0),(.52,.552,.106),'shell',.067,.011)
    f.disc((0,.043,.061),.184,.067,'graphite',22)
    f.rim((0,.043,.101),.159,.119,.037,'iris',24)
    f.disc((0,.043,.127),.111,.044,'lens',22)
    f.disc((-.041,.073,.153),.023,.019,'ice',12)
    f.label('SURVEY',0,-.192,.056,.043,'ink',gap=.239,weight=.132)
    marker('InspectionAxis',h.p(0,.144,-.592))
    contact('Gantry',(0,-.025,3.249),(4.26,1.312,1.247))


def magazine():
    part('AssemblerMagazine')
    f=wall('y',-1,1.718)
    f.plate((0,1.694,-.483),(2.594,.92,.863),'slate',.087,.014)
    f.plate((0,2.37,-.454),(2.886,.438,.955),'blue',.071,.013)
    f.plate((0,2.523,-.436),(2.833,.183,1.008),'linen',.067,.011)
    f.plate((0,2.435,.067),(2.199,.264,.077),'graphite',.059,.007)
    f.label('TOOL MAGAZINE',0,2.446,.109,.093,'white',gap=.417,weight=.143)
    for i in range(7):
        x=(i-3)*.316
        h=f.at(x,1.629,-.053)
        h.plate((0,0,0),(.289,1.045,.209),'blue',.041,.007)
        h.plate((0,.129,.103),(.227,.684,.062),'shadow',.031,.005)
        h.plate((0,.137,.137),(.121,.309,.057),'graphite',.017,.003)
        h.handhold(0,.121,.163,.219,.046,.014,'bright',True)
        h.plate((0,-.368,.11),(.203,.171,.054),'shell',.024,.003)
        h.label('0'+str(i+1),0,-.365,.14,.068,'ink',weight=.148)
        h.plate((0,.347,.133),(.104,.031,.022),'iris' if i%2 else 'cobalt',.009,.002)
    for k in [-1,1]:
        h=f.at(k*1.701,1.735,.031)
        h.plate((0,0,0),(.959,1.061,.097),'shell',.081,.011)
        vent(h,.023,.087,.042,.778,.691,7)
        h.plate((0,-.36,.053),(.731,.141,.077),'graphite',.03,.005)
        for j in [-1,1]:
            pipe_union(h,.211*j,-.361,.097,.067,'mint' if j<0 else 'cobalt')
        # Bulkhead fittings carry both lines over the rear grille into the magazine.
        g=wall('y',-1,.808,k*1.767,3.434)
        g.plate((0,.047,-.038),(.313,.756,.172),'iron',.054,.008)
        g.plate((0,.047,.043),(.269,.697,.061),'blue',.042,.005)
        pipe_union(g,0,.273,.076,.089,'brick')
        pipe_union(g,0,-.166,.076,.076,'rubber')
        g.stripes(0,.061,.076,.201,.076,'saffron',4)
        for x,y,r,t in [(.598,-1.114,.089,'brick'),(1.172,-1.256,.076,'rubber')]:
            TOP.disc((k*x,y,2.616),r*1.68,.043,'slate',22)
            pipe_union(TOP,k*x,y,2.64,r,t)
        flex([(k*1.767,-.915,3.707),(k*1.72,-1.023,3.707),(1.337*k,-1.076,3.633),
              (.98*k,-1.184,3.249),(.621*k,-1.096,3.091),(.598*k,-1.114,2.559)],
             .057,'copper',12)
        flex([(k*1.767,-.915,3.268),(k*1.716,-1.027,3.209),(1.291*k,-1.098,3.086),
              (1.233*k,-1.306,2.788),(1.172*k,-1.256,2.51)],.046,'rubber',10)
    f=wall('y',-1,.635,0,3.451)
    f.plate((0,0,.011),(2.787,.528,.089),'graphite',.091,.011)
    f.label('A02',0,.031,.058,.224,'white',gap=.268,weight=.129)
    for k in [-1,1]:
        f.stripes(.849*k,.041,.058,.619,.161,'cobalt',7)
    beacon(1.769,-.238,4.092,'Assembler')
    marker('StatusLamp',(1.769,-.238,4.326))
    lamps_on('Assembler')


def build():
    saddle('Assembler')
    bed()
    spindle()
    carriage()
    cover()
    optical_bench()
    magazine()
