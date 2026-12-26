"""HALCYON. The ventral transfer flange is the origin. The bow points to +Y."""
from shipkit import *
from cameras import VIEWS

ORIGIN=V((0,0,0))
HUB=8.19

def eye(name,stage):
    record=next(v for v in VIEWS['halcyon'].values() if v['mount']==name)
    def blender(p): return V((p[0],-p[2],p[1]))
    p=blender(record['position_m'])
    n=(blender(record['aim_m'])-p).normalized()
    u=Z.cross(n).normalized()
    f=frame(u,n.cross(u))
    return socket(name,p,n,'camera',stage),p,f

def camera_head(name,b):
    lens,p,f=eye(name,b.stage)
    n=f[2]
    lens.turn(p,n,[(-.384,.184,'armor'),(-.322,.194,'black'),(-.294,.182,'orange'),
       (-.244,.183,'ivory'),(-.156,.177,'alloy'),(-.127,.154,'titanium'),(-.058,.151,'ink'),
       (-.048,.133,'black'),(-.118,.116,'glass'),(-.125,.063,'glass')],'glass',20)
    b.box(p-n*.404,(.522,.463,.307),'ink',.071,.012,f)
    b.box(p-n*.318,(.539,.422,.136),'ivory',.051,.01,f)
    b.tag('guide',local(p,f,0,.167,-.243),.31,.052,f)
    ringposts(b,p-n*.254,f,.418,.321,.018)
    return p-n*.444

def clamp(b,i):
    # The four receivers straddle rather than overlap the active ring's tabs.
    # Each dog follows an inclined guide. Its nose stays above the interface
    # in standby and descends behind the flared lip during the last excursion.
    d=rad(i,4,3*pi/16)
    t=Z.cross(d)
    f=frame(t,Z)
    travel=-d*.825-Z*.277
    def open_at(r,z,w=0.): return d*r+Z*z+t*w-travel
    c=open_at(1.317,.065)
    m=slider('CaptureLatch%02d'%(i+1),c,'Harbour',travel,
             'After face contact, drive all four to full travel. Return to zero before departure.')
    m.box(open_at(1.164,-.214),(.161,.055,.285),'titanium',.014,.005,f)
    m.box(open_at(1.063,-.198),(.142,.038,.081),'alloy',.012,.003,f)
    m.box(open_at(1.289,-.022),(.217,.449,.159),'orange',.027,.009,f)
    m.box(open_at(1.342,.047),(.241,.282,.096),'rib',.034,.008,f)
    m.box(open_at(1.357,.111),(.267,.136,.198),'alloy',.027,.008,f)
    for s in SIDES:
        m.shaft(open_at(1.347,.113,.128*s),open_at(1.347,.113,.171*s),.051,'chrome',10)
    m.bolt(open_at(1.39,-.043),d,.042,'alloyDark')
    # Bright contact lines on the leading edges identify the polished jaws.
    m.box(open_at(1.366,-.207),(.154,.019,.009),'alloy',.004,.001,f)
    m.box(open_at(1.365,-.178,.057),(.041,.011,.011),'titanium',.003,.001,f)
    for s in SIDES:
        q=d*1.191+Z*.061+t*(s*.224)
        end=d*2.414+Z*.472+t*(s*.224)
        b.shaft(q,end,.051,'chrome',12)
        b.beam(q+Z*.071,end+Z*.071,.083,.099,'armor',.007)
        b.box(end+Z*.226,(.139,.591,.236),'titanium',.029,.008,f)
        b.beam(q,d*1.536+Z*.738+t*s*.188,.104,.102,'alloyDark',.006)
        b.turn(end,d,[(-.041,.098,'ink'),(.129,.099,'alloy'),(.16,.084,'orange')],'orange',14)
    b.box(d*2.451+Z*.533,(.609,.193,.114),'ink',.052,.011,f)
    b.box(d*2.501+Z*.513,(.527,.154,.046),'ivory',.039,.006,f)
    b.tag('latch',d*2.529+Z*.506,.249,.063,f)
    b.box(d*1.996+Z*.767,(.699,.209,1.088),'alloyDark',.039,.013,f)
    return m

