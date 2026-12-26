"""Kestrel's vacuum interfaces, pressure seals, running lights, survey payload."""
from math import sin, cos, pi, tau
from geometry import (V,X,Y,Z,O, panel,prism,poly,shell,cyl,ring,rod,tube,curve,
                      beam,bezel,annulus,bolt,lathe,batch,frame,edge_loop)
from insignia import code, mark, text, ink, hazard


def umbilical(p,n,r,material):
    a,b,n=frame(n)
    p=V(p)
    # Bayonet plug with an armoured rubber collar and anodised lock.
    lathe(p,n,[(0,r*.82),(.11*r,r),(.20*r,r),(.27*r,.89*r),
               (.28*r,.79*r),(.45*r,.72*r)],'Titanium',32)
    cyl(p+n*r*.45,n,r*.79,r*.14,'Seal',24)
    cyl(p+n*r*.56,n,r*.66,r*.23,material,12)
    cyl(p+n*r*.70,n,r*.53,r*.14,'Gunmetal',24)
    panel(p+n*r*.81,n,r*1.24,r*.33,r*.2,'Amber' if material=='Amber' else 'Nickel',
          .08*r,.025*r)
    for i in range(6):
        t=i*tau/6
        bolt(p+n*r*.205+(a*cos(t)+b*sin(t))*.891*r,n,.069*r,'Graphite')


def nose(cab):
    with batch('VacuumInterfaces',cab) as bridge:
        panel((0,2.457,1.462),Y,.823,.422,.099,'Graphite',.069,.009)
        panel((0,2.51,1.462),Y,.791,.393,.032,'Bone',.057,.008)
        for j in (-1,1):
            umbilical((.20*j,2.524,1.487),Y,.122,'Amber' if j>0 else 'Titanium')
            for s in (-1,1):
                bolt((.346*j,2.528,1.471+s*.135),Y,.012,'Gunmetal')
            text((.201*j,2.531,1.319),Y,"DC  /  A" if j>0 else "O2  /  B",.026)
            ink((.2*j,2.533,1.627),Y,.092,.008,'Red')
        panel((0,2.394,1.712),Y,.804,.073,.069,'Ceramic',.012,.003)
        mark((.313,2.431,1.709),Y,.044,'Red')
        text((-.019,2.431,1.706),Y,"KESTREL   /   06",.027,'Graphite',tracking=2.95)
        panel((0,2.423,1.197),Y,1.523,.058,.055,'Graphite',.013,.003)
        tube([(-1.095,1.81,1.002),(-.966,2.251,1.002),(-.856,2.452,1.002),
              (-.77,2.494,1.002),(.77,2.494,1.002),(.856,2.452,1.002),
              (.966,2.251,1.002),(1.095,1.81,1.002)],.047,'Titanium',14)
        for x in (-.562,-.420,.420,.562):
            cyl((x,2.494,1.002),X,.055,.089,'Gunmetal',16)
        panel((0,2.307,.783),Z,1.242,.489,.092,'Bone',.071,.012)
        panel((0,2.37,.841),Z,1.13,.289,.033,'Gunmetal',.045,.004)
        for k in range(11):
            panel(((k-5)*.095,2.375,.861),Z,.035,.235,.021,'Titanium',.006,.002)
        for s in (-1,1):
            q=V((s*.674,2.417,1.095))
            panel(q,Y,.225,.207,.202,'Gunmetal',.053,.008)
            panel(q+Y*.113,Y,.176,.153,.064,'Titanium',.033,.008)
            tube([q+X*s*.06+Y*.101+Z*.04,q+X*s*.084+Y*.232+Z*.018,
                  q+X*s*.055+Y*.274-Z*.024,q-X*s*.055+Y*.274-Z*.024,
                  q-X*s*.084+Y*.232+Z*.018,q-X*s*.06+Y*.101+Z*.04],
                  .029,'Amber',12)
            cyl(q+Y*.164+Z*.026,X,.043,.211,'Titanium',16)
            bolt(q+Y*.164+X*s*.11+Z*.026,X*s,.024,'Seal')
            # Forward bridge carries the lamps, range bores and two sacrificial hoops.
            p=V((s*.643,2.483,1.473))
            panel(p,Y,.432,.334,.144,'Graphite',.071,.008)
            panel(p+Y*.078,Y,.401,.302,.031,'Gunmetal',.058,.006)
            panel(p+Y*.101,Y,.369,.269,.031,'Seal',.044,.004)
            for j in (-1,1):
                u=p+X*j*.087+Z*.029
                cyl(u+Y*.117,Y,.082,.048,'Titanium',24)
                cyl(u+Y*.142,Y,.073,.021,'Graphite',24)
                cyl(u+Y*.155,Y,.062,.017,'Lamp',24)
                for side in (-1,1):
                    bolt(p+Y*.101+X*j*.181+Z*side*.13,Y,.008,'Titanium')
                for k in (-1,0,1):
                    ink(u+Y*.165+Z*.024*k,Y,.073,.003,'Porcelain')
            ink(p+Y*.119-Z*.091,Y,.29,.012,'Aqua')
            n=V((1*s,.403,.013)).normalized()
            a,b,n=frame(n)
            q=V((1.027*s,1.925,1.46))
            panel(q,n,.758,.366,.061,'Graphite',.063,.008)
            panel(q+n*.032,n,.657,.331,.053,'Bone',.051,.008)
            panel(q+n*.065,n,.509,.246,.032,'Ceramic',.042,.006)
            text(q+n*.083,n,'06',.155,'Graphite',tracking=1.26)
            for j in (-1,1):
                t=q+a*.336*j+n*.041
                panel(t,n,.092,.276,.062,'Gunmetal',.033,.005)
                for k in (-1,1):
                    bolt(t+n*.033+b*.093*k,n,.012,'Nickel')
            panel(q+a*.336*s+n*.084,n,.033,.134,.024,'Alert',.011,.003)
            p=V((s*.727,2.062,.717))
            beam(p+Y*.108,p-Z*.132-Y*.415,.107,.117,'Gunmetal',X,.014,.004)
            cyl(p+Y*.118,Y,.109,.107,'Titanium',20)
            cyl(p+Y*.172,Y,.073,.023,'Graphite',12)
            bolt(p+Y*.188,Y,.044,'Seal')

    # A dropped cowl keeps the ground in view on negative pitch transitions.
    bridge.object.location -= V((0,.101,.159))


