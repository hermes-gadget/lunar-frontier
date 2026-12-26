"""Iris foundation, paired low radiators and telescoping azimuth collar."""
from concentrator import *

BORE=.452
HUB=.845
PLATE=3.526


def drive(b):
    # One seamless circular lift tube turns in the bronze power bearing.
    b.turn((0.,0.,0.),Z,[(2.625,.411,'seal'),(2.682,.428,'titanium'),
        (2.749,.423,'alloy'),(3.638,.423,'titanium'),(3.731,.401,'chrome'),
        (3.803,.344,'alloy')],'titanium',40)
    # A setback neck stays aft of the lowest two mirror ribs. Its lower
    # end retracts into the concentric sleeve, flush with the travelling ring.
    b.box(-Y*.143+Z*4.485,(.595,.424,1.547),'titanium',.122,.019)
    b.box(-Y*.154+Z*4.494,(.532,.465,1.493),'ink',.111,.014)
    for s in SIDES:
        p=X*.263*s-Y*.169
        b.turn(p,Z,[(3.709,.066,'ink'),(3.892,.074,'chrome'),(4.93,.074,'armor'),
              (4.974,.089,'orange'),(5.026,.089,'ink'),(5.305,.068,'armor')],'armor',14)
        b.box((s*.141,.079,4.489),(.088,.043,1.367),'alloy',.021,.008)
    b.box((0.,-.366,4.513),(.214,.041,1.411),'alloy',.018,.007)
    b.turn(-Y*.565,Z,[(5.251,.517,'orange'),(5.286,.573,'orange'),(5.335,.584,'ink'),
        (5.358,.568,'seal'),(5.372,.622,'mist'),(5.431,.638,'alloy'),
        (5.47,.638,'ivory'),(5.522,.574,'ink'),(5.545,.521,'armor')],'ink',40)
    for i in range(12):
        a=TAU*i/12
        u=X*cos(a)+Y*sin(a)
        t=X*(-sin(a))+Y*cos(a)
        b.box(u*.419+Z*3.182,(.043,.919,.012),'titanium',.008,.002,frame(t,Z))
        b.bolt(u*.587-Y*.565+Z*5.496,Z,.029,'alloy')
    b.box(-Y*.331+Z*5.602,(1.734,.818,.244),'armor',.132,.023)
    b.box(-Y*.331+Z*5.686,(1.727,.777,.124),'alloy',.101,.014)
    b.box(-Y*.432+Z*5.804,(1.355,.476,.198),'ink',.054,.011)
    b.box(-Y*.666+Z*5.8,(1.063,.122,.027),'seal',.023,.005,INSIDE)
    b.tag('axis',-Y*.684+Z*5.803,.879,.082,INSIDE)
    for s in SIDES:
        q=PIVOT+X*s*.797
        f=side(s)
        shape=[(-.536,-1.213),(.043,-1.213),(.073,-.365),(.162,.03),
               (.038,.175),(-.144,.159),(-.552,-.455),(-.629,-.971)]
        b.prism(q,shape,.272,'ivory',frame(Y,Z),.024)
        # Recessed gearbox on the outer cheek.
        b.prism(q+s*X*.139,[(-.422,-1.11),(-.013,-1.11),(.023,-.487),(-.208,-.281),
                             (-.463,-.542),(-.516,-.976)],.062,'anthracite',frame(Y,Z),.013)
        for j in range(5):
            b.box(q+X*s*.176-Y*(.203+.019*j)-Z*(.568+.103*j),(.322,.054,.039),
                  'alloy' if j==0 else 'titanium',.012,.002,f)
        b.turn(PIVOT,X*s,[(.565,.196,'brass'),(.602,.207,'ink'),(.643,.231,'armor'),
            (.789,.238,'ivory'),(.888,.236,'orange'),(.94,.223,'seal'),
            (.961,.189,'ink'),(.991,.171,'alloy'),(1.011,.113,'chrome'),
            (1.023,.097,'cold')],'cold',24)
        for i in range(8):
            u=f[0]*cos(i*pi/4)+Z*sin(i*pi/4)
            b.bolt(PIVOT+s*X*.944+u*.199,s*X,.015,'titanium')
        for k in SIDES:
            u=X*s
            v=Y*.073*k
            # Flexible loops stay behind the brow of the dish at all angles.
            path=[PIVOT+u*(.779+.063*k)-Y*.169-Z*.049,
                PIVOT+u*(.779+.063*k)-Y*.37-Z*.064,
                PIVOT+u*1.046-Y*.517-Z*.127+v,
                PIVOT+u*1.037-Y*.863-Z*.595+v,
                PIVOT+u*.708-Y*.853-Z*.777+v,
                PIVOT+u*.414-Y*.461-Z*.762+v,
                PIVOT+u*.414-Y*.461-Z*1.004+v]
            b.pipe(path,.031,'orange' if k==-1 else 'black',.174,11)
            for end,axis in [(path[-1],Z),(path[0],-Y)]:
                b.turn(end,axis,[(.004,.058,'ink'),(.037,.057,'alloy'),(.069,.049,'brass'),
                    (.087,.048,'alloy'),(.096,.036,'seal')],'seal',10,False)
        b.beam(q-Y*.232-Z*.401,q-Y*.21-Z*1.132,.079,.084,'ink',.007,up=X)
        b.bolt(q+X*s*.19-Y*.377-Z*.969,s*X,.026,'chrome',True)
    # Sight line on the front of the turntable.
    b.tag('travel',Y*.081+Z*5.581,.618,.148,FRONT)