def harbour():
    b=Body('Harbour',ORIGIN,'Harbour')
    mating(ORIGIN,False)
    b.turn(ORIGIN,Z,[(.274,.719,'seal'),(.343,.811,'armor'),(.439,.854,'chrome'),
        (.462,.948,'ink'),(.511,1.022,'silver'),(.609,1.103,'armor'),(.676,1.244,'alloy'),
        (.78,1.398,'black'),(.857,1.596,'bronze'),(.956,1.783,'ink'),(1.33,1.963,'ivory'),
        (1.454,2.069,'ivory'),(1.539,2.018,'armor'),(1.702,1.921,'black'),
        (2.226,1.915,'copper'),(2.617,1.829,'alloyDark'),(2.776,2.033,'ink'),
        (3.019,2.229,'ivory'),(3.522,2.341,'mist'),(3.642,2.262,'titanium'),
        (3.721,2.039,'alloy'),(4.835,1.991,'copper'),(5.28,1.972,'titanium'),
        (5.676,1.777,'ink')],'ink',48)
    annulus(b,Z*1.842,Z,2.01,.164,.091,'orange',44)
    annulus(b,Z*3.735,Z,2.263,.171,.143,'orange',44)
    annulus(b,Z*4.689,Z,2.161,.269,.143,'alloyDark',44)
    approach_lights('DockLights','Harbour',Z*.529,-Z)
    for j in range(8):
        d=rad(j,8)
        f=frame(Z.cross(d),Z)
        b.box(d*1.154+Z*.61,(.268,.179,.156),'ink',.037,.009,f)
        b.box(d*2.117+Z*1.717,(.668,.669,.426),'ivory',.093,.016,f)
        b.box(d*2.329+Z*1.711,(.543,.584,.091),'rib',.073,.011,f)
        vent(b,d*2.394+Z*1.752,f,.433,.341,4)
        b.bolt(d*2.392+Z*1.502,d,.049,'alloy')
        q=d*2.082+Z*1.02
        b.box(q,(.487,.612,.262),'alloyDark',.061,.012,f)
        b.box(q+d*.141,(.394,.497,.09),'armor',.054,.008,f)
        b.tag('dock1',q+d*.194,.348,.097,f)
        rail(b,d*2.031+Z*1.943,d*2.611+Z*3.621,.126,'ivory','orange')
        b.box(d*2.424+Z*3.642,(.672,.341,.61),'ink',.066,.014,f)
    for j in range(4): clamp(b,j)
    for y in SIDES:
        f=facing(y)
        p=V((0,y*2.439,2.814))
        b.box(p,(2.862,.804,.303),'ink',.149,.021,f)
        b.box(p+f[2]*.153,(2.736,.673,.092),'bone',.108,.012,f)
        b.tag('HALCYON',local(p,f,-.214,.028,.204),1.884,.331,f)
        b.tag('wingb',local(p,f,1.023,.006,.209),.524,.419,f)
        ringposts(b,p+f[2]*.196,f,2.489,.487,.025)
        for x in SIDES:
            b.box((1.106*x,y*2.07,2.873),(.386,.833,.367),'alloyDark',.063,.009)
            rail(b,(1.012*x,y*1.999,3.047),(2.66*x,y*3.481,5.947),.229,'ivory')
            rail(b,(1.721*x,y*.974,3.437),(2.659*x,y*3.498,5.986),.122,'titanium')
            plate=V((1.124*x,1.815*y,1.53))
            b.box(plate,(.472,.486,.254),'ink',.076,.018)
            b.turn(plate,Z,[(0,.214,'titanium'),(.178,.204,'alloy'),(.211,.186,'orange'),(.297,.148,'ink')],'ink',16)
            b.pipe([plate+Z*.185,(1.209*x,1.927*y,2.236),
                (1.623*x,1.973*y,2.497),(1.638*x,1.982*y,3.978),(2.379*x,2.13*y,4.336),
                (2.391*x,2.789*y,5.926)],.116,'bronze',.246,12)
    for x in SIDES:
        f=side(x)
        p=X*(2.068*x)+Z*2.267
        b.box(p,(1.184,.617,.309),'ink',.08,.012,f)
        b.tag('transfer',p+f[2]*.167,.974,.184,f)
        ringposts(b,p+f[2]*.154,f,1.,.38,.032)
        for y in SIDES:
            b.box((x*2.597,3.52*y,5.811),(.998,.961,.941),'ink',.172,.026)
            b.box((x*2.637,3.52*y,5.587),(1.077,1.026,.329),'orange',.153,.019)
    # Outside the latch envelope, two dedicated, mechanically supported optics.
    p=camera_head('DockCamera',b)
    b.beam(p,(2.048,-.417,1.644),.237,.236,'ink',.011)
    b.box(p,(.429,.404,.226),'titanium',.076,.012)
    p=camera_head('BoomCamera',b)
    q=V((2.117,-1.022,2.967))
    a=V((2.618,-3.551,5.704))
    end=p+Z*.349
    b.box(p,(.709,.62,.553),'alloyDark',.084,.014)
    b.box(p+Z*.267,(.768,.672,.217),'orange',.08,.013)
    rail(b,q,end,.131,'alloyDark','orange')
    rail(b,a,end,.128,'ivory','alloy')
    rail(b,(2.611,-.276,5.922),end,.096,'alloy')
    for i in range(1,7):
        start=q.lerp(end,i/8)
        stop=a.lerp(end,(i+1)/8)
        b.shaft(start,stop,.053,'armor',10)
        b.shaft(a.lerp(end,i/8),start,.055,'alloy',10)




def spine():
    b=Body('Spine',(0,0,HUB),'Spine')
    # Four wide-set spars, joined with a service tunnel through the open truss.
    rails=[V((x*2.637,0,HUB+z*2.372)) for x,z in [(1,-1),(1,1),(-1,1),(-1,-1)]]
    for q in rails:
        b.shaft(q-Y*31.993,q+Y*30.731,.189,'alloy',12)
        unit=(Z*HUB-q).normalized()
        b.shaft(q-Y*31.617+unit*.336,q+Y*30.121+unit*.336,.103,'bronze',10)
    b.shaft((0,-31.559,HUB),(0,31.17,HUB),1.124,'alloyDark',28)
    for j in range(11):
        y=-31.5+j*6.3
        for i in range(4):
            q=rails[i]+Y*y
            nextq=rails[(i+1)%4]+Y*y
            if j==10: q.y=nextq.y=30.44
            b.box(q,(.544,.649,.542),'ink',.073,.013)
            b.shaft(q-Y*.189,q+Y*.189,.323,'armor',10)
            b.beam(q,nextq,.263,.231,'armor',.006)
            if j<10:
                p=q+Y*(6.30 if j<9 else 5.24)
                a=nextq+Y*(6.30 if j<9 else 5.24)
                b.beam(q,a,.217,.212,'ivory' if j%4!=1 else 'orange',.007)
                b.shaft(nextq,p,.077,'titanium',8)
                center=a.lerp(q,.5)
                b.box(center,(.357,.376,.387),'ink',.051,.005)
        if j==10: continue
        h=6.3 if j!=9 else 5.24
        q=V((0,y,HUB))
        b.turn(q,Y,[(0,1.298,'ink'),(.235,1.414,'alloyDark'),(.389,1.441,'ivory'),
           (.746,1.447,'armor'),(.88,1.334,'copper' if j%3 else 'silver'),(h*.453,1.336,'seal'),
           (h*.486,1.342,'alloy'),(h*.508,1.344,'black'),(h*.551,1.342,'armor'),
           (h-.837,1.33,'silver'),(h-.38,1.339,'alloyDark'),(h-.302,1.399,'bronze'),
           (h-.088,1.384,'seal')],'ink',22)
        for s in SIDES:
            b.shaft(q+X*s*1.39+Z*.286+Y*.421,q+X*s*1.396+Z*.287+Y*(h-.183),.128,'alloy',8)
            b.box(q+X*s*1.184-Z*.524+Y*1.11,(.72,.861,1.18),'ink',.159,.018)
            b.box(q+X*s*1.515-Z*.526+Y*1.11,(.261,.732,.886),'ivory',.112,.014)
            b.box(q+X*s*1.646-Z*.48+Y*1.113,(.061,.471,.176),'amber' if j%3==2 else 'pilot',.019)
    # A ventral identification blade can be read directly from the launch vessel.
    p=V((0,10.893,5.423))
    f=frame(Y,X)
    b.box(p,(12.083,3.123,.64),'ink',.512,.041,f)
    b.box(local(p,f,0,0,.336),(11.826,2.915,.277),'bone',.45,.03,f)
    b.tag('HALCYON',local(p,f,-1.003,.203,.48),8.445,1.461,f)
    b.tag('HALCYONsub',local(p,f,-1.198,-.883,.482),7.95,.419,f)
    b.tag('wingb',local(p,f,4.201,.087,.481),2.627,2.066,f)
    ringposts(b,p+f[2]*.473,f,10.971,2.394,.071)
    for y in (5.83,10.616,15.87):
        b.box((0,y,5.725),(5.432,.455,.353),'titanium',.067,.014)
        for s in SIDES: b.beam((1.511*s,y,5.36),(2.633*s,y,5.833),.184,.293,'orange',.014)
    return b

