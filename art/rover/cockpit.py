"""Pressurised two-seat cockpit. The large centre of the pilot screen is a live HUD socket."""
from math import sin, cos, pi, tau, atan2
from geometry import (V,X,Y,Z,O, panel, prism, shell, cyl, ring, rod, tube, curve,
                      beam, bezel, annulus, bolt, lathe, batch, empty, poly, frame,
                      edge_loop)
import geometry as g
from insignia import code, mark, text, ink, hazard


def screen(p,n,side):
    a,b,n=frame(n)
    panel(p,n,.641,.365,.126,'Graphite',.047,.014)
    panel(p+n*.069,n,.604,.329,.041,'Gunmetal',.032,.006)
    panel(p+n*.09,n,.579,.309,.029,'Seal',.032,.006)
    panel(p+n*.107,n,.511,.256,.014,'Dash',.023,.003)
    screen=p+n*.115
    for x in (-1,1):
        for y in (-1,1):
            bolt(p+n*.106+a*x*.269+b*y*.126,n,.008,'Nickel')
        for i in range(-2,3):
            u=p+n*.11+a*x*.272+b*i*.039
            panel(u,n,.017,.028,.012,'Gunmetal',.003,.001)
            ink(u+n*.0065,n,.010,.003,'Bone' if i<2 else 'Aqua')
    ink(screen+b*.077,n,.468,.0015,'Readout')
    ink(screen-b*.079,n,.468,.0015,'Readout')
    text(screen-a*.143+b*.099,n,'K6 / PILOT' if side<0 else 'K6 / SYSTEM',.019,'Readout',weight=.166)
    # Fixed legends define controls. Traverse speed and range are left to the game HUD.
    text(screen+a*.161+b*.099,n,"DRIVE" if side<0 else "ROUTES",.018,'Aqua',weight=.163)
    for i,label in enumerate(('PWR','EVA','LINK','ENV')):
        text(screen+a*(i-1.5)*.104-b*.099,n,label,.019,'Aqua' if i==0 else 'Readout',weight=.159)
        ink(screen+a*(i-1.5)*.104-b*.118,n,.059,.0035,'Aqua' if i==0 else 'Gunmetal')
    if side<0:
        for k in (-1,1):
            for j in range(-3,4):
                ink(screen+a*(.224-.005*(j%2))*k+b*(j*.018),n,
                    .009+.011*(j%2),.0023,'Readout')
        mark(screen-a*.142,n,.071,'Aqua')
        text(screen+a*.14,n,'M/S',.023,'Readout',weight=.168)
    else:
        # Electrical topology schematic. Line intersections and power branches are geometry.
        for k in range(2):
            off=-.138+k*.276
            bezel(screen+a*off,n,.109,.089,.0025,'Readout',.002,.009)
            text(screen+a*off,n,['BUS A','BUS B'][k],.0186,'Readout',weight=.158)
            ink(screen+a*off+b*.026,n,.042,.004,'Aqua')
        for i in (-1,1):
            ink(screen+a*.054*i,n,.056,.002,'Readout')
        bezel(screen,n,.054,.043,.0025,'Amber',.003,.007)
        ink(screen,n,.015,.007,'Amber')
    return screen+n*.003


