"""West-side L01 cargo elevator and telescoping side loader."""
from math import pi,tau,cos,sin
from fabricate import TOP,X,Y,Z,V,part,wall,bar,rod,Basis,flex
from common import marker,status
from junction import switch_rail
from metallurgy import axis,control,arms
from hatches import pipe_union
from track import rail_run,arrow
from hardware import solid,foot,sign,signal_pair,lightbar,lamp
from cold import stencil
import flight

AX=flight.RAIL_X
H=flight.ARM_HOME[1]+flight.RAISE


def gates():
    """Two fixed runner pairs end at the accurately cut transfer socket."""
    part('LaunchRail')
    for side in [-1,1]:
        # Recess the fixed heads another 8 mm for the chords on the low beam.
        h=TOP.at(AX,side*7.754)
        rail_run(h,10.492,False)
        switch_rail(TOP.at(AX,side*.008,0,0 if side>0 else pi),'Right' if side>0 else 'Left')
        for k in [-1,1]:
            h.plate((k*.369,0,.635),(.24,10.489,.153),'iron',.036,.007)
            h.plate((k*.404,0,.702),(.186,10.487,.07),'satin',.022,.004)
        h.plate((0,-5.467*side,.533),(1.183,1.611,.329),'indigo',.151,.014)
        for i in range(6):
            t=h.at(0,(i-2.5)*1.962)
            t.plate((0,0,.087),(1.23,.443,.111),'graphite',.063,.007)
            t.plate((0,0,.144),(1.079,.341,.075),'thermalgrey',.031,.005)
            t.plate((0,0,.414),(.194,.185,.554),'iron',.029,.004)
            t.plate((0,0,.711),(1.017,.224,.147),'blue',.03,.004)
            for k in [-1,1]:
                bar(t.p(k*.433,0,.706),t.p(k*.05,0,.218),.092,.082,'indigo',.009,.002)
                t.stud(k*.407,.012,.189,.027)
        t=h.at(-1.185,4.723*side)
        t.plate((0,0,.652),(.571,.548,1.188),'indigo',.128,.014,5)
        t.plate((0,0,1.132),(.602,.571,.267),'thermalgrey',.103,.01,4)
        t.plate((0,0,1.269),(.607,.574,.107),'graphite',.1,.009)
        for i in [-1,0,1]:
            arrow(t,0,.144*i,1.326,.139,.287,'aqua')
        q=wall('y',side,12.731,-side*(AX-1.185),.716)
        sign(q,'OUT' if side>0 else 'IN',.588,.416,accent='orange')
        f=wall('x',-1,-AX+1.456,-side*12.477,.718)
        sign(f,'T01',.49,.377,base='thermalgrey',fg='ink')
        solid('RailGate'+str(side),t.p(0,0,.681),(.607,.576,1.297))
    solid('ThroughRail',(AX,0,.528),(1.128,26.,1.027))


