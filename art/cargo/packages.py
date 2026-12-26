"""The six reusable freight silhouettes, with a common pair of side code plates."""
from math import cos,sin,pi,tau
from fabricate import TOP,wall,part,rod,bar,hose,flex
from common import marker

ORDERS={
    'cast':('Cast machine housings','F6B534'),
    'electronics':('Shielded electronics cases','28B59C'),
    'cable':('Armoured cable reel','EB652C'),
    'refractory':('Rolled refractory cloth','B64241'),
    'reservoir':('Service fluid tank','227FD0'),
    'dewar':('Vacuum-jacketed propellant flask','9058C4'),
}


def panel(f,pos,size,material,r=0,b=0,n=1):
    # A bevel on a sub-centimetre lip mostly enlarges the index stream. Keep a
    # small corner radius on the outline, then cut straight down to the back.
    if b<=.002 and min(size)<.057:
        b=0
    f.plate(pos,size,material,r,b,n)


def block(pos,size,material,r=0,b=0,n=1):
    panel(TOP,pos,size,material,r,b,n)


def band(far):
    if not far:
        part('ColorBand')


def body():
    part('CargoBody')


def stand(far):
    """Two load-bearing feet, a handling lip and a code plate on each long face."""
    body()
    marker('Base',(0,0,0))
    marker('Pickup',(0,0,1.025))
    for k in [-1,1]:
        marker('CargoLabel'+('Left' if k<0 else 'Right'),(k*.369,0,.38))
    if far:
        block((0,0,.053),(.709,1.043,.106),'graphite',.03)
        block((0,0,.122),(.702,1.038,.04),'route')
        for k in [-1,1]:
            block((.318*k,0,.232),(.056,.491,.202),'iron')
            block((.337*k,0,.343),(.046,.542,.211),'route')
            block((.357*k,0,.38),(.013,.484,.118),'ink')
        return
    for k in [-1,1]:
        block((k*.232,0,.041),(.165,1.028,.082),'rubber',.021,.004)
        block((k*.232,0,.051),(.179,1.037,.042),'iron',.015)
    block((0,0,.083),(.729,1.064,.066),'graphite',.051,.007,2)
    block((0,0,.109),(.713,1.027,.051),'slate',.039)
    band(False)
    block((0,0,.126),(.72,1.046,.029),'route',.031,.003)
    body()
    for k in [-1,1]:
        f=wall('x',k,.34)
        for j in [-1,1]:
            panel(f,(j*.24,.228,-.028),(.069,.252,.057),'iron',.013)
            panel(f,(j*.24,.194,-.009),(.048,.091,.043),'shadow',.009)
        panel(f,(0,.34,-.018),(.588,.235,.054),'blue',.031,.006,2)
        band(False)
        panel(f,(0,.374,.009),(.606,.193,.019),'route',.022,.002,2)
        body()
        panel(f,(0,.38,.019),(.533,.148,.012),'ink',.014,.002,2)
        for j in [-1,1]:
            f.disc((.282*j,.382,.022),.012,.011,'bright',6,0)
            for i in range(4):
                x=(.147+.019*i)*j
                f.line((x,.236),(x+.011,.257),.012,.008,'linen')
        panel(f,(0,.248,.011),(.22,.027,.016),'rubber',.004)
        panel(f,(0,.25,.018),(.185,.015,.006),'mint',.002)


