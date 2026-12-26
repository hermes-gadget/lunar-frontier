"""F40 Umbra. A fictional sealed surface-power lander, exterior only."""
from powerkit import *

def sole(b,s,t):
    p=V((s*3.483,t*3.428,0))
    n=V((s*.69,t*.724,0)).normalized()
    f=frame(Z.cross(n),Z)
    b.turn(p,Z,[(0,.576,'seal'),(.046,.688,'armor'),(.088,.697,'ink'),
           (.136,.674,'titanium'),(.18,.523,'ivory'),(.208,.44,'mist'),(.223,.313,'ink'),
           (.261,.244,'orange'),(.353,.229,'ink'),(.403,.174,'alloy')],'alloy',16,False)
    for i in range(8):
        d=X*sin(i*pi/4)+Y*cos(i*pi/4)
        b.beam(p+d*.614+Z*.166,p+d*.221+Z*.237,.055,.058,'armor',.007)
        b.bolt(p+d*.539+Z*.191,Z,.024,'chrome')
    p+=Z*.409
    b.turn(p,f[0],[(-.347,.103,'titanium'),(-.295,.112,'orange'),(-.248,.114,'alloy'),
            (.238,.118,'orange'),(.29,.116,'ink'),(.352,.099,'titanium')],'titanium',14)
    q=V((s*1.763,t*1.884,1.569))
    b.box(q,(.676,.611,.537),'ink',.083,.032)
    b.shaft(q+f[0]*.39,q-f[0]*.39,.186,'titanium',16)
    shaft=q-p
    span=shaft.length
    b.turn(p,shaft,[(.026,.142,'armor'),(.145,.137,'ink'),(.263,.152,'chrome'),
           (span*.344,.15,'black'),(span*.372,.212,'orange'),(span*.457,.217,'ink'),
           (span*.502,.214,'bone'),(span*.673,.225,'seal'),(span*.703,.218,'ivory'),
           (span*.824,.238,'ink'),(span*.882,.241,'alloy'),(span*.974,.161,'armor')],'ink',16)
    top=shaft.normalized().cross(f[0]).normalized()
    if top.z<0: top=-top
    u=f[0] if f[0].cross(shaft).dot(top)>0 else -f[0]
    skin=frame(u,shaft)
    m=p.lerp(q,.671)+top*.212
    b.box(m,(.398,1.184,.135),'ivory',.071,.022,skin)
    b.box(m+top*.058-shaft.normalized()*.407,(.409,.178,.046),'orange',.026,.007,skin)
    b.tag('fissionid',local(m,skin,0,.09,.07),.283,.114,skin)
    for k in SIDES:
        a=p+f[0]*k*.271
        c=V((s*(.593 if k==s*t else 1.89),t*(1.964 if k==s*t else .714),1.173))
        strut(b,a,c,.093)
        b.bolt(p+f[0]*k*.352,f[0]*k,.058,'titanium',True)
        b.bolt(q+f[0]*k*.394,f[0]*k,.084,'ink',True)
        b.shaft(c-f[0]*.117,c+f[0]*.151,.119,'armor',12)
        b.bolt(local(m,skin,.128*k,.435,.07),top,.024,'titanium')
    b.pipe([p+Z*.051+n*.071,p+Z*.253+n*.019,p.lerp(q,.269)+top*.249,
            p.lerp(q,.41)+top*.241,q+top*.189],.032,'rubber',.107,10)

def bell(b,s,t):
    # The spent descent bells remain externally visible under the belly.
    p=V((1.158*s,1.211*t,.423))
    b.turn(p,Z,[(.486,.133,'black'),(.337,.197,'seal'),(.069,.32,'seal'),
              (0,.386,'titanium'),(0,.429,'ink'),(.029,.426,'brass'),
              (.058,.397,'ink'),(.173,.351,'armor'),(.275,.311,'ink'),
              (.42,.246,'bridge'),(.466,.237,'black'),(.551,.256,'ink'),
              (.607,.291,'titanium'),(.794,.318,'armor')],'black',20,False,False)
    b.shaft(p+Z*.48,p+Z*.544,.143,'black',18)
    for i in range(3):
        annulus(b,p+Z*(.121+.092*i),Z,.397-.04*i,.043,.025,'armor',20)
    b.turn(p+Z*.616,Z,[(0,.37,'titanium'),(.093,.371,'ink'),
                        (.152,.424,'orange'),(.219,.417,'ink')],'ink',16)