def communications(b):
    p=V((0,12.319,13.301))
    b.box(p-Z*1.694,(2.685,17.273,1.883),'alloyDark',.596,.047)
    b.box(p-Z*.293,(2.716,14.963,2.494),'armor',.497,.044)
    b.box(p+Z*.957,(2.944,13.813,.367),'ink',.364,.036)
    b.box(p+Z*1.169,(2.683,13.38,.364),'ivory',.371,.028)
    for x in SIDES:
        f=side(x)
        q=p+X*1.491*x
        b.box(q,(13.652,2.821,.43),'black',.537,.032,f)
        b.box(q+f[2]*.207,(13.271,2.447,.314),'bone',.479,.036,f)
        b.tag('HALCYON',local(q,f,-1.158,.196,.369),9.007,1.294,f)
        b.tag('HALCYONsub',local(q,f,-1.371,-.714,.37),8.438,.418,f)
        b.tag('wingb',local(q,f,4.745,.027,.371),2.204,1.781,f)
        ringposts(b,q+f[2]*.363,f,12.113,1.978,.073)
        for y in (5.897,10.103,15.332,18.763):
            b.beam((2.662*x,y,10.559),(1.229*x,y,12.323),.239,.276,'alloy',.018)
            b.box((1.431*x,y,11.953),(.69,.288,.347),'orange',.051,.014)
    for y in (6.695,7.62,8.54,9.381):
        b.box((0,y,14.679),(2.293,.662,.296),'rib',.104,.023)
        b.box((0,y,14.828),(2.094,.537,.091),'alloy',.064,.012)
        b.box((0,y,14.876),(1.938,.276,.038),'black',.046,.009)
    for x,h in [(-.951,2.485),(.947,3.592)]:
        q=V((x,10.851,14.533))
        b.turn(q,Z,[(0,.267,'titanium'),(.161,.243,'ink'),(.263,.201,'ivory'),
             (.79,.178,'orange'),(.979,.17,'ink'),(1.166,.12,'alloy'),(h-.33,.063,'amber'),
              (h-.183,.074,'alloy'),(h,.047,'black')],'alloy',12)
        for y in SIDES:
            b.shaft(q+Y*y*.867,q+Z*1.363,.047,'titanium',8)
    q=V((-.374,15.467,14.39))
    b.turn(q,Z,[(0,1.146,'ink'),(.377,1.237,'alloy'),(.486,1.107,'orange'),(.699,1.109,'armor'),
         (.87,.789,'alloy'),(1.092,.571,'copper'),(2.083,.508,'ink')],'ink',24)
    d=V((-.581,.53,.717)).normalized()
    c=q+Z*2.574+d*.849
    hinge(b,c-d*.773,X,.697)
    b.turn(c,d,[(-.947,.573,'armor'),(-.729,.964,'alloy'),(-.573,1.127,'ink'),
       (-.298,1.746,'ivory'),(.144,2.41,'ivory'),(.637,2.931,'bone'),(.851,3.084,'orange'),
       (.962,3.116,'alloy'),(.997,3.089,'ivory'),(.933,2.957,'ivory'),(.523,2.554,'ivory'),
       (.251,2.173,'bone'),(.001,1.751,'ivory'),(-.189,1.27,'bone'),(-.336,.849,'titanium')],'ivory',40)
    u=d.cross(Z).normalized()
    v=d.cross(u)
    for j in range(12):
        a=RAD*j/12
        r=u*cos(a)+v*sin(a)
        b.shaft(c+r*.923-d*.623,c+r*2.39+d*.096,.067,'alloy',8)
        b.shaft(c+r*2.40+d*.096,c+r*3.076+d*.819,.064,'armor',8)
        if j%3==0:
            b.shaft(c+r*2.722+d*.771,c+r*.101+d*2.618,.054,'alloyDark',10)
            b.bolt(c+r*2.729+d*.766,d,.129,'orange')
    b.turn(c,d,[(2.079,.294,'seal'),(2.233,.379,'brass'),(2.462,.311,'armor'),
               (2.717,.337,'ivory'),(2.846,.248,'ink'),(3.173,.191,'alloy')],'armor',18)