def casting(far):
    """Three stacked flanged pump bodies with paired through-bores and cooling ribs."""
    if far:
        for level in range(3):
            z=.194+.219*level
            block((0,0,z),(.569,.932,.093),'slate',.047)
            for k in [-1,1]:
                TOP.disc((0,.219*k,z+.096),.211,.156,'titanium',8,0)
        for k in [-1,1]:
            TOP.rim((0,.219*k,.795),.208,.122,.083,'bright',10,0)
            block((k*.272,0,.472),(.058,.106,.683),'route')
        return
    for level in range(3):
        z=.145+.227*level
        g=TOP.at(0,0,z)
        panel(g,(0,0,.042),(.563,.148,.084),'slate',.027,.005)
        for k in [-1,1]:
            panel(g,(k*.233,0,.054),(.068,.869,.108),'iron',.019,.004)
            h=g.at(0,k*.219)
            h.radial((0,0,0),[(.204,.004),(.224,.018),(.224,.07),(.199,.099),
                    (.172,.169),(.162,.184),(.098,.184),(.091,.177),(.091,.004)],
                    'iron',14,False)
            h.rim((0,0,.163),.21,.097,.043,'titanium',14,.003 if level==2 else 0)
            h.rim((0,0,.197),.171,.093,.042,'bright',14,.002 if level==2 else 0)
            if level==2:
                for i in range(8):
                    q=h.at(0,0,0,tau*i/8)
                    q.disc((.136,0,.219),.016,.002,'chute',8,0)
                    panel(q,(.192,0,.117),(.04,.041,.086),'iron',.006)
            for j in [-1,1]:
                panel(g,(j*.221,k*.401,.062),(.123,.135,.083),'titanium',.019,
                      .004 if level==2 else 0)
                if level==2:
                    g.disc((j*.221,k*.399,.106),.026,.006,'chute',10,0)
        if level<2:
            panel(g,(0,0,.225),(.531,.881,.023),'rubber',.031)
    for k in [-1,1]:
        for j in [-1,1]:
            x,y=k*.227,j*.395
            TOP.disc((x,y,.421),.017,.568,'iron',8,0)
            TOP.disc((x,y,.723),.028,.041,'brass',6,.002)
    band(False)
    block((0,0,.824),(.604,.063,.028),'route',.009,.004)
    for k in [-1,1]:
        block((.291*k,0,.478),(.032,.063,.698),'route',.009,.002)
    body()
    block((0,0,.842),(.141,.119,.031),'graphite',.015,.003)
    block((0,0,.861),(.106,.071,.018),'bright',.008)


def electronics(far):
    """Two field-replaceable transit cases with ESD traces and recessed catches."""
    for i in range(2):
        g=TOP.at(0,0,.142+.354*i)
        if far:
            panel(g,(0,0,.168),(.636,.987,.336),'linen',.023)
            panel(g,(0,0,.213),(.648,.998,.058),'route')
            for k in [-1,1]:
                for j in [-1,1]:
                    panel(g,(k*.293,j*.45,.17),(.083,.113,.339),'graphite')
            continue
        panel(g,(0,0,.139),(.636,.981,.251),'linen',.052,.012,2)
        panel(g,(0,0,.23),(.639,.992,.056),'rubber',.049,.003,2)
        panel(g,(0,0,.287),(.632,.978,.114),'shell',.051,.008,2)
        band(False)
        panel(g,(0,0,.247),(.644,.997,.033),'route',.047,.003,2)
        body()
        for k in [-1,1]:
            for j in [-1,1]:
                f=g.at(.269*k,.437*j,.173)
                panel(f,(0,0,0),(.118,.131,.344),'graphite',.026,.006)
                for face in (-1,1):
                    panel(f,(0,0,face*.132),(.136,.144,.084),'rubber',.029,.005)
                    panel(f,(0,0,face*.131),(.139,.149,.033),'shadow',.029)
            h=wall('y',k,.485,0,.142+i*.354)
            panel(h,(0,.143,0),(.372,.142,.038),'graphite',.026,.005)
            panel(h,(0,.14,.013),(.318,.112,.017),'rubber',.013)
            for j in [-1,1]:
                panel(h,(j*.124,.149,.022),(.044,.058,.044),'iron',.006)
            panel(h,(0,.142,.036),(.259,.035,.018),'bright',.005)
            h.line((-.071,.299),(.071,.299),.011,.016,'blue')
            f=wall('x',k,.319,0,.142+i*.354)
            for j in [-1,1]:
                q=f.at(.321*j,.19)
                panel(q,(0,0,.009),(.082,.181,.027),'iron',.017,.003)
                panel(q,(0,.007,.024),(.066,.116,.024),'bright',.009,.002)
                panel(q,(0,-.011,.039),(.047,.051,.014),'orange',.004)
            if i:
                panel(f,(0,.132,.003),(.374,.133,.017),'blue',.029,.004)
                for j in range(6):
                    x=(j-2.5)*.051
                    f.line((x-.016,.098),(x+.013,.162),.014,.023,'mint')
        if i==1:
            panel(g,(0,0,.341),(.428,.802,.023),'blue',.024,.003)
            for j in [-1,1]:
                for k in range(4):
                    y=(.028+.056*k)*j
                    g.line((.003,y),(.127*j,y),.354,.012,'mint')
                    g.line((.127*j,y),(.166*j,y+j*.047),.354,.012,'mint')
                    g.disc((.166*j,y+j*.047,.356),.012,.003,'brass',8,0)
                for k in [-1,1]:
                    panel(g,(j*.159,k*.324,.355),(.063,.085,.021),'iron',.008)
                    g.disc((j*.159,k*.324,.371),.021,.012,'bright',6,0)
            panel(g,(0,0,.365),(.192,.237,.026),'graphite',.027,.003,2)
            g.ink([(-.068,-.077),(.068,-.077),(0,.077)],.38,'saffron')
            g.ink([(-.021,-.012),(.003,.036),(.012,.036),(.001,.003),
                   (.024,.003),(-.008,-.056),(-.003,-.013)],.381,'ink')