def carriage():
    b=Module('LandingFrame')
    b.box((0,0,1.248),(3.968,4.517,.426),'ink',.516,.046)
    b.box((0,0,1.473),(4.182,4.633,.163),'mist',.562,.023)
    b.box((0,0,1.587),(4.167,4.619,.171),'armor',.584,.019)
    b.box((0,0,1.711),(4.194,4.661,.127),'ink',.586,.017)
    b.box((0,0,.982),(2.567,2.736,.312),'armor',.334,.054)
    b.turn((0,0,.691),Z,[(0,.847,'ink'),(.038,.898,'armor'),(.104,.911,'seal'),
                          (.157,.886,'ink')],'ink',12,False)
    for s in SIDES:
        for t in SIDES:
            sole(b,s,t)
            bell(b,s,t)
        q=V((s*1.986,0,1.361))
        b.box(q,(.279,2.651,.528),'armor',.074,.021)
        for j in range(5):
            a=q+X*s*.13+Y*(j-2)*.486
            b.box(a,(.409,.421,.066),'ink',.031,.008,side(s))
            b.box(a+X*s*.033,(.353,.288,.047),'ivory',.051,.006,side(s))
            for t in SIDES:
                b.bolt(a+X*s*.057+Y*t*.118,X*s,.031,'titanium')
        q=V((0,s*2.341,1.297))
        b.box(q,(3.316,.384,.669),'ink',.163,.033)
        for t in SIDES:
            p=q+X*t*1.249
            b.box(p+Y*.081*s,(.467,.442,.563),'armor',.088,.018)
            b.beam(p-X*t*.154,p+X*t*.266-Y*s*.294+Z*.379,.17,.18,'orange',.013,Y)
            b.bolt(p+Y*s*.301,Y*s,.062,'alloy',True)
    b.box((0,2.419,1.09),(2.758,.313,.872),'ink',.135,.027)
    data_panel(b,'fission',(0,2.606,1.088))
    b.box((0,-2.559,1.289),(1.929,.128,.571),'ivory',.078,.014)
    b.tag('fissionid',(.272,-2.626,1.29),.831,.351,INSIDE)
    b.tag('wingb',(-.493,-2.626,1.293),.424,.331,INSIDE)
    ringposts(b,V((0,-2.624,1.289)),INSIDE,1.77,.412,.022,True)

