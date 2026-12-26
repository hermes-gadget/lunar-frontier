"""F01 vacuum induction cell with a cylindrical ceramic hearth and a charging bell."""
from math import pi,tau,cos,sin
from fabricate import X,Y,Z,TOP,wall,Basis,part,rod,bar,hose,flex
from hatches import crest,pipe_union
from common import marker,beacon,status,vent,panel_name,fence
from metallurgy import control,contact,axis,operator,lamps_on,arms,warning_panel,saddle,fan,gas_bottle


X0=-.136


def hot():
    control('SmelterHeat','Visible during induction. Disable for a cold chamber.')


def cradle():
    part('SmelterFrame')
    # Load-bearing shoulders on both sides of the 1.30 m clear transfer tunnel.
    for k in [-1,1]:
        for j in [-1,1]:
            g=TOP.at(k*1.641,j*1.258)
            g.plate((0,0,.801),(1.027,1.092,.236),'blue',.117,.018,5)
            g.plate((0,0,1.667),(.911,.991,1.717),'graphite',.119,.016,4)
            g.plate((0,0,2.449),(1.041,1.081,.241),'iron',.109,.015,4)
            for s in [-1,1]:
                g.plate((.406*s,0,1.598),(.137,.897,1.368),'slate',.049,.008)
                g.plate((.464*s,0,1.637),(.081,.748,1.079),'shell',.033,.006)
            # The side facing an incoming pallet has a lit guide, smooth cheeks
            # and a service grip set outside the two body rails.
            f=wall('x',k,2.121,k*j*1.258)
            f.plate((0,1.672,0),(.869,1.329,.107),'blue',.057,.009,4)
            vent(f,0,1.821,.051,.661,.689,7)
            f.plate((0,1.321,.068),(.711,.187,.077),'shell',.024,.007)
            f.label('INDUCTION',0,1.328,.109,.058,'ink',gap=.231,weight=.133)
            status(f,0,2.267,.067,'Smelter',.642)
            part('SmelterFrame')
            f.handhold(.391*k*j,1.72,.075,.571,.133,.018,'orange',True)
        # The inside lamps throw a narrow registration line over the sled.
        f=wall('y',-k,-.762)
        for j in [-1,1]:
            f.plate((1.661*j,1.767,.029),(.776,.734,.047),'slate',.047,.011)
            f.plate((1.661*j,1.773,.054),(.144,.56,.047),'graphite',.027,.007)
            f.plate((1.661*j,1.769,.079),(.063,.426,.018),'gold',.018,.004)
    TOP.plate((0,0,2.633),(4.526,3.467,.208),'blue',.229,.024,7)
    TOP.plate((0,0,2.738),(4.652,3.509,.107),'shadow',.241,.017,6)
    TOP.plate((0,0,2.791),(4.308,3.318,.084),'iron',.191,.011,6)
    for j in [-1,1]:
        f=wall('y',j,1.732)
        f.plate((0,2.68,.016),(3.877,.254,.101),'graphite',.039,.009)
        f.plate((0,2.699,.069),(2.087,.125,.026),'shell',.018,.003)
        f.label('VACUUM INDUCTION',0,2.701,.084,.073,'ink',gap=.419,weight=.157)
        for k in [-1,1]:
            f.plate((1.469*k,2.671,.061),(.711,.112,.031),'bay',.021,.003)
            f.stripes(1.466*k,2.674,.078,.67,.104,'ink',9)
            f.stud(k*1.873,2.673,.069,.024,hero=True)
        h=wall('x',j,2.299)
        h.plate((0,2.685,.018),(2.914,.275,.061),'shell',.039,.007)
        h.plate((0,2.682,.044),(1.718,.199,.057),'blue',.021,.005)
        h.label('F01',0,2.694,.076,.112,'white',gap=.296,weight=.148)
        for k in [-1,1]:
            h.plate((.552*k,2.688,.078),(.397,.069,.043),'aqua',.017,.004)
    contact('TopDeck',(0,0,2.675),(4.56,3.418,.286))