def reel(far):
    """Horizontal spindle. The visible outside layer is a continuous helical cable."""
    z=.557
    spine=wall('x',1,0,0,z)
    if far:
        spine.disc((0,0,0),.314,.49,'copper',12,0)
        for k in [-1,1]:
            f=wall('x',k,.242,0,z)
            f.disc((0,0,0),.354,.042,'route',12,0)
            f.disc((0,0,.031),.173,.046,'slate',10,0)
            f.disc((0,0,.067),.096,.045,'rubber',8,0)
            panel(f,(0,-.207,.047),(.189,.435,.067),'iron')
        return
    spine.disc((0,0,0),.299,.417,'bronze',20,.002)
    # 10 close-wound turns follow a real pitch across the barrel.
    wire=[]
    for j in range(211):
        a=j*tau/21
        wire.append((-.189+j*.0018,.304*cos(a),z+.304*sin(a)))
    wire.extend([(.187,.276,z+.138),(.169,.167,z+.273),(.131,.073,z+.326)])
    hose(wire,.0188,'copper',6)
    rod((.134,.076,z+.327),(.123,.007,z+.327),.031,'rubber',8,0)
    rod((.124,.019,z+.327),(.109,-.068,z+.325),.021,'brass',8,0)
    rod((.111,-.058,z+.325),(.108,-.082,z+.323),.016,'iron',8,0)
    for k in [-1,1]:
        f=wall('x',k,.229,0,z)
        f.disc((0,0,0),.171,.042,'graphite',16,.004)
        f.rim((0,0,.022),.353,.274,.042,'iron',22,0)
        band(False)
        f.rim((0,0,.042),.346,.289,.033,'route',22,.003)
        body()
        f.disc((0,0,.023),.159,.079,'blue',14,.002)
        for i in range(6):
            g=f.at(0,0,.05,tau*i/6+.26)
            panel(g,(.228,0,0),(.161,.058,.043),'slate',.012,.003)
            g.disc((.312,0,.012),.013,.008,'bright',6,0)
        # Two braced cheeks retain the spindle. Leave its removable hex cap exposed.
        for j in [-1,1]:
            bar(f.p(.028*j,0,.068),f.p(.316*j,-.417,.068),.071,.047,
                'iron',.004,.002)
            panel(f,(.297*j,-.381,.059),(.139,.082,.092),'slate',.011,.002)
        f.disc((0,0,.079),.121,.071,'bright',16,.003)
        f.disc((0,0,.106),.099,.043,'graphite',14,.002)
        f.disc((0,0,.123),.061,.026,'brass',6,.002)
        f.disc((0,0,.133),.028,.012,'void',8,0)
        h=wall('y',k,.449,0,.191)
        panel(h,(0,0,0),(.574,.11,.096),'blue',.019,.003)
        h.stripes(0,0,.049,.373,.066,'saffron',6)