def column(b):
    # Real clearance inside the stationary guide all the way to the shoe.
    b.turn((0.,0.,0.),Z,[(HUB,BORE,'ink'),(HUB,.911,'armor'),(.989,.854,'titanium'),
        (1.018,.791,'orange'),(1.118,.778,'seal'),(1.178,.705,'alloy'),
        (1.383,.61,'copper'),(2.876,.61,'armor'),(2.967,.65,'ivory'),
        (3.166,.652,'ink'),(3.182,.664,'orange'),(3.285,.664,'mist'),(3.31,.604,'ink'),
        (3.341,.594,'armor'),(3.413,.606,'alloy'),(3.481,.594,'brass'),
        (3.51,.546,'seal'),(PLATE,BORE,'titanium'),(HUB,BORE)],'titanium',48,False,False)
    for i in range(12):
        a=TAU*i/12
        u=X*sin(a)+Y*cos(a)
        t=Z.cross(u)
        f=frame(t,Z)
        p=u*.653+Z*2.039
        b.box(p,(.226,1.885,.096),'armor',.072,.013,f)
        b.box(p+u*.053,(.183,1.767,.073),'ivory' if i%3 else 'orange',.045,.011,f)
        for s in SIDES:
            b.bolt(p+u*.096+Z*.798*s,u,.031,'ink',True)
        if i%3==0:
            p=u*.742+Z*2.236
            b.box(p,(.652,.684,.092),'ink',.066,.012,f)
            b.box(p+u*.055,(.604,.641,.037),'ivory',.058,.007,f)
            if i%6==0:
                b.tag('code',p+u*.076+Z*.054,.488,.204,f)
                b.tag('system',p+u*.076-Z*.155,.496,.057,f)
            else:
                b.tag('wing',p+u*.076+Z*.036,.398,.312,f)
                b.tag('name',p+u*.076-Z*.21,.317,.087,f)
    for i in range(24):
        u=X*sin(i*pi/12)+Y*cos(i*pi/12)
        b.bolt(u*.613+Z*3.303,Z,.022,'alloy')
    b.turn((0.,0.,0.),Z,[(.074,1.008,'ink'),(.244,1.023,'armor'),(.295,1.13,'titanium'),
        (.504,1.103,'anthracite'),(.572,.993,'ivory'),(.704,.965,'orange'),
        (.725,.941,'seal'),(.805,.926,'alloy'),(HUB,.82,'black')],'black',32,False)
    for i in range(8):
        a=i*pi/4.
        u=X*sin(a)+Y*cos(a)
        b.box(u*1.064+Z*.442,(.291,.181,.16),'alloy',.043,.011,frame(Z.cross(u),Z))
        b.bolt(u*1.155+Z*.442,u,.063,'titanium',True)


def foot(b,p,r,top):
    PADS.append(godot(p))
    b.turn(p,Z,[(0.,r*.835,'seal'),(.032,r,'armor'),(.072,r,'alloy'),
        (.104,r*.908,'ink'),(.113,r*.71,'armor'),(.145,r*.54,'brass'),(.175,r*.464,'alloy'),
        (top-.078,r*.421,'titanium'),(top-.057,r*.574,'orange'),(top,r*.578,'ink'),
        (top+.074,r*.539,'alloy')],'titanium',16,False)
    for i in range(4):
        u=X*cos(i*pi/2)+Y*sin(i*pi/2)
        b.bolt(p+u*r*.781+Z*.106,Z,.056*r,'alloy')


def brace(b,s,t):
    p=V((s*1.746,t*1.722,0.))
    foot(b,p,.433,.467)
    u=p.normalized()
    f=frame(Z.cross(u),u)
    b.box(p+Z*.552,(.683,.72,.279),'ink',.084,.024,f)
    b.box(p+Z*.682,(.716,.748,.108),'ivory',.11,.019,f)
    ringposts(b,p+Z*.739,f,.484,.522,.026,True)
    b.beam(Z*.447+u*.925,Z*.52+u*2.248,.569,.236,'armor',.023)
    b.beam(Z*.585+u*.963,Z*.665+u*2.331,.439,.099,'ivory',.014)
    b.beam(Z*.549+u*1.698,Z*.601+u*2.361,.58,.087,'orange',.013)
    b.turn(p+Z*.748,Z,[(0.,.211,'alloy'),(.066,.211,'ink'),(.112,.179,'black')],'ink',12)
    strut(b,Z*1.424+u*.679,p+Z*.788,.136)
    for k in SIDES:
        a=p+Z*.706+f[0]*.241*k
        b.box(a,(.087,.366,.172),'armor',.028,.006,f)
        b.bolt(a+Z*.086,Z,.034,'chrome')