def sight():
    """A narrow optical port shows the melt behind a screw-fastened splash ring."""
    part('SmelterHearth')
    p=TOP.at(X0,1.253)
    p.disc((0,0,.764),.569,.17,'iron',32,.011)
    p.radial((0,0,0),[(.428,.812),(.516,.931),(.532,1.071),(.537,2.151),(.497,2.327),
             (.35,2.429),(.268,2.494),(.269,2.561)],'chamotte',40)
    for z in [1.046,2.174]:
        p.disc((0,0,z),.559,.124,'graphite',36)
        p.disc((0,0,z+.05),.566,.041,'bright',40)
    for i in range(3):
        p.disc((0,0,2.297+.077*i),.467-i*.048,.043,'copper',30)
    f=wall('y',1,1.721,-X0,1.611)
    f.plate((0,0,0),(.876,.996,.238),'iron',.123,.018,6)
    f.studs(0,0,.119,.72,.836,.032,hero=True)
    f.disc((0,0,.109),.418,.099,'graphite',40,.012)
    f.rim((0,0,.164),.414,.29,.067,'titanium',44,.005)
    f.rim((0,0,.198),.336,.274,.042,'brick',40,.005)
    f.rim((0,0,.222),.307,.271,.026,'gilt',40)
    f.disc((0,0,.169),.284,.041,'smoke',34)
    arms(f,.374,.199,12,.019)
    hot()
    f.disc((0,0,.196),.277,.012,'ember',40)
    for j in range(9):
        y=(j-4)*.052
        w=2*(.252**2-y*y)**.5
        f.plate((0,y,.205),(w,.041,.019),'induction' if 1<j<6 else 'hot',.017,.003,2)
    part('SmelterHearth')
    for j in [-1,1]:
        f.plate((.177*j,0,.218),(.031,.484,.023),'iron',.01,.002)
    warning_panel(f.at(0,-.461,.131),'HOT SURFACE',.551,.083)
    marker('HeatSource',f.p(0,0,.236))
    # Return bends into the two side manifolds leave the sight path open.
    for k in [-1,1]:
        x=k*.868
        g=TOP.at(x,1.251)
        g.plate((0,0,.78),(.416,.887,.164),'slate',.039,.009)
        gas_bottle(g.at(0,-.237,.817),1.168,.193,'shadow','brick')
        for i in range(2):
            u=(x+(.071 if k<0 else -.055)*(i*2-1))
            rod((u,1.593,.868),(u,1.593,2.234),.057,'brass' if i else 'iron',14)
            for z in [1.063,1.342,1.884,2.171]:
                rod((u,1.593,z-.051),(u,1.593,z+.062),.079,'graphite',12)
                rod((u,1.593,z+.027),(u,1.593,z+.063),.081,'bright',12)
            flex([(u,1.593,2.192),(u,1.573,2.318),(u-.094*k,1.472,2.401),
                  (X0+.203*k,1.311,2.378)],.053,'copper',12)
        q=wall('y',1,1.721,-x,1.572)
        q.plate((0,0,0),(.402,.386,.083),'blue',.053,.009)
        pipe_union(q,0,.023,.041,.114,'bay' if k<0 else 'mint')


def control_station():
    part('SmelterServices')
    for k in [-1,1]:
        f=wall('y',1,1.742,k*1.645)
        f.plate((0,1.611,0),(.923,1.479,.136),'linen',.081,.011,4)
        f.plate((0,2.117,.062),(.84,.348,.074),'blue',.041,.01)
        f.studs(0,1.621,.073,.809,1.33,.019,hero=True)
        f.handhold(k*.435,1.582,.065,.633,.088,.023,'orange',True)
        if k==1:
            panel_name(f,0,1.552,.079,'F01','SMELTER',.691,.699)
            f.label('REDUCTION',0,2.121,.102,.069,'white',gap=.277,weight=.136)
            status(f,0,1.061,.081,'Smelter',.633)
            part('SmelterServices')
        else:
            operator(f.at(0,1.535,.04),'Smelter','INDUCTION','brick',('COIL','BATH'),(7,4))
            part('SmelterServices')
            f.plate((0,2.116,.102),(.677,.184,.023),'rubber',.031,.005)
            for i in range(7):
                f.plate(((i-3)*.083,2.118,.114),(.053,.113,.021),
                        'gold' if i<4 else 'iron',.013,.002)
    f=wall('y',-1,1.741)
    f.plate((-.202,1.607,-.541),(1.837,1.642,.829),'graphite',.088,.014,5)
    for k in [-1,1]:
        h=f.at(1.65*k,1.742)
        h.plate((0,0,0),(.873,1.197,.167),'shell',.064,.012,4)
        fan(h.at(0,.131,.093),.324)
        h.studs(0,0,.093,.759,1.046,.019,hero=True)
        vent(h,0,-.383,.081,.628,.19,3)
        h=f.at(-.222+.417*k,1.677,-.047)
        h.plate((0,0,0),(.733,1.429,.226),'slate',.048,.009)
        vent(h,0,.128,.109,.647,.953,11)
        h.plate((0,-.548,.109),(.597,.139,.053),'blue',.013,.003)
        h.label('COOLANT',0,-.546,.138,.049,'white',gap=.253,weight=.147)
    for i in range(3):
        x=.717+.147*i
        flex([(x,-1.041,.786),(x,-1.357,1.022),(x,-1.648,1.267),
              (x,-1.516,2.234),(x,-1.316,2.492)],.049,['iron','bay','bright'][i],12)