def vault():
    b=Module('SealedPackage')
    b.box((0,0,2.716),(3.476,3.754,2.16),'ink',.527,.119)
    b.box((0,0,2.836),(3.497,3.769,1.778),'copper',.449,.059)
    b.box((0,0,3.606),(3.593,3.929,.286),'armor',.548,.021)
    b.box((0,0,3.784),(3.556,3.894,.193),'ivory',.531,.022)
    for s in SIDES:
        f=side(s)
        q=V((1.752*s,0,2.727))
        b.box(q,(1.932,1.412,.154),'ivory',.144,.028,f)
        b.box(q+X*s*.082,(1.683,1.212,.053),'ink',.114,.013,f)
        b.box(q+X*s*.111,(1.481,.983,.068),'ivory',.094,.018,f)
        b.tag('fissionid',q+X*s*.148+Z*.097,.933,.381,f)
        b.tag('UMBRA',q+X*s*.148-Z*.236,.871,.173,f)
        ringposts(b,q+X*s*.148,f,1.31,.841,.021,True)
        for t in SIDES:
            n=V((s*.727,t*.687,0)).normalized()
            p=V((s*1.496,t*1.632,2.669))
            face=frame(Z.cross(n),Z)
            b.box(p,(.863,1.862,.273),'ink',.129,.022,face)
            b.box(p+n*.142,(.662,1.684,.097),'bone',.086,.011,face)
            for j in SIDES:
                b.box(p+n*.193+Z*j*.593,(.677,.108,.027),'orange',.028,.005,face)
            b.tag('wingb',p+n*.192,.509,.378,face)
            ringposts(b,p+n*.194,face,.493,1.492,.026,True)
            b.box((s*1.224,t*1.406,3.901),(.431,.411,.168),'ink',.056,.013)
            b.turn((s*1.224,t*1.406,3.975),Z,[(0,.18,'ink'),(.041,.184,'orange'),
                    (.084,.157,'chrome'),(.123,.122,'seal')],'seal',16)
            a=V((s*1.224,t*1.406,4.087))
            annulus(b,a+Z*.074,f[2],.139,.051,.078,'orange',16)
    # The lid is a continuous closed casting. All markings stay on the outside.
    q=V((0,0,3.804))
    b.turn(q,Z,[(0,1.682,'ink'),(.077,1.711,'armor'),(.126,1.723,'seal'),
            (.162,1.648,'ivory'),(.214,1.529,'ivory'),(.232,1.426,'orange'),
            (.296,1.422,'ink'),(.334,1.394,'ivory'),(.627,1.377,'armor'),
            (.671,1.314,'black'),(.689,1.201,'ivory'),(.711,1.168,'ivory')],'ivory',24,False)
    for i in range(12):
        angle=2*pi*i/12
        n=X*sin(angle)+Y*cos(angle)
        f=frame(Z.cross(n),Z)
        b.box(q+n*1.358+Z*.478,(.217,.298,.132),'armor',.032,.009,f)
        b.bolt(q+n*1.426+Z*.499,n,.037,'alloy',True)
        b.bolt(q+n*1.279+Z*.678,Z,.036,'alloy',True)
    p=q+Z*.711
    b.tag('wingb',p+Y*.113+Z*.004,1.239,.945,PLAN)
    b.tag('UMBRA',p-Y*.627+Z*.004,.913,.236,PLAN)
    for t in SIDES:
        f=FRONT if t>0 else INSIDE
        a=V((0,t*2.439,4.076))
        # Mount the ID on the brow. Keeping it flush with the lamp below
        # preserves legibility for a visitor looking up from ground level.
        for k in SIDES:
            b.beam((k*.632,t*1.823,3.76),(k*.632,t*2.357,4.082),.106,.111,'titanium',.017,X)
        b.box(a,(1.888,.413,.537),'ink',.098,.022)
        b.box(a+Y*t*.212,(1.803,.433,.074),'ivory',.059,.012,f)
        b.tag('fissionid',a+Y*t*.251-f[0]*.358,.739,.263,f)
        b.tag('UMBRA',a+Y*t*.251+f[0]*.425,.648,.162,f)
        ringposts(b,a+Y*t*.254,f,1.649,.301,.026,True)
        for s in SIDES:
            p=V((1.234*s,1.821*t,3.681))
            b.box(p,(.576,.439,.339),'armor',.046,.012)
            b.turn(p+Z*.166,Z,[(0,.109,'ink'),(.039,.116,'chrome'),
                    (.069,.096,'amber'),(.198,.088,'ink'),(.226,.091,'ink')],'ink',16)