def lift():
    part('LaunchSocket')
    g=TOP.at(AX)
    g.plate((0,0,.068),(3.204,3.874,.107),'iron',.611,.009,6)
    g.plate((0,0,.143),(3.011,3.613,.125),'indigo',.614,.013,5)
    g.disc((0,0,.21),1.394,.114,'graphite',56,.008)
    g.rim((0,0,.255),1.411,1.249,.073,'bay',48,.003)
    g.rim((0,0,.282),1.31,1.167,.037,'satin',48,.002)
    g.disc((0,0,.347),.945,.218,'iron',32,.008)
    g.disc((0,0,.484),.914,.131,'graphite',32,.008)
    g.rim((0,0,.566),.951,.796,.082,'perlite',32,.004)
    arms(g,.872,.609,18,.026)
    for k in [-1,1]:
        g.plate((k*1.214,0,.322),(.531,1.021,.245),'slate',.043,.007)
        g.plate((k*1.214,0,.483),(.496,.972,.172),'orange',.061,.009)
        g.plate((k*1.214,0,.529),(.414,.874,.162),'rubber',.047,.008)
        f=wall('x',k,k*AX+1.45,0,.42)
        f.stripes(0,0,.037,.884,.11,'lane',9)
    solid('LiftPlinth',(AX,0,.316),(3.011,3.477,.547))
    # Seven close-fitting piston sleeves nest within the static crown.
    for i in range(1,flight.SLEEVES+1):
        radius=.825-.074*i
        name='LiftRam%d'%i
        axis(name,g.p(0,0,.371),'translate','Y',
             'Raise by %d/7 of LaunchTable travel.'%i,[0.,round(flight.LIFT*i/flight.SLEEVES,6)])
        g.rim((0,0,.375),radius,radius-.037,.508,'satin' if i%2 else 'iron',28,.004)
        g.rim((0,0,.601),radius+.021,radius-.026,.065,'graphite',28,.003)
        g.rim((0,0,.607),radius+.024,radius+.012,.028,'bay',28,.001)
    # The rotational axis is perpendicular to the concentric curved runner cuts.
    axis('LaunchTable',g.p(0,0,.683),'translate_rotate','Y',
         'Centre one stopped T01, turn together to −PI/2, then raise the entire pair by 3.05 m.')
    g.disc((0,0,.636),.762,.104,'indigo',40,.012)
    g.disc((0,0,.688),1.342,.073,'iron',64,.006)
    g.disc((0,0,.732),1.253,.046,'indigo',56,.005)
    g.rim((0,0,.726),1.345,1.241,.034,'bright',56,.003)
    for k in [-1,1]:
        for i in range(15):
            h=g.at(0,0,0,(i-7)*.122+(pi if k<0 else 0))
            h.plate((1.252,0,.757),(.091,.108,.037),'lane' if i%4 else 'bay',.013,.001)
            h.stud(1.105,0,.764,.018)
        h=g.at(k*.818,0,.762,pi*.5*k)
        h.plate((0,0,0),(1.106,.36,.073),'graphite',.051,.003)
        stencil(h,'LIFT 01',0,0,.042,.131,'white')
        h.stripes(0,-.121,.041,.871,.043,'orange',7)
    switch_rail(g)


