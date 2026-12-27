"""Opposed flights, carbide tools, oil seals and a stationary armoured throat."""
from atelier import *

CENTRE = V((0,6.03,1.68))


def pick(a,side_sign,x,theta,last,index):
    r, t = radial(theta), radial(theta+pi/2)
    p = X*x+r*.493
    # A forged pocket takes the thrust. The asymmetric shoulder trails the tip.
    color = 'orange' if index%3 else 'alloy'
    f = frame(r,t)
    a.prism(p,[(-.046,-.072),(.057,-.09),(.126,-.073),(.135,-.028),
               (.075,.076),(-.041,.099)],.142,color,f,.007)
    direction = (r*.856-t*.519+X*side_sign*(.29 if last else .05)).normalized()
    q = p+r*.098-t*.029
    if a.low:
        a.turn(q,direction,[(0,.068),(.061,.07,'silver'),(.114,.053,'armor'),
                            (.145,.041,'tip'),(.211,.011)],'ink',10)
    else:
        a.turn(q,direction,[(.005,.065),(.034,.074),(.062,.074,'amber'),(.069,.064),
                            (.085,.064,'silver'),(.091,.052,'alloy'),(.118,.052,'armor'),
                            (.143,.035,'silver'),(.15,.039,'tip'),(.211,.010,'tip')],'ink',10)
        a.band(q+direction*.088,direction,.012,.066,'brass',10)
        if index%2:
            a.lug(p+X*side_sign*.072+t*.029+r*.058,X*side_sign,.025)


def bearing(a,s):
    axis = X*s
    f = side(s)
    p = axis*1.415
    # Stepped, undercut face plate. The shadow gaps expose the sealing rings.
    if a.low:
        profile=[(-.06,.443),(-.008,.504,'silver'),(.035,.486,'ink'),(.043,.377),
                 (.075,.371,'orange'),(.105,.295,'ink'),(.117,.248)]
    else:
        profile=[(-.06,.443),(-.039,.486,'silver'),(-.019,.505,'armor'),(.014,.505,'silver'),
                 (.036,.483),(.036,.453,'ink'),(.021,.446),(.021,.428,'alloy'),
                 (.034,.414,'armor'),(.034,.366,'black'),(.019,.36),(.019,.34,'orange'),
                 (.064,.342),(.082,.33),(.089,.308,'amber'),(.098,.303,'ink'),(.1,.251)]
    a.turn(p,axis,profile,'titanium',40)
    for j in range(12):
        angle=j*tau/12
        u,v=radial(angle),radial(angle+pi/2)
        q=p+axis*.036+u*.398
        if not a.low:
            a.band(q,axis,.023,.041,'ink',12)
        a.lug(q+axis*.011,axis,.029,not a.low)
        if j%3==0:
            a.box(p+axis*.039+u*.467,(.03,.112,.012),'orange' if j else 'ivory',0,0,frame(u,v*s))
        if j%2==0:
            a.box(p+axis*.103+u*.247,(.116,.098,.044),'orange',.023,.006,frame(u,v*s))
            a.lug(p+axis*.129+u*.258,axis,.023)
    a.turn(p,axis,[(.068,.192),(.127,.192,'alloy'),(.140,.178),(.142,.151,'black'),
                   (.121,.147),(.121,.112,'orange'),(.163,.11),(.17,.095)],'ink',24)
    a.turn(p+axis*.157,axis,[(0,.07),(.036,.07),(.041,.06)],'silver',6,False)
    a.band(p+axis*.197,axis,.017,.041,'ink',6)
    a.box(p+axis*.204,(.028,.068,.015),'amber',0,0,f)


def flights(a,s):
    axis=X*s
    a.turn(O,axis,[(.15,.405),(.183,.457,'blue'),(.239,.458,'armor'),
                   (.25,.464),(1.308,.464,'titanium'),(1.363,.452),(1.43,.417)],'ink',32)
    for j in range(5):
        rings=[]
        n=12 if a.low else 32
        for step in range(n+1):
            x=.207+1.15*step/n
            angle=j*tau/5+2.83*(x-.21)
            u,v=radial(angle),radial(angle+pi/2)
            rings.append([axis*x+u*r+v*y for r,y in
                          [(.447,-.052),(.521,-.048),(.543,.022),(.508,.065),(.45,.073)]])
        sweep(a,rings if s==1 else rings[::-1],'copper' if j%2 else 'grid')
        for k in range(6):
            x=.255+.215*k
            pick(a,s,s*x,j*tau/5+2.83*(x-.21),k==5,k+j)
    bearing(a,s)


def cowl(a,x0,x1,start,end,radius,thick,color):
    n=max(2,round((end-start)*(5 if a.low else 13)))
    rings=[]
    for i in range(n+1):
        u=radial(start+(end-start)*i/n)
        # X cross the radial axis points along the increasing angle.
        rings.append([X*x+u*r for x,r in [(x0,radius),(x1,radius),
                                            (x1,radius+thick),(x0,radius+thick)]])
    sweep(a,rings,color)


def build():
    rotor=Part('Drum',CENTRE)
    rotor.band(O,X,.42,.22,'silver',24)
    guard=Part('Guard',CENTRE)
    guard.turn(O,X,[(-.15,.381),(-.13,.435,'orange'),(-.096,.45),(.096,.45),
                    (.13,.435,'ink'),(.15,.381)],'ink',28)
    guard.prism((0,-.24,.0),[(-.57,-.11),(-.32,-.28),(.12,-.32),(.33,.06),
                           (.115,.363),(-.31,.394),(-.57,.126)],.249,'ink',side(1),.016)
    guard.band((0,-.67,.0),X,.39,.16,'alloy',20)
    for s in BOTH:
        flights(rotor,s)
        a,b=sorted((s*.042,s*1.4))
        cowl(guard,a,b,1.97,3.40,.831,.043,'ink')
        cowl(guard,a+.026,b-.026,2.,2.74,.872,.036,'ivory')
        cowl(guard,a,b,1.948,2.054,.855,.075,'orange')
        for x in (.14,.91,1.335):
            cowl(guard,x*s-.033,x*s+.033,2.04,3.36,.868,.057,'alloy')
        # A pair of recessed work lamps sits under the rounded orange lip.
        cheek=V((s*1.314,-.333,.862))
        guard.box(cheek,(.241,.134,.129),'ink',.026,.007,FRONT)
        guard.box(cheek+Y*.069,(.159,.073,.027),'lamp',.016,0,FRONT)
        if not guard.low:
            for x in [.127,.51,.873]:
                guard.lug(V((s*x,-.313,.834)),Y,.023)
        guard.band((s*.206,-.67,0),X,.048,.112,'orange',16)
        guard.lug(V((s*.23,-.67,0)),X*s,.068)
        if not guard.low:
            for j in range(5):
                cowl(guard,s*(.235+j*.127)-.036,s*(.235+j*.127)+.036,2.18,2.53,.903,.02,'ink')
            guard.pipe([(s*.13,-.38,.065),(s*.15,-.896,.1),
                        (s*1.05,-.898,.1),(s*1.23,-.748,.445)],.029,'copper')
    return [rotor,guard]