def ports(b,windows,p,f,count,seed):
    # Thick metal shells and a deep inset sill give the lit cabins real relief
    # on a grazing view. Individual interior baffles interrupt the warm strip.
    w=count*1.113+.461
    b.box(p,(w,1.709,.439),'ivory',.32,.034,f)
    b.box(local(p,f,0,0,.199),(w-.194,1.48,.223),'titanium',.229,.022,f)
    b.box(local(p,f,0,0,.312),(w-.298,1.304,.136),'obscura',.187,.018,f)
    b.box(local(p,f,0,.588,.427),(w-.445,.126,.33),'ink',.047,.011,f)
    b.box(local(p,f,0,-.568,.394),(w-.553,.107,.207),'alloy',.044,.01,f)
    for i in range(count):
        u=(i+.5-count*.5)*1.113
        c=local(p,f,u,0,.411)
        b.box(c,(1.032,.943,.103),'alloyDark',.139,.013,f)
        b.box(c+f[2]*.063,(.914,.823,.078),'glass',.118,.011,f)
        j=(i*17+seed*5)%13
        if count==3:
            m=(('work',None,'bluehour') if seed==8 else ('night',None,None))[i]
        else:
            m={1:'night',2:'warm',3:'bluehour',5:'work',6:'night',7:'warm',9:'bluehour',11:'work'}.get(j)
        if m:
            windows.box(c+f[2]*.11,(.833,.708,.046),m,.09,.008,f)
            if j in (1,4,6,10):
                b.box(local(c,f,(.142 if j%2 else -.2),-.186,.141),(.171,.292,.03),
                      'ink',.032,.007,f)
            if j in (3,7,12):
                b.box(local(c,f,0,.153,.136),(.789,.136,.033),'rib',.016,.005,f)
        b.box(local(c,f,0,-.157,.143),(.931,.035,.053),'black',.014,.004,f)
        if i%2:
            b.box(local(c,f,.265,.005,.143),(.046,.721,.049),'black',.01,.003,f)
        b.bolt(local(p,f,u,.718,.294),f[2],.04,'alloyDark')
    for x in SIDES:
        b.box(local(p,f,x*(w*.5-.276),0,.374),(.113,.799,.128),'orange',.026,.009,f)