def scaffold():
    """Twin girder runway above the turning deck."""
    part('LiftFrame')
    for k in [-1,1]:
        y=k*1.662
        for i,x in enumerate([-12.318,-7.224]):
            g=TOP.at(x,y)
            foot(g,.044,.381,.783)
            g.plate((0,0,.537),(.664,.681,.483),'slate',.114,.014)
            g.plate((0,0,1.031),(.528,.503,.794),'perlite',.073,.009)
            g.plate((0,0,1.346),(.541,.519,.158),'orange',.068,.008)
            g.plate((0,0,3.754),(.381,.367,4.802),'indigo',.041,.007)
            g.plate((0,0,5.765),(.581,.495,.781),'perlite',.056,.007)
            g.plate((0,0,5.442),(.599,.51,.149),'orange',.051,.006)
            for sign_x in [-1,1]:
                g.plate((sign_x*.181,0,3.515),(.091,.443,4.041),'satin',.013,.003)
            f=wall('y',k,abs(y)+.197,-k*x,3.496)
            f.plate((0,0,0),(.292,3.817,.052),'graphite',.048,.006)
            f.plate((0,0,.031),(.138,3.41,.062),'thermalgrey',.024,.003)
            for n in [-1,0,1]:
                f.plate((0,n*.998,.064),(.143,.248,.059),'brick',.014,.003)
            u=1 if i==0 else -1
            bar(g.p(0,0,4.54),g.p(u*1.25,0,5.832),.204,.261,'satin',.021,.004)
            bar(g.p(0,0,4.54),g.p(u*.29,0,4.839),.233,.297,'graphite',.022,.004)
            solid('LiftColumn%d_%d'%(i,k),(x,y,3.037),(.651,.657,6.001))
        g=TOP.at(-9.763,y)
        g.plate((0,0,6.018),(5.981,.412,.446),'indigo',.071,.01)
        g.plate((0,0,5.813),(5.82,.472,.122),'satin',.029,.005)
        g.plate((0,0,6.204),(5.943,.506,.172),'graphite',.029,.004)
        g.plate((0,0,6.291),(5.934,.216,.121),'bright',.024,.004)
        g.plate((0,0,6.357),(5.897,.2,.045),'iron',.013,.003)
        f=wall('y',k,abs(y)+.219,9.762*k,6.011)
        sign(f,'CARGO LIFT',2.991,.666,base='thermalgrey',fg='graphite',letter=.373)
        for j in [-1,1]:
            h=f.at(j*2.114,0,.043)
            h.plate((0,0,0),(.993,.279,.074),'graphite',.019,.003)
            h.stripes(0,0,.04,.892,.133,'orange',9)
        solid('LiftGirder'+str(k),g.p(0,0,6.025),(5.98,.513,.657))
    # External guards keep a person outside the moving lift platform.
    for i,x in enumerate([-12.401,-7.206]):
        s=-1 if i==0 else 1
        g=TOP.at(x)
        g.plate((0,0,.667),(.32,3.292,1.162),'indigo',.081,.009)
        g.plate((0,0,1.153),(.351,3.246,.173),'perlite',.064,.008)
        f=wall('x',s,x*s)
        for k in [-1,1]:
            t=f.at(k*.871,.628,.16)
            t.plate((0,0,0),(.826,.695,.126),'slate',.064,.009)
            t.plate((0,0,.056),(.709,.588,.056),'rubber',.031,.004)
            for n in range(6):
                t.plate((0,(n-2.5)*.088,.096),(.678,.026,.04),'satin',.007,.002,1)
        sign(f.at(0,.722,.179),'L01',.796,.631)
        signal_pair(f.at(0,.291,.183),'LiftFrame')
        bar(g.p(0,-1.593,4.191),g.p(0,1.593,4.191),.214,.346,'perlite',.026,.005)
        f=wall('x',s,x*s+.086,0,4.19)
        f.plate((0,0,0),(2.821,.223,.114),'graphite',.029,.005)
        f.stripes(0,0,.059,2.611,.127,'lane',19)
        solid('LiftGuard'+str(i),g.p(0,0,.644),(.416,3.192,1.256))
    lightbar(Basis((-12.324,0,4.136),Y,-Z),1.619)
    lamp('LiftLight',(-12.052,0,4.012),(AX,0,1.18),'CBEAFF',2.01,4.57)


def shuttle():
    """A wheeled shuttle carries the fixed outer slides and the travelling inner pair."""
    g=TOP.at(AX)
    axis('LaunchShuttle',g.p(0,0,6.49),'translate','X',
         'Carry the loader above the turning deck. Limit carriage displacement to 3.75 m.',[0.,flight.TROLLEY])
    for u in [-.982,.088]:
        g.plate((u,0,6.669),(.316,3.309,.23),'slate',.041,.006)
        g.plate((u,0,6.767),(.327,3.319,.129),'bright',.032,.006)
    for k in [-1,1]:
        h=g.at(-.586,k*1.66)
        h.plate((0,0,6.634),(1.938,.449,.316),'indigo',.067,.007)
        h.plate((0,0,6.773),(1.949,.492,.109),'perlite',.041,.006)
        t=wall('y',k,1.66,-k*(AX-.586),6.491)
        for j in [-1,1]:
            q=t.at(j*.663)
            q.disc((0,0,0),.112,.228,'iron',18,.003)
            q.disc((0,0,.123),.105,.053,'rubber',18,.003)
            q.disc((0,0,.147),.067,.028,'orange',14,.003)
            q.stud(0,0,.164,.022)
        t.stripes(0,.159,.229,1.571,.115,'lane',13)
        for u in [-.982,.088]:
            f=g.at(u,k*.813)
            f.disc((0,0,6.369),.149,.551,'graphite',16,.004)
            f.disc((0,0,6.144),.163,.11,'bay',16,.004)
            f.disc((0,0,6.872),.152,.183,'iron',16,.005)
            f.disc((0,0,6.947),.107,.075,'teal',16,.004)
            f.stud(0,0,6.987,.037)
    h=g.at(-.481)
    h.plate((0,0,6.856),(1.427,1.185,.274),'indigo',.104,.012)
    h.plate((0,0,6.993),(1.363,1.019,.115),'perlite',.079,.009)
    stencil(h,'814',0,0,7.052,.401,'graphite')
    for k in [-1,1]:
        h.stripes(.541*k,0,7.052,.139,.761,'bay',3)