def radiator(b,s):
    # Two inclined banks aim into cold space. Saw-cut backing, edge stripes
    # and staggered tube exits remain identifiable from astronaut height.
    a=V((s*3.32,-.404,.988))
    f=frame(Y*s,V((-s*.43,0.,.902)))
    u,v,n=f
    b.box(a,(3.934,1.6,.151),'anthracite',.121,.021,f)
    b.bezel(a+n*.082,3.947,1.628,.177,.084,.121,'ivory',f,.017)
    b.bezel(a-n*.072,3.957,1.634,.117,.109,.119,'titanium',f,.015)
    for j in range(8):
        q=a+u*((j-3.5)*.465)+n*.129
        b.box(q,(.439,1.431,.069),'cold',.033,.006,f)
        b.box(q-n*.233,(.43,1.429,.038),'armor' if j in (3,4) else 'ink',.047,.004,f)
        for i in range(5):
            t=q+u*.08*(i-2)+n*.031
            b.box(t,(.039,1.355,.024),'ink',.012,0.,f)
        for edge in SIDES:
            b.box(q+v*.652*edge+n*.032,(.358,.055,.043),'ribs',.01,.003,f)
            b.shaft(q+u*.203*edge-n*.284-v*.532,
                    q+u*.203*edge-n*.284+v*.539,.035,'titanium',10)
        if j in (0,7):
            b.box(q+n*.067+v*.476,(.322,.129,.025),'seal',.013,.003,f)
            b.tag('heat',q+n*.082+v*.476,.298,.077,f)
    for t in SIDES:
        footpos=V((s*3.64,-.404+t*1.43,0.))
        foot(b,footpos,.292,.313)
        b.box(footpos+Z*.372,(.394,.451,.136),'mist',.054,.009)
        b.beam(footpos+Z*.357, V((s*1.527,t*1.49,.493)),
               .292,.186,'ink',.016)
        b.beam(a+Y*t*1.429-n*.171+v*.527,V((s*2.628,-.404+t*1.43,.45)),
               .127,.128,'alloy',.011)
        # Outboard return manifold with a visible silver coupling.
        q=a+Y*t*1.982
        b.box(q,(.207,1.556,.309),'ink',.081,.017,f)
        b.box(q+n*.127,(.167,1.421,.144),'ivory',.053,.012,f)
        b.box(q+n*.157+v*.352,(.17,.271,.122),'orange',.032,.007,f)
        b.box(q+n*.215-v*.323,(.131,.597,.039),'ink',.024,.004,f)
        for j in range(4):
            b.box(q+n*.237-v*(.132+.117*j),(.094,.053,.023),'alloy',.007,.002,f)
        for off,col in [(.034,'brass'),(.214,'alloy')]:
            path=[q+v*(.582-off)-n*.119,
                  q+v*(.582-off)-n*.381-Y*t*.16,
                  V((s*(2.494+off),-.404+t*1.363,1.573-off)),
                  V((s*(2.086+off),-.404+t*.738,1.162-off)),
                  V((s*(1.853+off),-.404+t*.641,1.064-off)),
                  V((s*1.266,-.126+t*.481,1.085-off)),
                  V((s*.686,-.126+t*.216,1.231-off))]
            b.pipe(path,.047,col,.218,11)
            a1,a2=path[2:4]
            c=a1.lerp(a2,.37)
            d=(a2-a1).normalized()
            b.turn(c,d,[(-.099,.069,'armor'),(-.054,.072,'orange'),
                   (.054,.072,'armor'),(.099,.069,'chrome')],'alloy',12)
    for k in SIDES:
        q=a-v*k*.79-n*.05
        b.shaft(q-Y*1.942,q+Y*1.942,.062,'alloy' if k>0 else 'brass',12)


def service(b):
    # A low transit plate encloses the static lead all the way to the desk.
    b.box((0.,2.126,.052),(.829,3.091,.104),'armor',.128,.014)
    b.box((0.,2.124,.097),(.72,3.066,.041),'anthracite',.091,.007)
    for i in range(12):
        q=Y*(1.187+.205*i)+Z*.123
        b.box(q,(.564,.054,.016),'titanium',.013,.003)
        if i in (0,11):
            for s in SIDES:
                b.bolt(q+X*s*.323,Z,.016,'alloy')
    for s in SIDES:
        b.box((s*.377,2.227,.099),(.026,2.639,.021),'orange',.011,.003)
        b.pipe([(s*.264,3.952,.362),(s*.27,3.493,.343),(s*.271,3.411,.081)],
               .044,'black',.151,12)


def ground(b):
    column(b)
    for s in SIDES:
        for t in SIDES:
            brace(b,s,t)
        radiator(b,s)
    service(b)