def canopy(cab,door):
    with batch("PaneFittings",cab):
        for s in (-1,1):
            p=V((s*.825,2.284,1.576))
            t=V((s*.784,2.015,2.642))
            d=V((s*.32,.85,.229)).normalized()
            beam(p+d*.049,t+d*.049,.079,.026,'Titanium',d,.011,.004)
            for i in range(7):
                bolt(p.lerp(t,(i+1)/8)+d*.064,d,.009,'Graphite')
            u=V((s*1.19,1.535,1.576))
            v=V((s*1.19,1.535,2.642))
            for a,b in ((p,u),(t,v)):
                beam(a,b,.055,.059,'Seal',Z,.016,.005)
            # Port and starboard proximity heads.
            q=V((s*1.228,1.508,2.402))
            panel(q,X*s,.156,.14,.155,'Gunmetal',.032,.009)
            cyl(q+X*s*.109,X*s,.056,.132,'Titanium',16)
            panel(q+X*s*.199-Y*.047,X*s,.25,.126,.19,'Ceramic',.034,.005)
            panel(q+X*s*.199-Y*.167,-Y,.147,.088,.039,'Graphite',.021,.006)
            cyl(q+X*s*.199-Y*.192,-Y,.036,.036,'Optic',16)
            ink(q+X*s*.296-Y*.036,X*s,.053,.019,'Amber')
            # Hard-mounted boarding rail at the pressure bulkhead.
            tube([(s*1.218,.21,1.624),(s*1.356,.211,1.675),
                  (s*1.389,.211,1.734),(s*1.389,.211,2.30),
                  (s*1.352,.211,2.366),(s*1.218,.21,2.414)],.026,'Amber',12)
            for z in (1.731,2.305):
                cyl((s*1.389,.211,z),Z,.029,.045,'Graphite',12)
            for z in (1.501,1.578):
                rod((s*1.174,.213,z),(s*1.329,.195,z+.06),.021,'Titanium',12)
            for j in (-1,1):
                for k in (-1,1):
                    bolt((s*1.282,-.19+.236*j,1.931+.485*k),X*s,.012,'Gunmetal')
            panel((s*1.312,-.19,1.673),X*s,.433,.194,.034,'Ceramic',.017,.003)
            mark((s*1.331,-.19-.123*s,1.672),X*s,.126,'Red')
            text((s*1.331,-.19+.066*s,1.713),X*s,"S6-19",.047)
            code((s*1.331,-.19+.066*s,1.633),X*s,.191,.053)
            panel((s*1.284,-.19,1.461),X*s,.422,.078,.035,'Gunmetal',.02,.004)
            for i in range(7):
                ink((s*1.304,-.19+.05*(i-3),1.461),X*s,.037,.032,
                    'Aqua' if i in (1,2,3) else 'Seal')
            # Cylindrical cartridge hinge. Shaft stays fixed when the hatch lifts.
            cyl((s*1.25,.88,2.675),Y,.058,.942,'Gunmetal',20)
            for j in (-1,1):
                for t in (0,.11):
                    cyl((s*1.25,.88+j*(.286+t),2.675),Y,.069,.062,'Amber',16)
            for k in range(5):
                x0=s*(.674+.032*k)
                bolt((x0,2.302,1.621),Z,.009,'Titanium')
        panel((0,2.145,2.69),Y,1.564,.079,.047,'Gunmetal',.016,.003)
        for i in range(22):
            x=(i-10.5)*.067
            cyl((x,2.171,2.69),Y,.023,.027,'Titanium',12)
            cyl((x,2.185,2.69),Y,.016,.014,'Lamp' if i%5==0 else 'Optic',12)
        for i in range(4):
            x=-1.24-.132*i
            z=1.204-.234*i
            for k in range(13):
                panel((x,.900+(k-6)*.034,z+.032),Z,.202,.013,.013,
                      'Titanium',.003,.002,seg=1)
            hazard((x-.123,.900,z+.008),-X,.43,.023,16)
        for i in (-1,1):
            u=V((-1.243,.9+.218*i,1.161))
            cyl(u,Y,.048,.075,'Gunmetal',12)
            bolt(u+Y*i*.042,Y*i,.021,'Nickel')
    for s, tag in ((-1,'Port'),(1,'Starboard')):
        n=X*s
        with batch(tag+"HatchDetails",door if s==-1 else cab):
            edge_loop((s*1.282,.864,2.143),n,.941,.761,.10,.019,'Seal')
            edge_loop((s*1.273,.864,1.96),n,1.068,1.28,.118,.009,'Bone')
            for i in (-1,1):
                for j in range(7):
                    bolt((s*1.282,.864+i*.468,1.8+.109*j),n,.009,'Titanium')
                for j in (-1,1):
                    bolt((s*1.276,.864+i*.399,1.959+j*.616),n,.012,'Graphite')
            p=V((1.2755*s,.879,1.666))
            text(p,n,'KESTREL',.061,'Graphite',weight=.173,tracking=3.94)
            text(p-Z*.232,n,'S6   /   06',.030,'Graphite',weight=.178)
            hazard(p+n*.005-Z*.104,n,.249,.068,8,'Graphite')
            text((s*1.276,1.182,1.438),n,'LIFT',.023,'Red')
            cyl((s*1.283,1.224,1.561),n,.047,.052,'Gunmetal',16)
            bolt((s*1.312,1.224,1.561),n,.024,'Nickel')
            panel((s*1.288,.864,2.527),n,.429,.076,.027,'Gunmetal',.019,.003)
            text((s*1.304,.864,2.527),n,'HATCH 01' if s==-1 else 'HATCH 02',.032,'Bone')
            ink((s*1.304,.864+.156*s,2.527),n,.064,.022,'Aqua')
            panel((s*1.195,.879,2.606),n,.449,.113,.111,'Graphite',.04,.009)