def deck(parent):
    n=V((0,-.842,.54)).normalized()
    x,y,n=frame(n)
    with batch("CommandDeck",parent):
        panel((0,1.979,1.402),Z,1.73,.591,.229,'Graphite',.106,.027)
        panel((0,1.981,1.502),Z,1.678,.509,.083,'Seal',.075,.019)
        panel((0,2.007,1.547),Z,1.575,.317,.025,'Fabric',.056,.006)
        for i in range(-14,15):
            panel((i*.048,2.014,1.564),Z,.022,.142,.015,
                  'Graphite',.007,.002,seg=2)
        for side in (-1,1):
            origin=V((side*.402,1.71,1.586))
            panel(origin-n*.06,n,.768,.481,.159,'Bone',.047,.016)
            panel(origin-n*.029+y*.061,n,.702,.372,.124,'Graphite',.033,.012)
            p=screen(origin+y*.029,n,side)
            node=empty('PilotDisplay' if side<0 else 'PassengerDisplay',parent,p)
            node.rotation_euler.x=-atan2(n.z,-n.y)
            for j in range(7):
                a=origin+x*(j-3)*.076-y*.181+n*.042
                panel(a,n,.063,.047,.033,'Graphite',.007,.001)
                panel(a+n*.023,n,.044,.028,.018,'Gunmetal',.006,.001)
                ink(a+n*.033,n,.022,.005,'SafetyPrint' if j==0 else 'WarmPrint')
                for rid in (-1,1):
                    panel(a+n*.033+y*.009*rid,n,.032,.002,.004,'Seal',.0008,.0005,seg=1)
                ink(a+n*.018+y*.019,n,.023,.002,'Aqua' if j in (1,5) else 'Seal')
            for j in (-1,1):
                a=origin+x*.317*j-y*.172+n*.071
                cyl(a,n,.038,.054,'Seal',24)
                cyl(a+n*.029,n,.031,.023,'Titanium',20)
                cyl(a+n*.043,n,.023,.013,'Graphite',20)
                ink(a+n*.05+y*.012,n,.004,.019,'WarmPrint')
                # Knurled collar and a pair of engraved torque reference ticks.
                for step in range(16):
                    angle=step*tau/16.
                    d=x*cos(angle)+y*sin(angle)
                    rod(a+d*.031+n*.019,a+d*.031+n*.039,.0024,'Seal',6)
                for k in (-1,1):
                    ink(a+n*.050+x*.013*k-y*.008,n,.007,.003,'SafetyPrint')
            # Glare hoods and mechanical compass.
            panel(origin+y*.224+n*.078,y,.686,.174,.032,'Graphite',.024,.005,up=n)
            for j in (-1,1):
                anchor=origin+x*j*.344+y*.219+n*.068
                bolt(anchor+y*.015,y,.009,'Titanium')
            q=V((side*.871,1.683,1.536))
            panel(q,n,.127,.364,.174,'Titanium',.026,.008)
            panel(q+n*.089,n,.104,.336,.014,'Graphite',.019,.004)
            for j,lab in enumerate(('CAB','O2','BEAM')):
                t=q+n*.106+y*(.11-j*.11)
                text(t+y*.03,n,lab,.019,'WarmPrint',weight=.177)
                panel(t-y*.013,n,.049,.033,.029,'Seal',.005,.002)
                rod(t-y*.014,t+n*.045+y*.004,.008,'Nickel',10)
                cyl(t+n*.043+y*.004,n,.011,.017,'Amber' if j==1 else 'Bone',10)
            # Foot wells with corrugated tread plates.
            for k in (-1,1):
                pt=V((side*.401+.128*k,1.486,1.339))
                panel(pt,n,.149,.211,.059,'Titanium',.025,.005)
                for i in range(6):
                    panel(pt+y*(i-2.5)*.03+n*.035,n,.125,.013,.018,'Seal',.004,.002)
        # Small compass scale along the instrument eyebrow.
        panel((0,1.849,1.763),-Y,.414,.069,.113,'Graphite',.018,.005)
        for i in range(-8,9):
            ink((i*.022,1.791,1.771),-Y,.002,.023 if i%4==0 else .011,'Bone')
        ink((0,1.791,1.75),-Y,.011,.012,'Alert')