def telescope():
    top=TOP.at(AX,0,H)
    axis('LaunchRack',top.o,'translate','XY',
         'Match the shuttle X travel and lower 0.238 m when gripping or releasing.')
    for k in [-1,1]:
        for u in [-.982,.088]:
            f=top.at(u,k*.813)
            f.disc((0,0,1.418),.083,.593,'satin',16,.004)
            f.disc((0,0,1.217),.111,.234,'iron',16,.005)
            f.disc((0,0,1.28),.116,.058,'orange',16,.003)
            f.plate((0,-k*.117,1.151),(.223,.423,.136),'indigo',.037,.004)
        top.plate((-.809,k*.608,1.128),(1.797,.199,.174),'indigo',.029,.005)
        top.plate((-.788,k*.676,1.153),(1.567,.093,.112),'satin',.017,.003)
    for i,key in enumerate(('LaunchReachA','LaunchReachB','LaunchBeam'),1):
        axis(key,top.o,'translate','XY',
             'Match the rack with %d/3 of the 3.66 m telescoping travel added on X.'%i)
        for k in [-1,1]:
            width=(.162,.118,.083)[i-1]
            height=(.129,.093,.062)[i-1]
            top.plate((-.757+i*.019,k*.608,1.128),(1.691,width,height),
                      ('satin','indigo','bright')[i-1],.021,.004)
            top.plate((.083+i*.026,k*.608,1.128),(.071,width+.022,height+.017),
                      ('bay','graphite','bay')[i-1],.017,.003)
    top.plate((.087,0,1.132),(.221,1.26,.142),'graphite',.039,.005)
    top.plate((0,0,1.119),(1.232,.417,.139),'indigo',.056,.007)
    top.plate((0,0,1.159),(1.109,.314,.086),'perlite',.028,.005)
    for k in [-1,1]:
        t=top.at(k*.545)
        t.plate((0,0,1.098),(.168,1.143,.111),'satin',.026,.004)
        t.plate((0,0,1.153),(.099,1.16,.049),'graphite',.013,.002)
        q=wall('x',k,k*(AX+k*.62),0,H+1.099)
        q.stripes(0,0,.015,.932,.064,'orange',10)


def jaw(k):
    name='LaunchJawFront' if k>0 else 'LaunchJawRear'
    top=TOP.at(AX,0,H)
    axis(name,top.o,'translate','XYZ',
         'Match LaunchBeam. On delivery, release by translating %.3f m along Z.'%(-k*flight.RELEASE))
    for j in [-1,1]:
        t=top.at(j*.55,k*.232)
        t.plate((0,0,.157),(.022,.124,.197),'bright',.006,.001)
        t.plate((0,0,.198),(.031,.121,.083),'graphite',.006,.001)
        h=t.at(j*.026)
        h.plate((0,0,.658),(.077,.098,.873),'iron',.016,.003)
        h.plate((0,0,.311),(.082,.126,.165),'indigo',.017,.003)
        h.plate((0,0,.39),(.083,.141,.084),'orange',.013,.003)
        h.plate((0,0,.876),(.083,.133,.327),'perlite',.016,.003)
        h.plate((0,0,.952),(.084,.137,.107),'teal',.019,.003)
        t.plate((0,0,1.107),(.157,.157,.149),'slate',.027,.004)
        t.plate((0,0,1.177),(.151,.166,.049),'bay',.021,.004)
        f=wall('x',j,j*AX+.608,.232*j*k,H)
        for z in [.316,.945]:
            f.disc((0,z,.017),.039,.037,'graphite',12,.002)
            f.stud(0,z,.036,.015)


def build():
    gates()
    lift()
    scaffold()
    shuttle()
    telescope()
    jaw(-1)
    jaw(1)