def spiral(g,r,z):
    # A dark trace on the cut edge follows the lapped ceramic fibre.
    prev=None
    for j in range(55):
        a=tau*j/18
        rr=r*(.252+.68*j/54)
        d=(cos(a),sin(a))
        pair=[((rr+v)*d[0],(rr+v)*d[1]) for v in [-.0026,.0026]]
        if prev:
            g.ink([prev[0],prev[1],pair[1],pair[0]],z,'clay')
        prev=pair


def rolls(far):
    """A bulk roll and two shorter firecloth stocks with open paper cores."""
    for i,(x,y,r,h) in enumerate([(0,.209,.244,.924),(.157,-.229,.149,.777),
                                  (-.157,-.229,.149,.834)]):
        g=TOP.at(x,y)
        n=10 if far else 18
        z=.139
        if far:
            g.disc((0,0,(z+h)*.5),r,h-z,'fiber',n,0)
            g.disc((0,0,h+.006),r*.248,.015,'chute',8,0)
        else:
            g.radial((0,0,0),[(r*.943,z),(r,z+.021),(r,h-.013),(r*.973,h),
                     (r*.235,h),(r*.226,h-.006),(r*.226,z)],'fiber',n,False)
            g.rim((0,0,h-.088),r*.237,r*.194,.192,'clay',14,0)
            g.rim((0,0,h+.006),r*.241,r*.193,.018,'paper',14,.002)
            spiral(g,r,h+.0012)
            for hh in (h-.216,h-.243):
                g.disc((0,0,hh),r+.002,.012,'clay',n,0)
            for k in [-1,1]:
                f=wall('x',k,x*k+r-.004,y*k,h-.301)
                panel(f,(0,0,0),(.117,.067,.014),'clay',.004)
                f.stripes(0,0,.009,.086,.041,'paper',3)
            # A doubled free edge passes under both straps.
            q=g.at(0,0,0,[.611,-.821,3.37][i])
            panel(q,(r*.985,0,(z+h)*.5),(.021,r*.531,h-z-.03),'paper',.006)
            panel(q,(r*1.01,-r*.239,(z+h)*.5),(.016,r*.071,h-z-.03),'clay',.002)
        band(far)
        for hh in [z+.154,h-.134]:
            g.disc((0,0,hh),r+.009,.063,'route',n,0 if far else .002)
        body()
        if not far:
            for hh in [z+.154,h-.134]:
                q=g.at(0,0,0,[.716,-.874,3.297][i])
                panel(q,(r+.012,0,hh),(.024,.077,.084),'iron',.004)
                panel(q,(r+.025,0,hh),(.011,.057,.046),'bright',.003)
    if not far:
        for k in [-1,1]:
            for j in [-1,1]:
                block((k*.299,j*.423,.315),(.069,.073,.408),'blue',.011,.004)
                block((k*.299,j*.423,.522),(.076,.082,.062),'iron',.013,.003)
            block((0,.463*k,.207),(.657,.075,.178),'chute',.021,.006)
            block((0,.463*k,.421),(.663,.042,.098),'graphite',.009,.003)
            f=wall('y',k,.481)
            f.stripes(0,.421,.006,.366,.052,'saffron',6)