def steering(parent):
    with batch("HandController",parent):
        p=V((-.38,1.21,1.536))
        n=V((0,-.87,.49)).normalized()
        a,b,n=frame(n)
        cyl(p-n*.151,n,.06,.354,'Seal',18)
        for i in range(6):
            ring(p-n*(i*.021+.094),n,.069,.009,'Gunmetal',22,6)
        panel(p,n,.175,.144,.122,'Titanium',.036,.012)
        panel(p+n*.059,n,.141,.112,.035,'Graphite',.029,.006)
        mark(p+n*.078,n,.064,'Bone')
        for s in (-1,1):
            pivot=p+a*.206*s
            beam(p+a*.055*s,pivot-b*.047,.073,.055,'Bone',b,.015,.004)
            beam(pivot-b*.061,pivot+b*.134,.057,.063,'Graphite',n,.019,.004)
            for i in range(10):
                ring(pivot+b*(.009*i-.026),b,.032,.003,'Fabric',18,6)
            panel(pivot+b*.099+n*.009,n,.078,.079,.063,'Gunmetal',.019,.005)
            cyl(pivot+b*.097+n*.043,n,.019,.029,'Red' if s<0 else 'Amber',12)
            panel(pivot+b*.15,n,.062,.032,.054,'Seal',.011,.003)
            curve([pivot-b*.071,pivot-b*.19,p-b*.136-n*.147,p-n*.172],.008,'Graphite')
    with batch("Console",parent):
        panel((0,.907,1.385),Z,.177,.969,.264,'Graphite',.038,.01)
        panel((0,1.013,1.527),Z,.166,.657,.055,'Titanium',.019,.007)
        panel((0,1.015,1.555),Z,.137,.561,.014,'Seal',.017,.003)
        for i in range(5):
            for s in (-1,1):
                p=V((s*.034,.941+i*.077,1.568))
                panel(p,Z,.055,.056,.019,'Gunmetal',.007,.001)
                ink(p+Z*.011,Z,.021,.005,'Aqua' if i<2 else 'Bone')
        rod((0,.79,1.56),(0,.819,1.682),.017,'Nickel')
        cyl((0,.828,1.68),X,.032,.113,'Amber',12)
        text((0,.717,1.567),Z,"PARK",.016,'Bone')


def seats(parent):
    for s,name in ((-1,'Pilot'),(1,'Observer')):
        with batch(name+"Seat",parent):
            x=.404*s
            panel((x,.594,1.35),Z,.58,.676,.178,'Gunmetal',.064,.023)
            panel((x,.594,1.445),Z,.614,.641,.138,'Fabric',.089,.032)
            panel((x,.208,1.803),Y,.619,.989,.16,'Bone',.139,.034)
            panel((x,.271,1.838),Y,.587,.861,.144,'Fabric',.127,.038)
            panel((x,.288,2.211),Y,.414,.302,.213,'Fabric',.076,.027)
            edge_loop((x,.393,2.216),Y,.35,.236,.063,.006,'Aramid')
            for i in range(6):
                panel((x,.348,1.581+i*.077),Y,.427,.065,.053,'Fabric',.021,.008)
            for k in (-1,1):
                xx=x+k*.236
                beam((xx,.351,1.578),(xx,.342,2.057),.085,.156,'Fabric',Y,.038,.008)
                panel((xx,.688,1.504),Z,.127,.433,.104,'Fabric',.046,.019)
                # Folded EVA harness straps, titanium guides and orange release.
                for z,yy in ((2.044,.444),(1.737,.464)):
                    panel((x+k*.147,yy,z),Y,.082,.077,.037,'Titanium',.013,.003)
                beam((x+k*.147,.433,2.086),(x+k*.13,.462,1.56),
                    .056,.019,'Aramid',Y,.006,.002)
                beam((x+k*.147,.445,2.054),(x+k*.13,.474,1.581),
                    .029,.007,'Amber',Y,.003,.001)
                beam((x+k*.125,.467,1.527),(x+k*.024,.774,1.54),
                    .058,.019,'Aramid',Z,.008,.002)
            cyl((x,.782,1.578),Z,.055,.082,'Titanium',20)
            cyl((x,.782,1.623),Z,.037,.017,'Red',16)