def vessel():
    """Helical bus, insulated ribs and the apertures of the induction jacket."""
    part('SmelterVessel')
    g=TOP.at(X0,0,2.829)
    g.disc((0,0,.082),1.171,.164,'graphite',48,.009)
    g.disc((0,0,.148),1.139,.067,'titanium',48,.005)
    arms(g,1.051,.183,20,.031)
    g.radial((0,0,0),[(.881,.137),(.946,.266),(.944,1.311),(.899,1.452),(.78,1.553),
             (.699,1.587),(.673,1.67)],'chute',52)
    for k in range(4):
        z=.34+k*.26
        g.disc((0,0,z),.951,.197,'brick',48)
        g.disc((0,0,z-.067),.954,.043,'chamotte',48)
        hot()
        g.disc((0,0,z+.079),.954,.051,'ember',48)
        part('SmelterVessel')
    points=[]
    for i in range(217):
        t=i/216
        a=4.5*tau*t-pi*.5
        points.append(g.p(1.021*cos(a),1.021*sin(a),.232+1.116*t))
    hose(points,.06,'copper',12)
    # The hot bus terminates on insulated lugs below the two shoulders.
    for i,point in enumerate([points[0],points[-1]]):
        sign=-1 if not i else 1
        a=Basis(point,g.u*sign,g.n)
        a.disc((0,0,0),.093,.149,'ceramic',18)
        a.disc((0,0,.067),.106,.034,'brass',18)
        flex([point,g.p(-.237,sign*1.113,.234+i*1.13),
              g.p(-.587,sign*1.139,.223+i*1.117),g.p(-1.078,sign*.929,.197+i*1.09),
              g.p(-1.432,sign*.86,.153+i*.979)],.051,'copper',12)
    for i in range(8):
        angle=pi/8+i*tau/8
        f=Basis(g.p(cos(angle)*1.08,sin(angle)*1.08,0),(-sin(angle),cos(angle),0),Z)
        w=.233 if i%2 else .327
        f.plate((0,.798,.003),(w,1.242,.134),'graphite',.061,.011)
        f.plate((0,.814,.069),(w-.046,.952,.039),'ceramic',.037,.007)
        for k in [-1,1]:
            f.plate((0,.797+k*.528,.039),(w+.068,.219,.127),'iron',.026,.005)
            f.stud(0,.797+k*.528,.104,.033,hero=True)
        f.plate((0,.747,.097),(.091,.473,.023),'slate',.024,.004)
        f.plate((0,.938,.107),(.056,.063,.019),'orange',.011,.002)
    g.rim((0,0,1.437),1.193,.659,.168,'linen',52,.014)
    g.rim((0,0,1.482),1.197,1.126,.079,'bay',52,.006)
    g.rim((0,0,1.561),1.117,.733,.091,'iron',52,.007)
    arms(g,1.025,1.609,16,.027)
    g.rim((0,0,1.634),.964,.535,.107,'graphite',52,.007)
    marker('ChargeBell',g.p(0,0,2.076))
    contact('UpperVessel',(X0,0,3.967),(2.337,2.35,2.267))