def capsule(b,windows,s):
    x=5.574*s
    nose=42. if s<0 else 36.971
    tail=16.168 if s<0 else 11.911
    p=V((x,0,HUB))
    r=3.184
    # Stepped dust shields and exposed orange circumferential expansion joints.
    b.turn(p,Y,[(tail,1.003,'alloyDark'),(tail+.106,1.252,'silver'),(tail+.353,1.953,'silver'),
        (tail+.894,2.614,'silver'),(tail+1.463,2.992,'copper'),(tail+2.051,3.103,'ink'),
        (tail+2.593,r,'ivory'),(tail+5.318,r,'black'),(tail+5.612,r-.087,'armor'),
        (nose-6.811,r-.082,'orange'),(nose-6.533,r,'ivory'),(nose-3.716,r,'ivory'),
        (nose-2.917,3.052,'armor'),(nose-2.712,2.991,'ink'),(nose-2.574,2.913,'bone'),
        (nose-1.711,2.748,'ivory'),(nose-.973,2.432,'bone'),(nose-.573,2.127,'ink'),
        (nose-.531,1.967,'titanium')],'ink',40)
    for index,y in enumerate((tail+2.235,tail+5.48,nose-12.531,nose-6.74,nose-3.313)):
        q=p+Y*y
        annulus(b,q,Y,3.272,.23,.376,'ink',36)
        annulus(b,q,Y,3.313,.143,.184,'orange' if index in (1,3) else 'titanium',36)
        for j in range(8):
            t=RAD*j/8+pi/8
            d=V((cos(t),0,sin(t)))
            f=frame(Y,d.cross(Y))
            c=q+d*3.263
            b.box(c,(.569,.383,.216),'mist',.074,.013,f)
            b.bolt(c+d*.117,d,.077,'ink')
    for z in SIDES:
        d=Z*z
        f=frame(Y,-X*z)
        q=p+Y*((tail+nose)*.5-.161)+d*3.051
        b.box(q,(nose-tail-5.843,2.239,.623),'alloyDark',.433,.04,f)
        for j in range(5):
            qy=tail+4.733+3.572*j
            q=p+Y*qy+d*3.39
            b.box(q,(3.391,2.126,.381),'ivory',.286,.029,f)
            b.box(q+d*.184,(3.153,1.889,.149),'bone',.224,.016,f)
            ringposts(b,q+d*.258,f,2.716,1.532,.056)
            if (j+s)%3==0: vent(b,q+d*.283,f,2.453,1.539,6)
            else:
                b.box(q+d*.267,(2.424,.268,.021),'orange' if j==0 else 'mist',.046,.004,f)
    q=p+Y*(tail+8.765)+X*s*3.052
    f=side(s)
    ports(b,windows,q,f,5,5+s)
    q=p+Y*(nose-9.526)+X*s*3.051
    ports(b,windows,q,f,4,7+s)
    for y in [tail+3.944,nose-4.844]:
        q=p+Y*y+X*s*3.171
        b.box(q,(2.157,2.328,.381),'bone',.312,.032,f)
        b.tag('wingb',q+f[2]*.197,1.791,1.366,f)
        b.tag('deck',local(q,f,0,-.871,.199),1.295,.255,f)
        ringposts(b,q+f[2]*.188,f,1.864,1.768,.046)
    for z in SIDES:
        d=V((s*.814,0,z*.581)).normalized()
        f=frame(Y,d.cross(Y))
        for j in range(3):
            y=tail+5.892+j*6.343
            c=p+Y*y+d*3.038
            b.box(c,(5.899,1.521,.383),'ivory',.27,.024,f)
            b.box(c+d*.189,(5.412,1.22,.102),'bone',.219,.012,f)
            b.box(c+d*.235,(4.83,.671,.067),'armor' if j==2 else 'mist',.097,.008,f)
            for k in SIDES: b.bolt(c+d*.249+Y*2.376*k,d,.069,'alloyDark')
        c=p+d*3.343
        b.pipe([c+Y*(tail+.911)-d*.661,c+Y*(tail+1.873),c+Y*(nose-3.11),
                c+Y*(nose-2.122)-d*.704],.099,'alloy',.512,10)
        for j in range(5):
            b.box(c+Y*(tail+3.208+j*4.51),( .312,.391,.324),'ink',.051,.008,f)
    # A full pressure bulkhead with an offset row of navigation windows.
    c=p+Y*nose
    b.turn(c,Y,[(-.687,1.749,'alloy'),(-.462,1.902,'black'),(-.264,1.768,'titanium'),
        (-.227,1.652,'orange'),(-.172,1.649,'armor'),(-.171,1.524,'ivory'),
        (-.048,1.469,'bone'),(0,1.393,'ivory'),(0,1.278,'ink'),(-.213,1.226,'obscura')],'ink',36)
    ringbolt(b,c-Y*.03,Y,1.366,16,.055,'alloyDark',pi/16)
    b.turn(c,Y,[(-.254,1.174,'black'),(-.149,1.126,'armor'),(-.134,1.056,'ivory'),
          (-.098,.968,'bone'),(-.091,.888,'alloy'),(-.124,.837,'obscura')],'ink',32)
    if s<0:
        b.turn(c,Y,[(-.168,.872,'ink'),(-.086,.797,'bronze'),(-.053,.756,'alloyDark'),
             (-.048,.707,'seal'),(-.091,.652,'glass'),(-.107,.452,'glass')],'glass',32)
        b.beam(c+X*.634-Y*.061,c-X*.634-Y*.061,.122,.039,'alloyDark',.009,Y)
        b.beam(c+Z*.631-Y*.061,c-Z*.631-Y*.061,.104,.039,'alloyDark',.009,Y)
        for u in SIDES:
            for v in SIDES:
                q=c+X*.29*u+Z*.27*v-Y*.089
                if u!=v: windows.box(q,(.315,.269,.027),'warm' if u==1 else 'night',.074,.007,FRONT)
    else:
        b.box(c-Y*.136,(1.76,1.321,.126),'ink',.231,.018,FRONT)
        b.box(c-Y*.084,(1.646,1.209,.063),'ivory',.209,.009,FRONT)
        b.tag('wingb',c-Y*.046,1.116,.866,FRONT)
        ringposts(b,c-Y*.055,FRONT,1.314,.923,.046)
    for d in (X,-X,-Z):
        t=frame(Y.cross(d),d)
        b.box(c+d*1.063-Y*.094,(.511,.195,.117),'ink',.053,.009,t)
        b.box(c+d*1.061-Y*.032,(.389,.101,.034),'orange',.018,.004,t)
    q=p+Y*(nose-.679)+Z*2.117
    b.box(q-Y*.403,(3.827,1.824,.611),'ink',.435,.028,FRONT)
    b.box(q-Y*.683,(3.157,1.746,.873),'ivory',.35,.026,FRONT)
    ports(b,windows,q,FRONT,3,9+s)
    for xside in SIDES:
        q=p+X*xside*1.841+Y*(nose-.461)-Z*.876
        b.box(q,(.519,.838,.408),'ink',.101,.017,FRONT)
        b.turn(q,Y,[(.151,.217,'titanium'),(.241,.232,'seal'),(.282,.164,'glass')],'glass',14)
        beacon(b,q-Z*.281+Y*.218,FRONT,'sky' if xside<0 else 'amber',.38,.14)
    # Two load-bearing tunnels with exposed clamp trusses are visible between hulls.
    for y in (tail+3.82,tail+11.346):
        h=V((s*1.099,y,HUB))
        b.turn(h,X*s,[(0,1.229,'ink'),(.83,1.271,'alloy'),(.937,1.339,'orange'),
                (1.117,1.321,'black'),(1.668,1.319,'silver'),(2.656,1.341,'alloyDark')],'ink',22)
        for z in SIDES:
            b.beam((2.622*s,y-1.187,HUB+z*2.38),(4.769*s,y+1.186,HUB+z*3.126),.351,.278,'alloy',.014)
            b.beam((2.636*s,y+1.187,HUB+z*2.38),(4.823*s,y-1.187,HUB+z*3.126),.227,.209,'ivory',.014)

def sight_gallery(b):
    glass,p,f=eye('SightGallery','Habitat')
    n=f[2]
    # The camera sits in a hooded observation port. Its frame is real geometry.
    q=p-n*.816
    b.box(q,(2.971,2.019,1.194),'ivory',.311,.039,f)
    b.box(q+n*.526,(2.789,1.841,.303),'titanium',.214,.024,f)
    b.box(q+n*.653,(2.533,1.671,.164),'obscura',.239,.019,f)
    glass.bezel(p+n*.381,2.522,1.59,.979,.34,.231,'ink',f,.017)
    glass.bezel(p+n*.809,2.671,1.702,.226,.398,.279,'ivory',f,.023)
    glass.bezel(p+n*.881,2.002,1.041,.13,.144,.165,'alloyDark',f,.012)
    glass.bezel(p+n*.925,1.798,.874,.107,.079,.141,'seal',f,.008)
    glass.bezel(p+n*.97,1.683,.743,.066,.06,.097,'bronze',f,.006)
    ringposts(glass,p+n*.928,f,2.234,1.323,.048)
    for x in SIDES:
        a=local(q,f,x*1.109,.649,.037)
        b.beam(a,(a.x,a.y,5.418),.36,.431,'armor',.016)
    b.box((-6.573,19.147,4.973),(2.769,2.298,1.159),'silver',.292,.027)
    b.box((-6.573,19.147,5.551),(2.919,2.431,.296),'alloyDark',.237,.019)
    for i in SIDES:
        beacon(b,local(q,f,i*.99,-.044,.717),f,'warm',.486,.155)