def reservoir(far):
    """Stackable process tank, side sight gauges and a low-profile return hose."""
    if far:
        block((0,0,.427),(.581,.879,.572),'brine',.056)
        block((0,0,.721),(.551,.853,.081),'shell',.044)
        block((0,0,.574),(.603,.904,.087),'route',.041)
        for k in [-1,1]:
            for j in [-1,1]:
                block((k*.294,j*.437,.461),(.052,.074,.678),'graphite')
            block((0,k*.413,.79),(.652,.103,.083),'slate')
        TOP.disc((0,-.174,.792),.147,.091,'blue',12,0)
        TOP.disc((0,-.174,.845),.128,.039,'route',10,0)
        for k in [-1,1]:
            TOP.disc((k*.147,.197,.849),.057,.173,'iron',8,0)
        block((0,.197,.944),(.341,.058,.056),'rubber')
        return
    block((0,0,.43),(.59,.898,.583),'brine',.083,.035,3)
    block((0,0,.692),(.568,.879,.115),'shell',.072,.011,3)
    block((0,0,.191),(.598,.913,.108),'blue',.053,.008,2)
    block((0,0,.557),(.599,.911,.108),'graphite',.065,.004,3)
    band(False)
    block((0,0,.553),(.606,.917,.081),'route',.071,.003,3)
    body()
    for k in [-1,1]:
        for j in [-1,1]:
            x,y=k*.293,j*.433
            block((x,y,.459),(.061,.076,.669),'iron',.016,.003)
            block((x,y,.182),(.094,.137,.107),'graphite',.019,.004)
            block((x,y,.761),(.098,.127,.112),'graphite',.022,.005)
            TOP.disc((x,y,.824),.031,.021,'bright',8,.002)
            TOP.disc((x,y,.836),.018,.008,'chute',6,0)
            block((k*.3,j*.33,.44),(.033,.043,.601),'slate',.007)
        # Bright meniscus under three gauge ticks on each narrow end.
        f=wall('y',k,.449)
        panel(f,(0,.445,.016),(.19,.487,.062),'blue',.033,.004)
        panel(f,(0,.455,.049),(.139,.427,.019),'rubber',.03,.003)
        panel(f,(-.017,.451,.059),(.063,.361,.016),'dim',.015)
        panel(f,(-.017,.389,.068),(.047,.216,.009),'ice',.013)
        panel(f,(-.017,.502,.071),(.057,.017,.007),'mint',.005)
        for i in range(9):
            row=.297+.039*i
            f.line((.024,row),(.057 if not i%2 else .044,row),.06,.006,'white')
        h=TOP.at(0,k*.422)
        panel(h,(0,0,.773),(.614,.068,.072),'iron',.023,.003)
        panel(h,(0,0,.791),(.345,.078,.069),'rubber',.019,.004)
        f=wall('x',k,.298)
        for x in [-.141,0,.141]:
            f.line((x-.035,.647),(x+.038,.647),.005,.022,'blue')
    h=TOP.at(0,-.195)
    h.disc((0,0,.768),.151,.056,'graphite',18,.005)
    h.disc((0,0,.805),.134,.043,'titanium',16,.003)
    band(False)
    h.disc((0,0,.839),.143,.047,'route',12,.004)
    body()
    panel(h,(0,0,.873),(.074,.219,.048),'blue',.021,.003)
    for k in [-1,1]:
        g=TOP.at(.149*k,.194)
        g.disc((0,0,.761),.081,.049,'iron',12,.004)
        g.disc((0,0,.798),.063,.038,'brass',8,.002)
        g.disc((0,0,.821),.054,.047,'blue' if k>0 else 'brick',12,.003)
        g.disc((0,0,.852),.037,.042,'bright',10,.002)
    flex([(-.149,.194,.854),(-.149,.194,.914),(-.102,.201,.947),(.101,.209,.941),
          (.139,.201,.924),(.149,.194,.859)],.026,'rubber',8,3)