def feed():
    """Index the feed annulus while the central plug moves independently."""
    g=TOP.at(X0,0,4.529)
    axis('SmelterRotor',g.o,'rotate','Y','Rotate around local Y at 0.76 rad/s while charging.')
    g.rim((0,0,.079),.963,.592,.157,'titanium',52,.011)
    g.rim((0,0,.146),.941,.618,.052,'blue',48,.005)
    for i in range(18):
        h=g.at(0,0,.175,tau*i/18)
        h.plate((.778,0,0),(.224,.134,.083),'bay' if i%3==0 else 'iron',.019,.004)
        h.stud(.772,0,.044,.022,hero=True)
        h.plate((.931,0,-.089),(.119,.15,.139),'shadow' if i%3 else 'bay',.027,.004)
    axis('SmelterBell',g.o,'translate','Y','Raise along local Y from rest to +0.228 m while charging.',
         [0,.228])
    g.radial((0,0,0),[(.338,-.338),(.377,-.19),(.372,.117),
             (.54,.139),(.542,.236),(.482,.268),(.406,.349),(.269,.399)],'shell',36)
    g.disc((0,0,.215),.558,.074,'graphite',36)
    g.disc((0,0,.269),.494,.041,'bay',36)
    g.disc((0,0,.411),.274,.083,'titanium',28)
    g.disc((0,0,.469),.162,.084,'iron',24)
    g.rim((0,0,.523),.173,.113,.071,'bright',26)
    g.disc((0,0,.524),.109,.042,'ink',20)
    for k in [-1,1]:
        g.handhold(0,.206*k,.354,.238,.116,.019,'orange')


def exchange():
    part('SmelterServices')
    # Cooling plant with a stack of circulating thermal vanes on the right.
    g=TOP.at(1.669,-.179,2.833)
    g.plate((0,0,.059),(1.083,2.28,.126),'blue',.068,.011,4)
    g.plate((0,0,.607),(.754,1.823,1.041),'graphite',.076,.011)
    for j in range(10):
        h=g.at(0,0,.169+j*.093)
        h.plate((0,0,0),(.948,2.013,.053),'titanium',.053,.007)
        h.plate((.466,0,.009),(.041,1.792,.046),'bright',.011,.002)
    for j in [-1,1]:
        x=.313*j
        for k in [-1,1]:
            rod(g.p(x,k*.781,.084),g.p(x,k*.781,1.237),.039,'iron',12)
    g.plate((0,0,1.147),(1.011,2.141,.171),'linen',.053,.009)
    g.plate((0,0,1.236),(.893,1.967,.071),'blue',.054,.008)
    for k in [-1,1]:
        fan(g.at(0,.482*k,1.266),.357)
        h=wall('y',k,1.015-k*.179,-k*1.669)
        h.plate((0,3.421,.008),(.61,.733,.083),'shadow',.041,.009)
        vent(h,0,3.433,.044,.51,.612,6)
    h=wall('x',1,2.128,-.179,3.451)
    h.plate((0,0,.009),(.627,.608,.143),'shell',.063,.011)
    crest(h,0,.046,.084,.266,'bay')
    h.label('F01',0,-.166,.085,.077,'ink',gap=.33,weight=.143)
    # Insulated circulation bottles and a single offset recovery column.
    g=TOP.at(-1.856,.156,2.826)
    g.plate((0,0,.053),(.851,2.756,.118),'blue',.069,.012)
    for i in [-1,1]:
        h=g.at(0,.869*i,.104)
        a=gas_bottle(h,1.059,.309,'linen','brick')
        flex([a,h.p(0,0,1.269),h.p(.14,-.049*i,1.361),
              h.p(.421,-.185*i,1.387),h.p(.831,-.38*i,1.213)],.051,'bright',12)
    g.disc((0,0,.949),.278,1.764,'copper',26)
    for j in range(7):
        g.disc((0,0,.234+j*.229),.319,.082,'iron',22)
    g.disc((0,0,1.816),.319,.181,'graphite',24)
    g.disc((0,0,1.918),.302,.091,'linen',24)
    beacon(-1.856,.156,4.767,'Smelter')
    marker('StatusLamp',(-1.856,.156,5.001))
    lamps_on('Smelter')


def build():
    saddle('Smelter')
    cradle()
    sight()
    control_station()
    vessel()
    feed()
    exchange()