def habitat():
    b=Body('Habitat',(0,21.31,HUB),'Habitat')
    windows=Body('CabinLights',(0,23.77,HUB),'Habitat','Warm pressure-cabin lights. Leave on during rendezvous.')
    for s in SIDES: capsule(b,windows,s)
    sight_gallery(b)


def exhaust(b,hot,p,r,name):
    bell=socket(name,p,-Y,'exhaust','Propulsion')
    shape=[(1.782,.268,'obscura'),(1.432,.245,'seal'),(1.014,.392,'black'),(.657,.643,'obscura'),
        (.309,.826,'obscura'),(.021,.949,'seal'),(0,.961,'ink'),(0,.986,'alloy'),
        (.028,1.,'titanium'),(.06,.997,'ink'),(.066,.969,'alloyDark'),(.246,.897,'alloyDark'),
        (.543,.758,'alloyDark'),(.864,.553,'rib'),(1.146,.352,'rib'),(1.388,.294,'ink'),
        (1.614,.287,'bronze'),(1.827,.323,'armor')]
    bell.turn(p,Y,[(a*r,z*r,c) for a,z,c in shape],'alloyDark',40)
    for h,radial in [(.191,.944),(.416,.844),(.661,.708),(.826,.594),(1.082,.401),(1.254,.332)]:
        annulus(b,p+Y*(h*r),Y,(radial+.024)*r,.037*r,.042*r,'bronze' if h>.8 else 'armor',32)
    for j in range(12):
        t=RAD*j/12
        d=V((cos(t),0,sin(t)))
        b.pipe([p+(d*.959+Y*.083)*r,p+(d*.866+Y*.338)*r,p+(d*.687+Y*.692)*r,
           p+(d*.342+Y*1.197)*r,p+(d*.278+Y*1.45)*r],.013*r,'alloyDark',.12*r,7)
    b.turn(p,Y,[(1.277*r,.361*r,'bronze'),(1.439*r,.407*r,'seal'),
       (1.551*r,.369*r,'titanium'),(1.609*r,.421*r,'silver'),(1.824*r,.457*r,'alloyDark'),
       (1.91*r,.679*r,'black'),(2.013*r,.726*r,'copper'),(2.436*r,.744*r,'alloyDark')],'titanium',28)
    hot.shaft(p+Y*(1.172*r),p+Y*(1.383*r),.269*r,'hot',24)
    hot.turn(p,Y,[(.824*r,.534*r,'chamber'),(.947*r,.435*r,'chamber'),
           (1.122*r,.318*r,'hot'),(1.178*r,.264*r,'hot')],'hot',32,True,False)
    for j in range(6):
        t=RAD*j/6
        d=V((cos(t),0,sin(t)))
        rail(b,p+(Y*1.456+d*.362)*r,p+(Y*2.211+d*.851)*r,.052*r,'alloy','bronze')

def fuel_store(b,s):
    x=s*5.624
    q=V((x,0,HUB))
    # Axial cryogen banks, in contrasting mantle treatments. These are larger
    # service vessels than the two reagent tanks on Harrier's crossing frame.
    b.turn(q,Y,[(-34.829,1.236,'ink'),(-34.383,1.629,'orange'),(-34.167,1.756,'alloy'),
      (-34.012,1.92,'copper'),(-33.734,2.247,'copper'),(-33.323,2.667,'copper'),
      (-32.579,2.901,'ink'),(-32.372,2.927,'ivory'),(-29.728,2.943,'silver'),
      (-24.148,2.952,'copper'),(-17.472,2.952,'silver' if s<0 else 'copper'),
      (-12.018,2.93,'ink'),(-11.883,2.888,'ivory'),(-10.861,2.844,'copper'),
      (-10.339,2.813,'copper'),(-9.759,2.588,'copper'),(-9.228,2.213,'copper'),
      (-8.859,1.686,'copper'),(-8.597,1.086,'titanium'),(-8.538,.668,'ink')],'ink',38)
    for i,y in enumerate((-32.499,-29.573,-24.225,-17.484,-12.011,-10.994)):
        p=q+Y*y
        annulus(b,p,Y,3.041,.179,.474,'armor',32)
        annulus(b,p,Y,3.103,.094,.219,'orange' if i in (0,2,5) else 'ink',32)
        for j in range(6):
            t=RAD*j/6+.219
            d=V((cos(t),0,sin(t)))
            f=frame(Y,d.cross(Y))
            n=p+d*3.034
            b.box(n,(.791,.652,.182),'ivory',.124,.018,f)
            b.bolt(n+d*.089,d,.093,'alloyDark')
    for j in range(8):
        a=RAD*j/8+.207
        d=V((cos(a),0,sin(a)))
        p=q+d*3.103
        b.shaft(p-Y*32.906,p-Y*10.517,.092,'alloy',10)
        f=frame(Y,d.cross(Y))
        for y in (-29.564,-17.484,-10.919):
            b.box(p+Y*y,(.421,.332,.279),'ink',.078,.011,f)
    for u in SIDES:
        d=V((s*.637,0,u*.771)).normalized()
        f=frame(Y,d.cross(Y))
        p=q+d*2.939
        for j in range(3):
            c=p-Y*(26.927-j*5.952)
            b.box(c,(5.105,2.018,.453),'ink',.214,.021,f)
            b.box(c+d*.196,(4.914,1.876,.183),'ivory',.199,.023,f)
            b.box(c+d*.274,(4.546,1.579,.094),'bone',.145,.012,f)
            ringposts(b,c+d*.323,f,4.13,1.172,.057)
            if j==1: b.tag('bands',c+d*.33,3.75,.398,f)
            else:
                b.box(c+d*.327,(3.816,.183,.052),'mist',.049,.005,f)
    f=side(s)
    p=q-Y*20.784+X*(2.947*s)
    b.box(p,(5.652,2.449,.393),'ink',.426,.03,f)
    b.box(p+f[2]*.206,(5.296,2.211,.216),'ivory',.364,.021,f)
    b.tag('HALCYON',local(p,f,-.469,.192,.317),3.402,.67,f)
    b.tag('HALCYONsub',local(p,f,-.497,-.385,.319),3.226,.186,f)
    b.tag('wingb',local(p,f,1.784,.027,.321),1.316,1.027,f)
    ringposts(b,p+f[2]*.296,f,4.863,1.73,.057)
    for y in (-29.521,-24.248,-17.471,-11.871):
        for z in SIDES:
            end=V((4.991*s,y,HUB+z*3.107))
            top=V((2.544*s,y,HUB+z*2.358))
            b.beam(top,end,.379,.449,'armor',.017)
            b.box(end,(.734,.884,.493),'ink',.088,.019)
            b.box(top,(.864,.679,.691),'orange',.127,.029)
            b.beam(top+Y*1.889,end,.158,.223,'ivory',.009)
    q=V((x,-8.481,HUB))
    b.turn(q,Y,[(-.189,.831,'alloyDark'),(.463,.767,'titanium'),(.638,.593,'ink'),
        (.714,.539,'brass'),(.893,.388,'alloy')],'armor',20)
    b.pipe([q,q+Y*1.547,q+Y*2.37-X*s*.714,(s*2.477,-5.67,HUB),
           (s*1.184,-4.998,HUB)],.231,'alloy',.679,14)
    b.pipe([q-Z*.359,q+Y*1.628-Z*.429,q+Y*1.961-X*s*.818-Z*1.194,
              (s*2.172,-6.327,HUB-1.289)],.137,'bronze',.466,12)