def exchangers(t):
    b=Module('FrontExchangers' if t>0 else 'BackExchangers')
    f=FRONT if t>0 else INSIDE
    p=V((0,t*2.026,2.68))
    b.box(p,(3.288,.438,1.962),'ink',.171,.046)
    b.box(p+f[2]*.198,(3.374,1.951,.211),'armor',.147,.037,f)
    for s in SIDES:
        q=p+f[2]*.268+X*.891*s
        b.box(q,(1.432,1.808,.379),'ivory',.117,.031,f)
        b.box(q+f[2]*.193,(1.276,1.658,.111),'seal',.078,.022,f)
        b.bezel(q+f[2]*.248,1.237,1.627,.098,.056,.07,'titanium',f,.007)
        # Inspected from both walk-up sides. Fine U-shaped returns remain
        # visible between the horizontal louvers and the outer support rail.
        for j in range(12):
            a=q+f[2]*.247+Z*((j-5.5)*.118)
            b.box(a,(.879,.113,.048),'grid',.024,.004,f)
            b.box(a+f[2]*.041,(.929,.047,.079),'edge',.013,.006,f)
            b.box(a+f[2]*.086+Z*.009,(.911,.021,.028),'alloy',.006,.002,f)
            x=1 if j%2==1 else -1
            if j<11:
                c=a+X*x*.337+f[2]*.062
                b.pipe([c,c+X*x*.184,c+X*x*.184+Z*.116,c+Z*.116],.034,'bridge',.042,9)
        for k in SIDES:
            a=q+X*.619*k
            b.box(a+f[2]*.273,(.139,1.856,.166),'mist',.038,.012,f)
            for z in (-.732,.732):
                c=a+Z*z+f[2]*.354
                b.box(c,(.141,.23,.071),'orange',.028,.011,f)
                b.bolt(c+f[2]*.037,f[2],.033,'ink',True)
        a=q+Z*.861+f[2]*.242
        b.box(a,(.964,.163,.19),'ivory',.031,.014,f)
        b.tag('loop',a+f[2]*.097,.446,.092,f)
        b.box(a-Z*1.722,(.965,.183,.19),'ivory',.031,.014,f)
        b.tag('bands',a-Z*1.722+f[2]*.097,.78,.099,f)
        x=1.473*s
        p1=V((x,t*2.581,2.327))
        b.pipe([p1,p1+Y*t*.198,(s*1.735,t*2.794,2.551),(s*1.735,t*2.793,3.314),
           (s*1.482,t*2.794,3.513),(s*1.482,t*2.516,3.513)],.059,'bridge',.103,12)
        for z in (2.704,3.161):
            q=V((s*1.733,t*2.791,z))
            b.turn(q,Z,[(-.069,.076,'ink'),(-.047,.092,'chrome'),(.044,.091,'ink'),
                    (.064,.076,'seal')],'seal',16)
    p=V((0,t*2.656,2.684))
    b.box(p,(.351,1.893,.181),'ink',.073,.014,f)
    b.box(p+f[2]*.089,(.281,1.666,.121),'orange',.047,.011,f)
    b.box(p+f[2]*.151,(.162,1.452,.048),'ink',.026,.008,f)
    for j in range(4):
        q=p+f[2]*.176+Z*(.263*j-.396)
        b.box(q,(.076,.184,.018),'titanium',.018,.004,f)
    p=V((0,t*2.507,1.543))
    b.box(p,(1.116,.274,.153),'ink',.046,.009,f)
    b.tag('package',p+f[2]*.078,.942,.171,f)
    q=V((0,t*2.541,3.765))
    b.box(q,(2.514,.226,.228),'ink',.061,.021,f)
    b.box(q+f[2]*.115,(1.54,.124,.029),'seal',.019,.006,f)
    lamp=indicator('FrontLive' if t>0 else 'BackLive',q+f[2]*.14,f,'active',1.383,.067)
    for j in range(4):
        p=V((0,t*2.844,2.684+.263*j-.396))
        lamp.box(p,(.051,.137,.008),'active',.012,.003,f)