def dewar(far):
    """Single polished vacuum vessel. Protected fill head with two phase couplings."""
    if far:
        TOP.radial((0,0,0),[(.214,.138),(.28,.247),(.28,.677),(.251,.747),
                   (.113,.822),(.106,.899)],'shell',12)
        for z in [.257,.684]:
            TOP.disc((0,0,z),.289,.071,'route',12,0)
        TOP.disc((0,0,.894),.155,.078,'iron',10,0)
        for k in [-1,1]:
            for j in [-1,1]:
                block((.212*j,k*.296,.552),(.043,.056,.812),'iron')
            block((0,k*.296,.963),(.449,.06,.052),'slate')
        return
    TOP.disc((0,0,.174),.263,.101,'rubber',20,.006)
    TOP.radial((0,0,0),[(.172,.159),(.226,.188),(.258,.219),(.281,.267),
               (.281,.678),(.269,.724),(.251,.752),(.209,.786),(.123,.822),(.096,.829),
               (.096,.878)],'shell',26)
    TOP.disc((0,0,.488),.282,.129,'titanium',26,.003)
    TOP.disc((0,0,.446),.285,.022,'iron',26,.002)
    for z in [.276,.681]:
        TOP.disc((0,0,z),.291,.107,'graphite',24,.007)
        band(False)
        TOP.disc((0,0,z),.294,.072,'route',24,.004)
        body()
        for k in [-1,1]:
            TOP.disc((0,0,z+.043*k),.294,.014,'bright',24,0)
    for k in [-1,1]:
        # An open tubular crash frame surrounds both bulb ends.
        path=[(-.227,.296*k,.147),(-.227,.296*k,.802),(-.199,.296*k,.907),
              (-.136,.296*k,.967),(.144,.296*k,.967),(.202,.296*k,.907),
              (.227,.296*k,.802),(.227,.296*k,.147)]
        hose(path,.024,'iron',8)
        rod((-.12,.296*k,.967),(.12,.296*k,.967),.03,'rubber',10,.002)
        for j in [-1,1]:
            block((.227*j,.296*k,.219),(.074,.091,.164),'blue',.009,.003)
            block((.227*j,.296*k,.73),(.066,.087,.109),'slate',.008,.003)
        block((0,.304*k,.731),(.471,.057,.061),'slate',.011,.002)
        block((0,.325*k,.35),(.506,.041,.057),'iron',.006)
        f=wall('y',k,.332)
        panel(f,(0,.48,0),(.249,.319,.038),'blue',.036,.005)
        f.disc((0,.518,.032),.092,.044,'iron',16,.002)
        f.disc((0,.518,.054),.08,.018,'ink',18,0)
        f.disc((0,.518,.064),.069,.013,'linen',18,0)
        for j in range(7):
            h=f.at(0,.518,.073,(j-3)*.462)
            h.line((0,.044),(0,.063),0,.007,'carmine' if j==0 else 'graphite')
        f.line((-.017,-.013+.518),(.033,.551),.075,.009,'carmine')
        f.disc((0,.518,.074),.013,.008,'graphite',6,0)
        f.stripes(0,.376,.021,.196,.057,'saffron',4)
        for j,tone in [(-1,'brick'),(1,'cobalt')]:
            h=f.at(.078*j,.724,.01)
            h.disc((0,0,0),.049,.044,'brass',10,0)
            h.disc((0,0,.028),.041,.031,tone,12,0)
            h.rim((0,0,.056),.043,.026,.039,'bright',12,0)
            h.disc((0,0,.057),.027,.009,'chute',10,0)
    TOP.disc((0,0,.826),.149,.04,'iron',20,.004)
    TOP.disc((0,0,.851),.116,.041,'brass',14,.003)
    TOP.disc((0,0,.899),.129,.053,'slate',18,.003)
    TOP.rim((0,0,.943),.133,.101,.051,'bright',18,.002)
    TOP.disc((0,0,.938),.101,.019,'graphite',18,.002)
    TOP.disc((0,0,.954),.066,.021,'brass',8,.002)
    for k in [-1,1]:
        flex([(.032*k,0,.893),(.071*k,.09*k,.896),(.078*k,.171*k,.858),
              (.078*k,.236*k,.759),(.078*k,.302*k,.725)],.018,'copper',8,3)


def make(name,far):
    stand(far)
    if name=='cast':
        casting(far)
    elif name=='electronics':
        electronics(far)
    elif name=='cable':
        reel(far)
    elif name=='refractory':
        rolls(far)
    elif name=='reservoir':
        reservoir(far)
    elif name=='dewar':
        dewar(far)
    else:
        raise KeyError(name)