def cabin(parent,door):
    with batch("PressureLiner",parent):
        panel((0,.595,1.244),Z,2.08,2.87,.10,'Seal',.129,.017)
        panel((0,-.724,1.944),Y,2.045,1.396,.267,'Gunmetal',.122,.026)
        panel((0,-.56,1.966),Y,1.554,1.13,.079,'Fabric',.074,.009)
        for i in range(-3,4):
            for j in range(3):
                panel((i*.201,-.517,1.628+.33*j),Y,.186,.314,.052,'Aramid',.038,.014)
        for s in (-1,1):
            # Rear breathing cartridges, heat exchanger panel and return hoses.
            p=V((s*.846,-.36,1.873))
            cyl(p,Z,.141,.781,'Titanium',28,.022)
            for j in (-1,1):
                cyl(p+Z*j*.231,Z,.155,.057,'Graphite',24)
                cyl(p+Z*j*.389,Z,.076,.108,'Amber',18)
            curve([p+Z*.428,p+Z*.686,p+Z*.632+Y*.342,p+Z*.246+Y*.322],
                  .022,'Amber',10)
            n=-X*s
            panel((s*1.073,-.139,1.934),n,.641,1.163,.149,'Bone',.067,.012)
            panel((s*.991,-.137,2.12),n,.429,.445,.039,'Graphite',.034,.005)
            for j in range(11):
                panel((s*.963,-.137,1.952+.034*j),n,.382,.012,.018,'Gunmetal',.005,.001)
            panel((s*1.17,1.479,2.193),n,.107,.676,.098,'Graphite',.026,.006)
            for k in range(7):
                bolt((s*1.116,1.477,1.913+k*.086),n,.008,'Titanium')
        # The exposed header carries independent oxygen valve, cabin lighting and radio.
        panel((0,.678,2.593),-Z,1.981,2.405,.065,'Bone',.137,.017)
        panel((0,.767,2.531),-Z,.27,1.61,.084,'Gunmetal',.052,.008)
        for s in (-1,1):
            panel((s*.757,.685,2.55),-Z,.121,1.469,.042,'Graphite',.046,.006)
            panel((s*.757,.685,2.525),-Z,.05,1.328,.02,'Lamp',.022,.004)
            panel((s*.425,1.075,2.556),-Z,.62,.377,.084,'Gunmetal',.023,.006)
            text((s*.425,1.079,2.509),-Z,"PRESSURE / EVA",.021,'Bone',up=-Y)
            for i in range(5):
                p=V((s*.425+(i-2)*.091,1.006,2.509))
                cyl(p,-Z,.023,.033,'Graphite',16)
                cyl(p-Z*.019,-Z,.011,.014,'Aqua' if i<3 else 'Amber',12)
            # Corner rail and padded impact bump strips.
            p=V((s*.825,2.284,1.576))
            t=V((s*.784,2.015,2.642))
            d=V((s*.32,.85,.229)).normalized()
            beam(p-d*.042,t-d*.042,.068,.051,'Gunmetal',d,.012,.003)
            for i in range(6):
                bolt(p.lerp(t,(i+1)/7)-d*.072,-d,.007,'Titanium')
    for s, name in ((-1,'Port'),(1,'Starboard')):
        with batch(name+"Release",door if s==-1 else parent):
            n=-X*s
            panel((1.153*s,.866,1.568),n,.931,.288,.05,'Bone',.038,.005)
            panel((1.125*s,.747,1.56),n,.264,.106,.041,'Graphite',.03,.005)
            panel((1.095*s,.747,1.56),n,.188,.054,.024,'Amber',.018,.005)
            text((1.125*s,1.093,1.58),n,'PULL',.034,'Red')
            for j in range(8):
                bolt((1.125*s,.462+j*.111,1.7),n,.008,'Titanium')
    deck(parent)
    steering(parent)
    seats(parent)