def rack(parent,cab):
    with batch("AftService",cab):
        # Inboard radiator face, replaceable coolant cassettes and harness.
        panel((0,-.944,2.168),-Y,1.704,.848,.108,'Gunmetal',.105,.014)
        panel((0,-1.007,2.171),-Y,1.614,.783,.066,'Graphite',.078,.009)
        for i in range(3):
            x0=(i-1)*.501
            panel((x0,-1.048,2.18),-Y,.452,.631,.068,'Bone',.053,.007)
            panel((x0,-1.091,2.194),-Y,.388,.513,.03,'Seal',.041,.006)
            for j in range(10):
                panel((x0,-1.112,2.194+(j-4.5)*.047),-Y,.365,.022,.021,
                      'Titanium',.004,.001)
            for k in (-1,1):
                bolt((x0+.201*k,-1.084,2.456),-Y,.01,'Graphite')
                bolt((x0+.201*k,-1.084,1.91),-Y,.01,'Graphite')
        panel((0,-1.076,2.529),-Y,.606,.088,.036,'Bone',.015,.003)
        text((0,-1.096,2.53),-Y,"KESTREL / 06",.036)
        for j in (-1,1):
            n=X*j
            p=V((j*1.063,-.771,2.08))
            rod(p+Z*.45,p-Z*.612,.042,'Gunmetal')
            for side in (-1,1):
                o=p+Z*(.319*side)
                curve([o,o+X*j*.16,o+X*j*.327-Y*.322,
                       V((j*.966,-1.309,1.62))],.025,'Amber',10)
            for k in range(6):
                cyl(p+Z*(k-2.5)*.129,Z,.065,.042,'Titanium',12)
            tube([(1.122*j,-.639,2.526),(1.165*j,-.785,2.526),
                  (1.052*j,-.964,2.499),(.749*j,-1.027,2.474)],.024,'Nickel',12)
    with batch("TowCoupler",parent):
        panel((0,-2.424,.737),-Y,1.41,.382,.211,'Gunmetal',.084,.017)
        panel((0,-2.547,.748),-Y,.836,.311,.063,'Titanium',.042,.009)
        for x in (-.342,-.167,.167,.342):
            bolt((x,-2.581,.846),-Y,.016,'Gunmetal')
            bolt((x,-2.581,.649),-Y,.016,'Gunmetal')
        cyl((0,-2.619,.699),-Y,.125,.139,'Graphite',16)
        for z in (.645,.765):
            panel((0,-2.685,z),Z,.225,.219,.039,'Titanium',.07,.004)
        cyl((0,-2.721,.702),Z,.041,.26,'Nickel',16)
        ring((0,-2.72,.853),Y,.046,.012,'Amber',24,8)
        for j in (-1,1):
            umbilical((j*.253,-2.578,.744),-Y,.081,'Amber' if j>0 else 'Bone')
            curve([(j*.619,-2.513,.778),(j*.758,-2.627,.511),
                   (j*.276,-2.696,.44),(j*.243,-2.523,.621)],.017,'Seal',8)
            panel((j*.553,-2.632,1.026),-Y,.131,.166,.073,'Gunmetal',.021,.005)
            cyl((j*.553,-2.684,1.027),-Y,.04,.038,'Lamp',12)
        text((0,-2.63,1.096),-Y,"LIFT  /  S6",.045)
        for s in (-1,1):
            hazard((s*.328,-2.631,1.096),-Y,.212,.066,6)
    with batch("LoadRails",parent):
        for s in (-1,1):
            n=X*s
            p=V((s*1.228,-1.793,1.642))
            panel(p,n,1.347,.141,.021,'Gunmetal',.021,.005)
            panel(p+n*.016,n,.896,.107,.022,'Bone',.015,.003)
            text(p+n*.031+Y*(s*.059),n,"SAMPLE    06",.052,'Graphite',tracking=2.34)
            mark(p+n*.031-Y*(s*.341),n,.074,'Red')
            for k in (-1,1):
                for j in range(2):
                    bolt(p+n*.014+Y*k*(.524+j*.083),n,.017,'Nickel')
                a=p+Y*k*.517
                rod(a-Z*.127,a-Z*.443,.049,'Titanium',12)
                rod(a-Z*.402,a-Y*k*.301-Z*.089,.034,'Gunmetal',12)
            umbilical((s*.949,-2.545,1.607),-Y,.117,'Titanium')
            tube([(s*1.175,-2.527,1.49),(s*1.219,-2.555,1.693),
                  (s*1.207,-2.526,1.871),(s*1.205,-2.447,1.905),
                  (s*1.205,-1.159,1.905),(s*1.205,-1.104,1.851),
                  (s*1.166,-1.094,1.497)],.023,'Titanium',12)
            for j in range(7):
                y=-2.442+j*.206
                panel((s*1.184,y,1.124),n,.12,.061,.036,'Graphite',.018,.006)
                cyl((s*1.202,y,1.125),n,.017,.014,'Titanium',10)
            for d in (-1,1):
                x0=s*.965
                y0=-1.776+.49*d
                for yy in (-.041,.041):
                    ring((x0,y0+yy,1.602),Y,.238,.009,'Nickel',40,6)
                panel((s*.965,y0,1.852),Z,.131,.123,.042,'Titanium',.022,.006)
                bolt((s*.965,y0,1.879),Z,.019)
            panel((s*.811,-2.682,1.076),-Y,.323,.096,.041,'Gunmetal',.021,.005)
            for i in range(6):
                panel((s*(.71+.042*i),-2.704,1.079),-Y,.028,.061,.028,
                      'Alert' if i<4 else 'Lamp',.008,.002)