def wing(s,t):
    # The front pair opens farther, so all four leaves are visible in elevation.
    angle=51.7 if t>0 else 34.2
    base=V((s*2.168,t*1.506,2.248))
    u=Y*s
    v=V((s*sin(radians(angle)),0,cos(radians(angle))))
    exterior=frame(u,v)
    upper=frame(-u,v)
    n=exterior[2]
    name='Sail'+('Left' if s<0 else 'Right')+('Front' if t>0 else 'Rear')
    b=actuator(name,base,'Y',-s*angle,'Radiator wing. Rotate in local Z to bring the leaf upright for stowage.')
    b.turn(base,Y,[(-1.226,.127,'ink'),(-1.186,.16,'titanium'),(-1.131,.164,'ivory'),
        (-.93,.18,'seal'),(-.871,.161,'orange'),(-.774,.173,'ink'),(.774,.168,'orange'),
        (.871,.173,'seal'),(.93,.179,'ivory'),(1.131,.161,'titanium'),
        (1.186,.154,'ink'),(1.226,.127,'seal')],'seal',16)
    q=base+v*2.389
    b.box(q,(2.304,4.214,.164),'ink',.178,.021,exterior)
    b.box(q,(2.356,4.037,.138),'armor',.203,.011,exterior)
    for k in SIDES:
        p=base+u*.918*k
        b.box(p+v*.342,(.27,.711,.244),'armor',.052,.017,exterior)
        b.box(p+v*.329+n*.128,(.176,.519,.036),'orange',.061,.007,exterior)
        b.bolt(p+v*.24+n*.146,n,.036,'alloy',True)
        c=base+u*1.131*k
        b.box(c+v*2.391,(.137,3.959,.223),'mist',.031,.013,exterior)
        b.shaft(c+v*.552+n*.114,c+v*4.251+n*.114,.037,'bridge',10)
        b.shaft(c+v*.552-n*.114,c+v*4.251-n*.114,.037,'conduct',10)
        for j in range(5):
            a=c+v*(.721+j*.834)
            b.box(a,(.152,.096,.342),'armor',.014,.006,exterior)
            b.bolt(a+u*k*.079,u*k,.021,'alloy')
    for f in [exterior,upper]:
        outward=f[2]
        for row in range(4):
            # Rolled weld ribs across eight individual radiator panels per side.
            for col in SIDES:
                a=base+u*.533*col+v*(1.141+.884*row)+outward*.098
                material=('pale' if (row+col+t)%3==0 else 'pearl')
                b.box(a,(1.017,.846,.054),material,.047,.006,f)
                for j in range(5):
                    c=a+u*(j-2)*.168+outward*.026
                    b.shaft(c-v*.366,c+v*.366,.0088,'mist',7)
                for k in SIDES:
                    b.bolt(a+outward*.029+u*.446*k+v*.355*col,outward,.015,'titanium')
        a=base+v*2.462+outward*.111
        b.box(a,(.081,3.64,.056),'titanium',.024,.006,f)
        b.shaft(a-v*1.826+outward*.031,a+v*1.82+outward*.031,.021,'bridge',10)
        for j in range(4):
            y=1.582+j*.884
            a=base+v*y+outward*.107
            b.box(a,(2.13,.052,.064),'titanium',.014,.004,f)
            b.box(a+outward*.038,(.214,.128,.081),'ivory',.019,.006,f)
            for k in SIDES: b.bolt(a+outward*.081+u*k*.071,outward,.017,'ink')
        a=base+v*.489+outward*.091
        b.box(a,(1.448,.312,.113),'ivory',.048,.008,f)
        b.tag('fissionid',a+outward*.058+f[0]*.39,.443,.181,f)
        b.tag('wing',a+outward*.058-f[0]*.241,.598,.129,f)
    a=base+v*4.372
    b.box(a,(2.08,.291,.251),'ivory',.071,.016,exterior)
    b.box(a+v*.135,(2.013,.092,.264),'orange',.044,.009,exterior)
    for k in SIDES:
        c=a+u*.924*k
        b.box(c,(.289,.384,.329),'armor',.078,.013,exterior)
        b.box(c+u*.117*k,(.093,.287,.337),'orange',.037,.007,exterior)
        b.bolt(c+n*.167,n,.042,'chrome',True)
    # Separate, rigidly parented witness lamps wrap both sail faces and the
    # two thin edges, so even a player looking end-on can read heat rejection.
    lens=Module(name.replace('Sail','Heat'),a,parent=b,
                motion='Amber heat strip. Hide at zero rejection. Scale emission with cooling duty.')
    lens.cooling={'signal':'rejection','material':'LF_Power_heat','max_energy':3.82}
    for k in SIDES:
        outward=exterior if k>0 else upper
        c=a+n*(k*.133)
        b.box(c,(1.541,.214,.046),'ink',.043,.006,outward)
        for j in SIDES:
            d=c+u*j*.366+n*k*.029
            lens.box(d,(.691,.138,.023),'heat',.031,.004,outward)
        edge=frame(n*(-k),v)
        d=a+u*(k*1.092)
        b.box(d,(.278,.211,.038),'ink',.032,.006,edge)
        lens.box(d+u*(k*.023),(.209,.135,.023),'heat',.026,.004,edge)
    cap=frame(u,-n)
    c=a+v*.18
    b.box(c,(1.547,.218,.018),'seal',.023,.004,cap)
    for k in SIDES:
        lens.box(c+u*(k*.366)+v*.013,(.691,.143,.019),'heat',.028,.004,cap)

def roots():
    b=Module('SailBearings')
    for s in SIDES:
        for t in SIDES:
            q=V((s*2.168,t*1.506,2.248))
            for j in SIDES:
                p=q+Y*1.327*j
                b.turn(p,Y*j,[(-.091,.118,'ink'),(-.076,.261,'armor'),(.029,.274,'ivory'),
                  (.066,.241,'orange'),(.107,.221,'ink'),(.124,.173,'alloy')],'ink',18)
                b.bolt(p+Y*.124*j,Y*j,.084,'ink',True)
                b.box(p-Z*.239,(.341,.146,.632),'armor',.054,.013)
                a=V((s*1.883,p.y*.684,1.577))
                b.beam(a,p-Z*.361,.202,.207,'ivory',.022,Z)
                b.beam(a-X*.397*s,p-Z*.389,.145,.131,'titanium',.014,Z)

def build():
    carriage()
    vault()
    roots()
    for t in SIDES:
        exchangers(t)
        for s in SIDES: wing(s,t)