def propulsion():
    coating=mat('chamber','e75a20',.24,.379,strength=.79)
    coating.name='LF_Orbit_chamber'
    b=Body('ThrustFrame',(0,-31.63,HUB),'Propulsion')
    hot=Body('CruiseHot',(0,-37.145,HUB),'Propulsion','Only during the departure burn.')
    for s in SIDES:
        fuel_store(b,s)
        c=V((s*5.155,-42.,HUB))
        exhaust(b,hot,c,3.057,'EngineLeft' if s<0 else 'EngineRight')
        q=V((s*5.166,-34.887,HUB))
        b.turn(q,Y,[(-.623,2.093,'alloyDark'),(-.45,2.692,'armor'),(-.164,2.873,'silver'),
               (.392,2.889,'titanium'),(.548,2.771,'ink'),(.756,2.119,'alloy')],'ink',24)
        for z in SIDES:
            c=V((s*2.38,-33.839,HUB+z*2.162))
            b.beam(c,(s*6.669,-34.926,HUB+z*2.351),.611,.458,'ivory',.027)
            b.beam(c,(s*.684,-35.183,HUB+z*1.671),.492,.423,'titanium',.019)
            b.beam(c,(s*2.64,-30.66,HUB+z*2.26),.591,.481,'alloyDark',.023)
            b.box(c,(1.088,.957,.873),'orange',.188,.024)
            b.pipe([c,c-X*s*.384-Y*.227,(s*.763,-33.55,HUB+z*1.049),
                  (s*.694,-32.55,HUB+z*.817)],.138,'bronze',.267,10)
    exhaust(b,hot,V((0,-40.021,HUB)),1.703,'EngineTrim')
    b.turn(V((0,0,HUB)),Y,[(-36.852,1.271,'ink'),(-36.215,1.74,'armor'),(-35.829,1.821,'bronze'),
      (-35.227,1.863,'silver'),(-33.684,2.279,'ink'),(-32.714,2.362,'ivory'),(-31.226,2.208,'armor')],'ink',24)
    for s in SIDES:
        q=V((s*3.433,-24.112,12.38))
        b.turn(q,Y,[(-4.926,.318,'silver'),(-4.629,.802,'silver'),(-4.208,1.098,'armor'),
             (-3.967,1.192,'ivory'),(5.47,1.192,'ink'),(5.769,1.157,'copper'),
             (6.273,.996,'copper'),(6.617,.691,'alloy'),(6.786,.292,'titanium')],'ink',23)
        for y in (-3.261,4.608):
            annulus(b,q+Y*y,Y,1.298,.16,.377,'titanium',24)
            b.beam(q+Y*y-Z*1.131,(s*2.621,q.y+y,HUB+2.381),.471,.237,'orange',.012)
        b.pipe([q+Y*6.539,q+Y*7.617,(s*2.556,-15.626,11.272),(s*2.556,-15.62,10.738)],
             .161,'alloy',.372,10)
    return b


def plane_axes(outward,forward,s):
    axis=outward.normalized()
    u=axis*s
    normal=u.cross(forward).normalized()
    return axis,(u,normal.cross(u),normal)