def case(p,s):
    for k in (-1,1):
        q=p+Y*.383*k
        bezel(q,Y,.675,.745,.059,'Aramid',.03,.064)
        panel(q+Z*.374,Z,.204,.103,.027,'Titanium',.014,.004)
        panel(q+Z*.389,Z,.151,.067,.024,'Seal',.007,.002)
        panel(q+Z*.411,Z,.084,.079,.017,'Amber',.01,.002)
        for j in (-1,1):
            q2=p+Y*.512*k+X*.222*j
            panel(q2+Z*.366,Z,.064,.086,.046,'Gunmetal',.012,.003)
            bolt(q2+Z*.389,Z,.01,'Nickel')
    panel(p+Z*.372,Z,.441,.503,.023,'Titanium',.045,.006)
    panel(p+Z*.391,Z,.401,.458,.024,'Ceramic',.031,.004)
    mark(p+Z*.405+Y*.083,Z,.183,'Red')
    text(p+Z*.405-Y*.102,Z,'ICE 0'+('1' if s<0 else '2'),.047)
    code(p+Z*.405-Y*.164,Z,.223,.046)
    q=p-Y*.628
    panel(q,-Y,.524,.416,.047,'Gunmetal',.045,.007)
    panel(q-Y*.033,-Y,.471,.352,.042,'Bone',.041,.003)
    panel(q-Y*.061+Z*.054,-Y,.325,.103,.026,'Seal',.033,.006)
    rod(q-Y*.092+Z*.041-X*.138,q-Y*.092+Z*.041+X*.138,.022,'Amber',12)
    text(q-Y*.058-Z*.088,-Y,'COLD 0'+('1' if s<0 else '2'),.041)
    for j in (-1,1):
        bolt(q-Y*.058+X*j*.191-Z*.139,-Y,.008,'Graphite')
        bolt(q-Y*.058+X*j*.191+Z*.139,-Y,.008,'Graphite')


def array(cab,mast):
    with batch("Photovoltaics",cab):
        # Four independent cell blankets on the dorsal trickle panel.
        for j in range(4):
            y=-.207+.528*j
            for k in range(16):
                ink(((k-7.5)*.082,y,2.924),Z,.0017,.476,'Titanium')
            for k in range(6):
                ink((0,y+(k-2.5)*.088,2.924),Z,1.302,.0025,'Nickel')
            for s in (-1,1):
                for i in (-1,1):
                    bolt((s*.639,y+.213*i,2.924),Z,.011,'Titanium')
        for s in (-1,1):
            for j in range(17):
                panel((s*.892,.684+(j-8)*.099,2.928),Z,.143,.045,.028,
                      'Gunmetal',.009,.003,seg=2)
            for yy in (-.205,.612,1.558):
                panel((s*1.046,yy,2.896),Z,.145,.174,.071,'Titanium',.024,.005)
                cyl((s*1.043,yy,2.957),Z,.033,.117,'Gunmetal',12)
                cyl((s*1.042,yy,3.019),Y,.034,.089,'Amber',12)
            a=V((s*1.139,.610,2.856))
            curve([a+Y*1.022,a+Y*1.113+Z*.097,
                  a-Y*1.043+Z*.122,a-Y*1.198],.013,'Seal',8,18)
            panel((s*1.251,-.256,2.708),X*s,.526,.068,.059,'Graphite',.024,.004)
            for j in (-1,1):
                panel((s*1.285,-.256+.169*j,2.708),X*s,.141,.029,.027,'Amber',.008,.002)
        panel((-.793,-.611,2.894),Z,.484,.391,.115,'Gunmetal',.061,.012)
        for j in (-1,1):
            panel((-.792+j*.171,-.619,2.955),Z,.081,.259,.051,
                  'Titanium',.023,.006)
        bolt((-.791,-.738,2.956),Z,.021)
        cyl((-.87,-.545,3.051),Z,.044,.21,'Amber',20)
        for j in range(4):
            ring((-.87,-.545,3.02+j*.031),Z,.043,.006,'Graphite',24,6)
        cyl((-.87,-.66,3.80),Z,.017,.043,'Gunmetal',12)
        cyl((-.87,-.66,3.825),Z,.013,.023,'Alert',12)
        line=[(.12,-.579,2.929),(.22,-.79,2.937),(.407,-.789,2.917),
              (.707,-.743,2.92)]
        tube(line,.031,'Gunmetal',12)
        for i in range(4):
            cyl((.274+.091*i,-.775,2.924),X,.039,.029,'Titanium',12)
        # Protected ports immediately above the windscreen.
        n=V((0,.47,.882)).normalized()
        p=V((0,2.077,2.805))
        panel(p,n,1.136,.119,.042,'Bone',.022,.005)
        for s in (-1,1):
            for j in range(5):
                bolt(p+n*.023+X*s*(.267+j*.067),n,.009,'Gunmetal')
            panel((s*.748,1.89,2.872),Z,.232,.111,.056,'Graphite',.037,.007)
            panel((s*.748,1.89,2.906),Z,.146,.056,.041,'Bone',.015,.004)
        code(p+n*.025,n,.343,.061)
    with batch("SensorServo",mast):
        base=V((.65,-.40,2.99))
        for i in range(6):
            a=tau*i/6
            bolt(base+(X*cos(a)+Y*sin(a))*.146+Z*.028,Z,.014,'Titanium')
        for i in range(6):
            ring(base+Z*(.148+i*.029),Z,.069,.013,'Graphite',26,6)
        for j in (-1,1):
            n=X*j
            p=V((.65+.225*j,-.09,3.575))
            ring(p+Y*.014,Y,.061,.008,'Seal',28,6)
            ring(p+Y*.018,Y,.049,.006,'Copper',28,6)
            cyl(p+Y*.02,Y,.046,.013,'Optic',28)
            cyl(p+Y*.028,Y,.016,.009,'Glass',20)
            panel((.65+.355*j,-.401,3.573),n,.207,.161,.019,'Gunmetal',.024,.004)
            for k in range(4):
                panel((.65+.37*j,-.401,3.528+.029*k),n,.159,.012,.018,'Titanium',.004,.001)
        panel((.65,-.402,3.694),Z,.583,.213,.037,'Graphite',.021,.005)
        cyl((.65,-.402,3.748),Z,.115,.089,'Titanium',32,.007)
        cyl((.65,-.402,3.779),Z,.119,.042,'Optic',32)
        cyl((.65,-.402,3.812),Z,.122,.03,'Bone',32)
        panel((.65,-.56,3.572),-Y,.541,.143,.037,'Gunmetal',.017,.004)
        text((.65,-.581,3.593),-Y,"SURVEY   06",.032,'Bone')
        for k in range(4):
            panel((.65+(k-1.5)*.066,-.583,3.542),-Y,.043,.014,.015,
                  'Aqua' if k<3 else 'Seal',.004,.001)
        curve([(.75,-.415,3.012),(1.017,-.573,3.072),
               (.981,-.602,3.417),(.77,-.442,3.483)],.016,'Amber',10)
        curve([(.71,-.439,3.053),(.916,-.711,3.155),
               (.878,-.733,3.42),(.72,-.486,3.489)],.021,'Graphite',10)