def ribbons(b):
    # Short, down-swept ceramic thermal fins with serrated black return faces.
    for s in SIDES:
        p=V((7.273*s,-19.117,6.331))
        d,f=plane_axes(V((s,-.212,-.142)),Y+Z*.241,s)
        u,v,n=f
        end=p+d*20.792
        rail(b,p-d*2.156,end,.212,'ink','orange',14)
        for k in SIDES:
            c=p+v*5.738*k
            e=c+d*20.347
            b.shaft(c,e,.091,'alloy',10)
            rail(b,p-d*.162,c+d*.479,.161,'armor','ink')
            b.beam(c-d*.231,(2.643*s,c.y,5.831),.261,.307,'alloy',.017)
            for i in range(4):
                q=p+d*(3.141+i*4.898)+v*3.064*k
                b.box(q,(4.743,5.261,.276),'ink',.257,.017,f)
                b.box(q+n*.117,(4.622,5.172,.151),'ivory',.214,.017,f)
                b.box(q+n*.208,(4.393,4.921,.081),'bone',.194,.009,f)
                for j in range(8):
                    x=(j-3.5)*.531
                    b.box(local(q,f,x,0,.256),(.047,4.741,.037),'alloy',.008,0,f)
                    b.box(local(q,f,x,0,-.169),(.371,4.817,.126),'rib',.047,.005,f)
                for y in SIDES:
                    b.box(local(q,f,0,2.439*y,-.158),(4.446,.112,.161),'bronze',.024,.006,f)
                    b.box(local(q,f,0,2.51*y,.216),(4.318,.171,.076),'alloy',.031,.004,f)
                    b.box(local(q,f,1.623,2.463*y,.259),(.766,.127,.034),'orange',.023,.004,f)
                for x in SIDES:
                    b.box(local(q,f,2.316*x,0,-.019),(.123,5.953,.317),'titanium',.045,.009,f)
                    b.box(local(q,f,2.317*x,2.697*k,-.041),(.327,.259,.344),'orange',.05,.008,f)
        b.pipe([(s*6.73,-25.337,5.366),p+v*(-4.679)+d*.317,
           p+d*.307,end-d*.382,end-d*.176+v*.522],.142,'bronze',.486,10)
        b.box(end,(.546,.917,.712),'armor',.116,.018,f)
        beacon(b,end+d*.294,frame(v*s,n),'amber',.661,.241)

def wafer(b,p,f,w,h):
    LABELS['silicon']=[0.,0.,1.,1.]
    b.tag('silicon',p,w,h,f)
    b.target().colors[-1]='wafer'

def wings():
    # Cambered photovoltaic wings. The array pivots are locked at acquisition.
    for s in SIDES:
        p=V((s*5.231,2.262,12.027))
        b=Body('Wing'+('Left' if s<0 else 'Right'),p,'Photovoltaics')
        d,f=plane_axes(V((s,-.188,.117)),Y-Z*.456,s)
        u,v,n=f
        rear=frame(-u,v)
        q=V((s*2.391,2.243,HUB+2.312))
        b.turn(q,X*s,[(-.127,.913,'ink'),(.793,.942,'alloy'),(.856,1.037,'ivory'),
            (1.296,1.031,'orange'),(1.581,1.029,'rib'),(1.704,.867,'titanium')],'ink',24)
        b.box(p-X*s*.603-Z*.706,(1.853,1.898,2.639),'ivory',.441,.046)
        b.box(p-X*s*.569-Z*.678,(1.94,1.869,2.261),'ink',.341,.028)
        b.turn(p,d,[(-1.129,.517,'ink'),(-.509,.811,'alloy'),(-.274,.899,'bronze'),
            (-.127,.917,'titanium'),(.046,.774,'armor'),(.283,.707,'black'),(.507,.522,'alloy')],'ink',24)
        for z in SIDES:
            rail(b,(s*2.492,z*3.54,HUB+2.296),p-Z*.592,.157,'alloyDark')
        end=p+d*31.689
        rail(b,p,end,.278,'titanium','orange',16)
        for j in SIDES:
            q=p+v*7.613*j+d*1.068
            e=q+d*30.517
            b.shaft(q,e,.082,'alloy',10)
            rail(b,p+d*.732,q,.103,'ink','orange')
            b.beam(p+d*.873,q+d*4.84,.104,.151,'ink',.008)
            for k in range(6):
                c=p+d*(3.636+k*5.116)+v*3.981*j
                b.box(c,(4.941,7.047,.181),'armor',.174,.018,f)
                b.box(c+n*.092,(4.817,6.931,.076),'black',.119,.007,f)
                b.box(c-n*.086,(4.81,6.932,.077),'black',.119,.007,f)
                for x in SIDES:
                    wafer(b,local(c,f,x*1.161,0,.137),f,2.249,6.789)
                    wafer(b,local(c,f,x*1.161,0,-.132),rear,2.239,6.776)
                b.box(c,(.103,7.056,.347),'alloyDark',.03,.005,f)
                b.box(c+n*.19,(.05,6.762,.077),'bronze',.019,.004,f)
                for y in SIDES:
                    b.box(local(c,f,0,y*3.452,0),(4.988,.114,.355),'alloy',.017,.004,f)
                    b.box(local(c,f,0,y*3.369,.141),(4.721,.039,.047),'brass',.008,0,f)
                    b.box(local(c,f,0,y*3.351,-.127),(4.548,.054,.059),'brass',.014,0,f)
                    b.box(local(c,f,0,y*3.609,0),(.736,.371,.421),'ink',.06,.009,f)
                    b.box(local(c,f,0,y*3.653,.203),(.543,.253,.091),'ivory',.048,.009,f)
                b.box(local(c,f,2.477*s,0,0),(.127,7.693,.349),'titanium',.023,.005,f)
                b.box(local(c,f,2.477*s,3.627*j,0),(.343,.293,.439),'orange',.032,.009,f)
                b.beam(local(c,f,-2.36,-3.253,-.221),local(c,f,2.39,3.221,-.221),.084,.093,'ink',.004,n)
                b.beam(local(c,f,-2.36,3.25,-.221),local(c,f,2.39,-3.232,-.221),.084,.093,'ink',.004,n)
        b.box(end,(.629,1.169,.927),'ink',.124,.024,f)
        b.box(end+d*.227,(.273,.937,.769),'orange',.086,.016,f)
        beacon(b,end+d*.374,frame(v*s,n),'sky' if s==1 else 'amber',.752,.247)


def build():
    harbour()
    communications(spine())
    habitat()
    ribbons(propulsion())
    wings()
