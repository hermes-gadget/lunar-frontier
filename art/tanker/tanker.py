"""HARRIER 01. A freestanding load frame accepts six independently fitted assemblies."""
from shipkit import *

def shoe(b,x,y):
    p=V((3.72*x,3.72*y,0))
    r=V((x,y,0)).normalized()
    u=r.cross(Z)
    suffix=('R' if x>0 else 'L')+('F' if y>0 else 'R')
    foot=socket('Foot'+suffix,p,-Z,'ground')
    foot.turn(p,Z,[(0,.526,'seal'),(.025,.567,'alloyDark'),(.054,.6,'titanium'),
        (.096,.6,'chrome'),(.122,.563,'ink'),(.124,.491,'alloy'),(.212,.307,'alloy'),
        (.224,.288,'ink'),(.239,.231,'orange'),(.31,.209,'seal'),(.331,.161,'titanium')],'armor',24)
    annulus(b,p+Z*.122,Z,.565,.04,.037,'orange')
    for j in range(8):
        axis=rad(j,8,pi/8)
        b.beam(p+axis*.487+Z*.127,p+axis*.237+Z*.223,.032,.072,'armor',.004)
        b.bolt(p+axis*.504+Z*.122,Z,.029,'titanium')
    root=p+Z*.33
    hinge(b,root,u,.158)
    # Telescoping primary load path and twin lateral links.
    top=V((x*2.097,y*1.826,3.581))
    axis=top-root
    b.turn(root,axis,[(0,.157,'alloyDark'),(.211,.154,'orange'),(.267,.183,'seal'),
        (.38,.173,'titanium'),(.459,.163,'alloyDark'),(.525,.136,'chrome'),
        (1.317,.136,'titanium'),(1.359,.213,'seal'),(1.446,.224,'orange'),
        (1.599,.228,'alloy'),(1.621,.229,'ivory'),(2.871,.223,'alloy'),
        (2.96,.227,'ink'),(3.122,.204,'titanium'),(axis.length,.173,'alloyDark')],'alloy',20)
    hinge(b,top,u,.221)
    ax=axis.normalized()
    out=u.cross(ax).normalized()
    if out.dot(r)<0: out=-out
    f=frame(ax.cross(out),ax)
    plate=root+ax*2.209+out*.217
    b.box(plate,(.228,1.146,.062),'bone',.043,.009,f)
    b.tag('bands',plate+out*.034,.949,.146,frame(ax,-f[0]))
    for dist in (1.693,2.744):
        annulus(b,root+ax*dist,ax,.251,.036,.071,'alloyDark',16)
    for s in SIDES:
        a=root+axis*.175+u*s*.12
        target=V((x*(2.84 if s==1 else 1.19),y*(1.283 if s==1 else 2.393),2.835))
        if y*x<0: target=V((x*(1.19 if s==1 else 2.84),y*(2.393 if s==1 else 1.283),2.835))
        rail(b,a,target,.084,'alloy','orange')
        b.box(target,(.412,.419,.354),'ink',.057,.018)
        b.bolt(target+Z*.176,Z,.064,'chrome')
        b.shaft(root+ax*1.814+u*s*.205,target.lerp(a,.35),.049,'titanium',10)
    b.pipe([root+ax*.5+u*.144,root+ax*.591+u*.282,root+ax*1.593+u*.3,
        root+ax*3.134+u*.305,top+u*.104],.036,'brass',.092,8)
    b.box(top,(.61,.596,.391),'armor',.098,.018)
    b.beam(top-Z*.017,V((1.529*x,1.318*y,3.129)),.405,.338,'ivory',.014)

def keel():
    b=Body('Keel')
    # Open bell socket and broad crossed outriggers.
    b.bezel((0,0,2.91),5.854,5.102,.324,1.026,1.081,'ink',PLAN,.018)
    b.bezel((0,0,3.083),5.817,5.024,.112,1.019,1.056,'alloy',PLAN,.011)
    annulus(b,Z*3.114,Z,2.068,.88,.284,'armor',32)
    annulus(b,Z*2.93,Z,1.747,.438,.188,'titanium',32)
    annulus(b,Z*2.822,Z,1.581,.132,.081,'brass',32)
    for j in range(12):
        d=rad(j,12)
        b.shaft(d*1.447+Z*2.829,d*1.447+Z*2.649,.079,'ink',12)
    for x in SIDES:
        for y in SIDES: shoe(b,x,y)
        b.box((2.066 if x>0 else -1.766,0,3.157),(1.367,3.072,.268),'ink',.291,.021)
        b.box((2.066 if x>0 else -1.766,0,3.321),(1.191,2.827,.123),'armor',.253,.014)
    return b

def bay(b):
    # Insertion is along +X. The guaranteed clearance envelope is
    # Y 3.20..4.75 and Z ±0.90 in Godot, ending at X -2.60.
    lip=socket('CargoLip',V((-4.20,0,3.2)),-X,'insertion')
    b.box((-3.298,0,3.015),(1.796,2.316,.289),'ink',.091,.016)
    b.box((-3.298,0,3.161),(1.798,2.267,.038),'alloy',.034,.01)
    pad=socket('LoadPad',V((-3.39,0,3.2)),Z,'T01')
    pad.box((-3.39,0,3.184),(1.32,1.466,.027),'alloyDark',.064,.005)
    # Metallic guides sit flush with the tray, keeping the crate path clear.
    for s in SIDES:
        pad.box((-3.39,.472*s,3.195),(1.301,.096,.010),'orange',.021,.003)
        b.box((-3.243,1.044*s,4.017),(1.608,.224,1.741),'armor',.028,.013)
        b.box((-3.243,1.18*s,4.011),(1.344,.133,1.602),'ivory',.049,.014)
        q=V((-3.258,1.243*s,4.002))
        f=facing(s)
        b.box(q,(1.223,1.409,.062),'bone',.122,.011,f)
        b.box(q+f[2]*.042+Z*.221,(1.064,.736,.073),'black',.09,.01,f)
        b.tag('cargo',q+Z*.399+f[2]*.086,.693,.143,f)
        b.tag('warning',q+Z*.153+f[2]*.085,.926,.156,f)
        vent(b,q-Z*.343+f[2]*.066,f,.948,.332,4)
        ringposts(b,q+f[2]*.032,f,1.047,1.241,.027,True)
        rail(b,q-X*.335+Z*.803,q-X*.816+Z*1.897-f[2]*.174,.061,'alloy','orange')
        b.box((-3.378,.956*s,4.021),(1.222,.073,1.342),'ink',.014,.008)
        b.box((-3.378,.938*s,4.612),(1.205,.051,.086),'work',.012,.005)
        rail(b,(-3.744,1.12*s,3.067),(-2.591,1.121*s,2.71),.084,'armor')
        b.box((-4.103,1.047*s,4.761),(.189,.232,3.314),'ink',.038,.007)
        b.box((-4.164,1.071*s,4.743),(.07,.126,3.249),'orange',.021,.006)
        b.box((-4.095,.949*s,4.777),(.151,.079,3.198),'titanium',.015,.005)
        for z in (3.345,4.569,5.013,6.208):
            b.bolt(V((-4.156,.958*s,z)),-X,.022,'alloy',True)
    b.box((-2.488,0,3.992),(.125,1.922,1.63),'armor',.043,.011)
    b.box((-2.557,0,3.984),(.06,1.719,1.41),'seal',.035,.011)
    b.box((-3.24,0,4.843),(1.551,2.267,.172),'ink',.086,.013)
    beacon(b,(-3.154,0,4.847),frame(-X,Y),'work',.536,.158)
    for j in range(6):
        b.box((-2.59,0,3.478+j*.22),(.017,1.544,.032),'titanium',.006,.002)
    b.box((-4.019,0,5.563),(.13,2.06,1.604),'armor',.051,.008)
    b.box((-4.088,0,6.427),(.213,2.26,.137),'alloy',.024,.011)
    f=side(-1)
    lip.box((-4.155,0,3.026),(.086,1.869,.19),'alloy',.032,.01)
    lip.tag('bands',V((-4.2,0,3.026)),1.754,.149,f)
    b.tag('warning',V((-4.088,0,5.132)),1.213,.196,f)
    b.tag('wingw',V((-4.088,0,5.772)),.956,.724,f)
    p=V((-4.14,0,3.977))
    shutter=slider('CargoShutter',p,'Keel',Z*1.60,'Lift fully before the spreader enters the bay.')
    shutter.box(p,(1.81,1.545,.063),'alloyDark',.011,.007,f)
    shutter.box(p-X*.033,(1.73,1.489,.024),'ivory',.088,.006,f)
    shutter.box(p-X*.044,(1.579,1.277,.015),'bone',.075,.005,f)
    shutter.tag('cargo',p-X*.056+Z*.052,.94,.182,f)
    shutter.tag('stripes',p-X*.055-Z*.118,1.093,.077,f)
    for s in SIDES:
        shutter.box(p+Z*.441*s-X*.055,(1.41,.133,.009),'mist',.031,.002,f)
        for j in SIDES:
            shutter.box(p+Z*.441*s+Y*.58*j-X*.059,(.189,.082,.002),'seal',.017,0,f)
    ringposts(shutter,p-X*.045,f,1.609,1.362,.021,True)

def service(b):
    for s in SIDES:
        rail(b,(2.53,s*.886,2.973),(3.822,s*.366,4.257),.13)
        rail(b,(2.574,s*1.096,3.124),(3.832,s*.4,3.13),.111,'ink')
        b.shaft((3.76,s*.39,3.087),(3.76,s*.39,9.38),.072,'alloy',12)
        b.shaft((3.657,s*.247,3.23),(3.657,s*.247,9.04),.043,'bronze',10)
    b.box((3.84,0,3.357),(.449,1.016,.654),'ivory',.141,.016)
    b.box((3.819,0,6.401),(.262,.707,5.537),'ink',.082,.014)
    for j in range(8):
        z=3.544+j*.751
        b.box((3.879,0,z),(.193,.992,.088),'alloy',.044,.009)
        if j<7:
            b.shaft((3.982,(-1)**j*.397,z),(3.982,-(-1)**j*.397,z+.751),.037,'titanium',10)
    f=side(1)
    for label,z,word in [('oxygen',5.54,'oxidizer'),('hydrogen',9.08,'fuel')]:
        p=V((4.2,0,z))
        c=socket(label.title()+'Port',p,X,label)
        b.box(p-X*.273,(1.125,1.272,.205),'ivory',.127,.017,f)
        b.box(p-X*.168,(.914,1.167,.093),'black',.091,.011,f)
        b.box(p-X*.114,(.713,.99,.045),label,.088,.008,f)
        c.turn(p,X,[(-.148,.367,'titanium'),(-.092,.356,'alloyDark'),(-.087,.324,'alloy'),
            (-.057,.311,'black'),(-.059,.247,'seal'),(-.047,.226,label),(-.029,.221,'alloy'),
            (-.015,.2,'chrome'),(0,.2,'alloy'),(0,.163,'ink'),(-.051,.151,'seal')],'seal',24)
        ringbolt(b,p-X*.056,X,.281,12,.023,'chrome')
        b.tag(word,p+Z*.411-X*.088,.612,.114,f)
        b.tag('danger',p-Z*.407-X*.09,.641,.101,f)
        ringposts(b,p-X*.169,f,.987,1.10,.026,True)
        for y in SIDES:
            b.box(p+Y*.405*y-X*.119,(.043,.514,.021),label+'Pin',.018,.004,f)

def engine():
    mouth=socket('BellExit',Z*.84,-Z,'exhaust','Engine')
    # Continuous throat, rolled lip and inset charcoal interior.
    mouth.turn(Z*.84,Z,[(1.952,.317,'seal'),(1.766,.367,'obscura'),(1.47,.406,'obscura'),
        (1.239,.535,'black'),(.864,.872,'seal'),(.417,1.152,'obscura'),(.023,1.343,'ink'),
        (0,1.361,'titanium'),(0,1.409,'alloy'),(.023,1.43,'titanium'),(.078,1.43,'alloyDark'),
        (.094,1.384,'rib'),(.243,1.316,'rib'),(.532,1.172,'rib'),(.878,.954,'rib'),
        (1.267,.615,'alloyDark'),(1.494,.479,'titanium'),(1.802,.443,'ink'),(1.953,.473,'armor')],'ink',48)
    b=Body('Engine',(0,0,2.781),'Engine')
    for z,r in [(1.117,1.317),(1.378,1.18),(1.656,1.014),(1.884,.841),(2.097,.665)]:
        annulus(b,Z*z,Z,r+.016,.049,.058,'titanium' if z<1.7 else 'bronze',40)
    b.turn(Z*2.351,Z,[(0,.468,'ink'),(.056,.567,'chrome'),(.109,.572,'bronze'),
        (.211,.546,'seal'),(.238,.583,'alloy'),(.27,.722,'titanium'),(.394,.88,'copper'),
        (.498,.911,'alloy'),(.671,.954,'ink'),(.811,.96,'titanium')],'ink',32)
    for i in range(8):
        n=rad(i,8,pi/8)
        rail(b,n*.522+Z*2.539,n*1.487+Z*2.845,.068,'brass','seal')

    return b

def spine(b):
    # A ladder truss straddles the motor. Every hardpoint is present on a bare frame.
    for y in SIDES:
        f=facing(y)
        b.box((0,1.616*y,3.582),(1.658,.976,.722),'armor',.147,.035)
        b.box((0,1.723*y,3.986),(1.349,.753,.158),'titanium',.101,.015)
        b.box((0,1.572*y,4.089),(.889,.588,.145),'orange',.063,.016)
        for x in SIDES:
            v=V((x*.302,1.51*y,0))
            b.shaft(v+Z*4.11,v+Z*12.632,.108,'alloy',12)
            b.shaft(v-X*x*.173+Z*4.11,v-X*x*.173+Z*12.632,.052,'bronze',10)
        for j in range(10):
            h=4.228+j*.918
            b.box((0,1.531*y,h),(.922,.292,.143),'ink',.057,.011)
            if j==9: break
            q=V(((-1)**j*.316,y*1.55,h+.053))
            end=V((-q.x,q.y,h+.903))
            b.shaft(q,end,.053,'armor',10)
        for h in (4.359,7.038,9.755,12.598):
            b.box((0,1.519*y,h),(1.074,.372,.215),'mist',.063,.012)
            for x in SIDES:
                b.bolt(V((x*.404,1.702*y,h)),f[2],.052,'alloyDark',True)
        for x in SIDES:
            for k,h in enumerate(([4.84,8.858] if x>0 else [6.199,10.855])):
                # Curved tank cradles end at the outer stainless strap.
                b.box((x*1.152,y*1.632,h),(2.331,.22,.231),'armor',.038,.016)
                b.box((x*1.865,y*1.623,h),(.821,.232,.296),'titanium',.081,.018)
                b.box((x*1.899,y*1.792,h),(.597,.177,.223),'ink',.058,.011)
                b.box((x*1.899,y*1.893,h),(.52,.064,.184),'orange',.026,.008)
                for o in SIDES: b.bolt(V((x*1.899+.192*o,y*1.926,h)),f[2],.047)
                rail(b,(x*.259,y*1.718,h-1.023),(x*1.378,y*1.712,h),.073,'alloyDark','mist')
            if x>0:
                rail(b,(1.93,y*1.683,3.449),(1.884,y*1.676,4.715),.093,'ivory','orange')
            else:
                rail(b,(-2.02,y*1.676,3.541),(-1.884,y*1.61,6.13),.093,'ivory','orange')
                rail(b,(-3.673,y*1.135,4.879),(-1.956,y*1.621,6.173),.082,'armor')
        for x in SIDES:
            rail(b,(.27*x,1.561*y,11.089),(1.13*x,1.117*y,12.689),.106,'ivory')
    for j,z in enumerate((4.09,5.978,7.832,9.693,11.55,12.576)):
        for x in SIDES:
            b.beam((.262*x,-1.5,z),(.262*x,1.5,z),.118,.121,'alloyDark',.009)
            if j<4:
                b.shaft((.239*x,1.467*(-1)**j,z),(.239*x,-1.467*(-1)**j,z+1.842),.072,'alloy',10)
    b.box((0,0,12.681),(1.307,3.26,.284),'ink',.294,.021)
    b.bezel((0,0,12.799),2.52,2.475,.218,.36,.617,'titanium',PLAN,.018)
    annulus(b,Z*12.83,Z,1.111,.478,.169,'armor',32)
    ringbolt(b,Z*12.915,Z,.836,12,.049,'chrome',pi/12)
    for y in SIDES:
        # Strong horizontal name strip crowns two enormous vertical tanks.
        f=facing(y)
        c=V((0,1.675 if y>0 else -2.58,11.936))
        b.box(c,(3.256,1.027,.226),'ink',.206,.024,f)
        b.box(c+f[2]*.11,(3.101,.906,.095),'ivory',.182,.014,f)
        b.tag('HARRIER',local(c,f,-.285,.103,.162),1.991,.319,f)
        b.tag('HARRIERsub',local(c,f,-.329,-.216,.163),1.864,.108,f)
        b.tag('wingb',local(c,f,1.056,.016,.164),.714,.561,f)
        ringposts(b,c+f[2]*.16,f,2.755,.698,.021)
        for x in SIDES:
            b.box((1.427*x,c.y,11.674),(.219,.237,.606),'orange',.032,.013)
            if y<0:
                rail(b,(1.24*x,-2.57,11.789),(.297*x,-1.476,11.029),.075,'alloyDark')
                rail(b,(1.24*x,-2.57,12.169),(1.013*x,-1.046,12.668),.09,'armor','alloy')
    # Service booms are tied back into the centre girder even with both tanks off.
    for y in SIDES:
        rail(b,(3.824,y*.397,8.93),(2.309,y*1.731,8.863),.068,'armor')
        rail(b,(3.836,y*.436,5.378),(2.281,y*1.765,4.843),.084,'alloy')
        rail(b,(3.679,y*.41,9.216),(.444,y*1.515,12.534),.067,'ivory','armor')

def vessel(name,x,low,high,r,strap_heights):
    hydrogen=name=='hydrogen'
    part=name.title()+'Tank'
    p=V((x,0,0))
    b=Body(part,p+Z*low,part)
    z0=low+1.217
    z1=high-1.225
    plate='copper' if hydrogen else 'ivory'
    # Hydroformed spherical ends under a separate shell, with a dark expansion gap.
    b.turn(p,Z,[(low,.389,'titanium'),(low+.067,.518,'copper'),(low+.133,.761,'copper'),
        (low+.246,.974,'copper'),(low+.403,1.176,'copper'),(low+.61,1.361,'copper'),
        (low+.82,1.453,'copper'),(low+1.011,1.495,'copper'),(z0,r-.019,'ink'),
        (z1,r-.019,'copper'),(high-.993,1.481,'copper'),(high-.782,1.417,'copper'),
        (high-.59,1.32,'copper'),(high-.406,1.166,'copper'),(high-.247,.992,'copper'),
        (high-.124,.713,'copper'),(high-.051,.519,'alloy'),(high,.346,'armor')],'ink',48)
    for end,z in [(1,z1),(-1,z0)]:
        b.turn(p+Z*z,Z*end,[(-.13,r+.028,'ink'),(-.106,r+.041,'titanium'),
           (-.084,r+.062,'alloy'),(-.037,r+.068,'orange' if hydrogen else 'ink'),
           (.09,r+.068,'alloy'),(.144,r+.036,'silver'),(.236,r-.014,'ink')],'ink',48)
        for j in range(12):
            d=rad(j,12,pi/12)
            f=frame(Z.cross(d),Z)
            q=p+d*(r+.056)+Z*z
            b.box(q,(.149,.287,.074),'titanium',.026,.007,f)
            b.bolt(q+d*.04,d,.041,'chrome')
    # Individual arced shell sectors over the pressure membrane.
    m=(z0+z1)*.5
    H=high-low
    for a,z,material in [(z0+.037,m-.386,'ivory' if hydrogen else 'silver'),
                          (m-.365,m-.264,name),(m-.248,m+.231,'black'),
                          (m+.252,m+.354,name),(m+.375,z1-.053,plate)]:
        annulus(b,p+Z*((a+z)*.5),Z,r+.014,.06,z-a,material,48)
    for h in strap_heights:
        annulus(b,p+Z*h,Z,r+.065,.081,.193,'alloyDark',48)
        annulus(b,p+Z*h,Z,r+.073,.021,.089,'alloy',48)
        for j in range(6):
            d=rad(j,6)
            f=frame(Z.cross(d),Z)
            q=p+d*(r+.07)+Z*h
            b.box(q,(.354,.209,.056),'ivory',.044,.007,f)
            for a in SIDES:
                b.bolt(local(q,f,.108*a,0,.028),d,.034,'titanium')
    # Segmented longitudinal armour, broken by the high-contrast reagent belt.
    for j in range(8):
        d=rad(j,8,pi/8)
        f=frame(Z.cross(d),Z)
        for a,z in [(z0+.149,m-.406),(m+.395,z1-.143)]:
            q=p+Z*((a+z)*.5)+d*(r+.029)
            b.box(q,(.051,z-a,.042),'alloyDark',.007,.003,f)
            for v in (a+.084,z-.084):
                b.box(p+Z*v+d*(r+.068),(.098,.18,.068),'alloy',.018,.005,f)
        q=p+Z*(m-.008)+d*(r+.023)
        b.box(q,(.073,.617,.074),'mist',.011,.005,f)
        b.box(q+d*.038,(.052,.454,.017),name,.011,.004,f)
    for d in (X,-X,Y,-Y):
        f=frame(Z.cross(d),Z)
        q=p+Z*(m-.015)+d*(r-.025)
        b.box(q,(1.06,.632,.144),'black',.125,.012,f)
        b.box(q+d*.083,(.941,.563,.061),name,.105,.011,f)
        b.tag(name+'w',q+d*.12,.584,.365,f)
        ringposts(b,q+d*.116,f,.76,.341,.019)
    for y in SIDES:
        f=facing(y)
        if hydrogen:
            h=m+1.167
            q=V((x,y*(r-.042),h))
            b.box(q,(1.049,1.268,.191),'ink',.143,.018,f)
            b.box(q+f[2]*.094,(.974,1.181,.062),'ivory',.128,.009,f)
            b.tag('wingb',q+f[2]*.131,.816,.637,f)
            b.tag('stripes',local(q,f,0,-.43,.128),.748,.077,f)
            ringposts(b,q+f[2]*.126,f,.831,.882,.02)
        else:
            h=m+1.047
            q=V((x,y*(r-.034),h))
            b.box(q,(1.197,1.214,.179),'ivory',.171,.014,f)
            b.box(q+f[2]*.089,(1.115,1.112,.031),'bone',.156,.011,f)
            b.tag('01',q+f[2]*.113,.921,.666,f)
            b.tag('stripes',local(q,f,0,-.44,.111),.772,.061,f)
            ringposts(b,q+f[2]*.106,f,.994,.851,.024)
    for top,z in [(1,high),(-1,low)]:
        b.turn(p+Z*z,Z*top,[(-.079,.532,'alloy'),(-.032,.522,'ink'),(.048,.441,'titanium'),
            (.074,.372,'bronze'),(.124,.314,'ink'),(.133,.273,'alloy'),(.15,.236,'seal')],'ink',24)
        ringbolt(b,p+Z*(z+top*.051),Z*top,.396,8,.029)
    # Attached vent racks follow a longitudinal seam.
    for y in SIDES:
        d=V(((1 if x>0 else -1)*.69,y*.724,0)).normalized()
        f=frame(Z.cross(d),Z)
        c=p+d*(r+.151)
        flanged(b,c+Z*(z0-.052),c+Z*(z1+.129),.068,'alloy','ink')
        flanged(b,c+f[0]*.149+Z*(z0-.052),c+f[0]*.149+Z*(z1+.129),.036,'bronze','ink')
        b.pipe([c+Z*(z1+.017),c+Z*(z1+.288),c-d*.319+Z*(z1+.485)],.071,'alloy',.102,10)
        b.pipe([c+Z*z0,c+Z*(z0-.294),c-d*.344+Z*(z0-.425)],.071,'alloy',.101,10)
        for z in (z0+.342,m+.004,z1-.374):
            b.box(c+f[0]*.039+Z*z-d*.051,(.403,.097,.257),'ink',.036,.009,f)
            b.bolt(c+f[0]*.03+Z*z+d*.078,d,.036,'alloy')
    return b

def tanks():
    ox=vessel('oxygen',1.889,3.425,10.231,1.493,(4.84,8.858))
    hy=vessel('hydrogen',-1.889,5.089,12.165,1.493,(6.199,10.855))
    # The tank-to-boom branch stays with its corresponding tank.
    flanged(ox,(3.281,0,5.54),(3.963,0,5.54),.174,'alloy','oxygen',18)
    hy.pipe([(3.66,0,9.08),(3.651,-1.988,9.08),(-1.886,-1.988,9.08),
             (-1.886,-1.41,9.08)],.119,'silver',.258,14)
    for j in range(7):
        p=V((3.186-.713*j,-1.988,9.08))
        hy.turn(p,X,[(-.08,.131,'ink'),(-.037,.154,'hydrogen'),(.061,.154,'chrome'),(.106,.136,'alloy')],'ink',14)
    for x in (-.315,.315):
        hy.box((x,-1.901,9.077),(.127,.527,.336),'ink',.023,.009)
        hy.box((x,-2.154,9.077),(.173,.082,.319),'alloy',.018,.008)


def exchanger(b):
    hot=Body('EngineHot',(0,0,2.791),'Engine','Heat through the open louvers. Show during the hot part of the burn.')
    for y in SIDES:
        f=facing(y)
        # Two sealed exchanger housings sit outside the load frame. Hinged ceramic
        # lids expose the actual copper return tubes without moving the pipework.
        q=V((0,y*2.601,3.193))
        b.box(q,(2.706,1.276,.289),'ink',.147,.019,f)
        b.box(q+f[2]*.152,(2.533,1.127,.109),'alloyDark',.118,.012,f)
        b.bezel(q+f[2]*.222,2.497,1.10,.193,.105,.086,'ivory',f,.009)
        c=local(q,f,0,-.018,.233)
        b.box(c,(2.262,.842,.074),'obscura',.044,.007,f)
        b.tag('exchange',local(q,f,0,.498,.322),.562,.086,f)
        b.tag('heat',local(q,f,.669,.497,.322),.366,.082,f)
        ringposts(b,q+f[2]*.319,f,2.332,.941,.027,True)
        for k in range(9):
            z=-.37+k*.087
            b.shaft(local(c,f,-1.074,z,.041),local(c,f,1.074,z,.041),.031,'bronze',10)
            hot.box(local(c,f,0,z,.076),(2.098,.036,.012),'hot',.009,0,f)
        for s in SIDES:
            b.box(local(c,f,s*1.035,0,.068),(.054,.749,.043),'alloy',.016,.004,f)
            # Side headers and two long lines travel back to the central engine.
            x=s*1.269
            p=V((x,y*2.641,0))
            b.turn(p,Z,[(2.303,.11,'ink'),(2.413,.104,'orange'),(2.475,.133,'alloy'),
                (2.507,.156,'alloyDark'),(2.58,.152,'bronze'),(3.708,.156,'chrome'),
                (3.759,.15,'titanium'),(3.831,.113,'seal')],'ink',16)
            b.pipe([p+Z*2.433,(x,2.634*y,2.192),(.566*s,2.166*y,2.069),
                   (.421*s,.604*y,2.574)],.088,'brass',.274,12)
            for z in (2.647,3.617):
                annulus(b,p+Z*z,Z,.177,.031,.093,'titanium',16)
            vent(b,(x*1.28,2.337*y,3.016),f,.452,.465,4)
        for j in range(3):
            h=.376-j*.263
            axis=local(c,f,0,h,.126)
            vane=rotor('EngineVane'+str(j+(1 if y>0 else 4)).zfill(2),axis,'Engine','X',y*58.,
                      'Open for the burn. Both banks travel away from their respective exchanger.')
            vane.shaft(axis-X*1.073,axis+X*1.073,.021,'titanium',10)
            vane.box(axis-Z*.113,(2.082,.232,.038),'ink',.017,.005,f)
            vane.box(local(axis,f,0,-.106,.023),(2.043,.161,.021),'armor',.024,.005,f)
            vane.box(local(axis,f,0,-.216,.023),(2.041,.021,.023),'alloy',.006,.003,f)
            for s in SIDES:
                vane.box(local(axis,f,.893*s,-.11,.036),(.181,.135,.016),'orange',.012,.002,f)
                vane.bolt(local(axis,f,.772*s,-.101,.033),f[2],.021,'alloy')
                b.box(local(axis,f,s*1.112,0,.009),(.076,.104,.095),'alloyDark',.015,.005,f)
    # An inset exhausted chamber seen on the underside against the black interior.
    hot.turn(Z*2.532,Z,[(-.013,.352,'hot'),(.065,.311,'hot')],'hot',28)
    for j in range(12):
        d=rad(j,12,pi/12)
        b.pipe([d*.54+Z*2.439,d*.627+Z*2.109,d*.957+Z*1.733,
                d*1.259+Z*1.232,d*1.366+Z*.942],.019,'titanium',.124,7)
        b.box(d*1.413+Z*.967,(.078,.097,.066),'alloyDark',.012,.003,frame(Z.cross(d),Z))
        b.bolt(d*1.447+Z*.971,d,.023,'alloy')


def gauges(b):
    q=V((0,1.882,6.118))
    f=FRONT
    b.box(q,(1.224,3.073,.448),'ink',.169,.027,f)
    b.box(q+Y*.213,(1.133,2.984,.174),'ivory',.142,.022,f)
    b.box(q+Y*.301,(.956,2.718,.061),'black',.112,.008,f)
    ringposts(b,q+Y*.299,f,.924,2.771,.032,True)
    b.tag('level',q+Y*.339-Z*1.212,.537,.111,f)
    for name,x,stage in [('oxygen',.223,'OxygenTank'),('hydrogen',-.223,'HydrogenTank')]:
        p=q+X*x+Y*.337
        b.box(p+Z*1.109,(.376,.337,.033),name,.049,.006,f)
        b.tag(name+'w',p+Z*1.111+Y*.019,.267,.167,f)
        for j in range(8):
            c=p+Z*(-.934+j*.241)
            b.box(c,(.391,.217,.044),'rib',.031,.005,f)
            b.box(c+Y*.023,(.332,.164,.021),'obscura',.027,.003,f)
            b.box(c+X*x*.933+Y*.013,(.014,.063,.018),'alloy',.005,.001,f)
            lamp=Body(name.title()+str(j+1).zfill(2),c+Y*.039,stage,
                  'One band for each complete group of three units loaded. Hide until reached.')
            lamp.box(lamp.origin,(.297,.117,.033),name+'Pin',.021,.004,f)
            lamp.band={'resource':name,'index':j+1,'threshold_units':3*(j+1)}
    for s in SIDES:
        b.pipe([(s*.449,1.579,5.089),(s*.612,1.981,5.091),(s*.693,1.973,5.179),
                (s*.691,1.973,7.164),(s*.469,1.639,7.179)],.044,'orange',.123,10)
        rail(b,(s*.479,1.564,4.138),(s*.518,1.968,4.689),.075,'armor','black')

def transfer():
    # Removable pump rack on the aft girder. It remains supported even with
    # the vehicle's tanks absent, via the four permanent cross ties.
    b=Body('Transfer',(0,-1.849,5.733),'Transfer')
    f=INSIDE
    c=b.origin
    b.box(c,(2.27,2.528,.449),'ink',.271,.034,f)
    b.box(c-Y*.227,(2.154,2.425,.106),'armor',.244,.019,f)
    b.box(c-Y*.289,(2.047,2.274,.094),'obscura',.193,.013,f)
    for y in SIDES:
        b.box(c+Z*1.121*y-Y*.331,(1.854,.19,.183),'bone',.041,.012,f)
        for x in SIDES:
            b.bolt(c+X*.776*x+Z*1.128*y-Y*.425,-Y,.045,'alloyDark',True)
    b.tag('transfer',c+Z*1.121-Y*.429,.718,.133,f)
    b.tag('danger',c-Z*1.12-Y*.429,.913,.152,f)
    for x,substance in [(-1,'hydrogen'),(1,'oxygen')]:
        p=c+X*.469*x-Y*.386
        b.turn(p,-Y,[(-.119,.378,'ink'),(0,.428,'silver'),(.116,.396,'copper'),
            (.174,.342,'titanium'),(.217,.33,'alloy'),(.226,.237,substance),(.234,.213,'ink')],'ink',24)
        b.turn(p,-Y,[(.22,.154,'bronze'),(.336,.142,'alloy'),(.389,.098,'seal')],'seal',14)
        ringbolt(b,p-Y*.221,-Y,.284,10,.028,'alloyDark')
        for s in SIDES:
            q=p+Z*.697*s
            b.box(q,(.796,.426,.239),'ivory',.083,.019,f)
            vent(b,q-Y*.139,f,.602,.343,3,True)
            b.pipe([p+Y*.019,p+X*.382*x-Y*.122,p+X*.382*x-Y*.189+Z*.511*s,
                    p+X*.101*x-Y*.124+Z*.522*s,p+X*.096*x+Z*.643*s],.056,'bronze',.079,10)
        b.pipe([c+X*.812*x-Z*1.086,c+X*.873*x-Z*1.458,(.376*x,-1.927,4.09),(.376*x,-1.572,3.844)],.071,'alloy',.144,10)
        # The twin transfer lines terminate at sprung sockets in the backbone crown.
        for j in range(2):
            px=x*(.511+.177*j)
            py=-2.223-.074*j
            b.pipe([(px,-1.994,6.72),(px,py,7.32),(px,py,11.279),(px,-2.031,11.843),
                    (px,-1.052,12.631)],.065 if j==0 else .049,substance if j else 'silver',.323,12)
            for z in (7.481,8.644,10.236,11.106):
                annulus(b,V((px,py,z)),Z,.089 if j==0 else .079,.031,.101,'alloyDark',12)
        for z in (7.481,10.236):
            b.beam((x*.305,-1.526,z),(x*.598,-2.252,z),.093,.135,'alloyDark',.007)
            b.box((x*.581,-2.262,z),(.424,.298,.131),'titanium',.048,.009)
    for x in SIDES:
        q=V((x*.804,-1.046,12.662))
        b.turn(q,Z,[(-.158,.248,'black'),(.076,.238,'silver'),(.202,.205,'seal'),(.267,.149,'bronze'),
                  (.309,.132,'titanium')],'armor',18)


def adapter():
    b=Body('Adapter',Z*12.871,'Adapter')
    b.turn(Z*12.854,Z,[(0,1.017,'alloyDark'),(.092,1.042,'ink'),(.111,1.072,'ivory'),
        (.307,1.066,'bone'),(.331,1.018,'alloy'),(.398,.968,'seal'),(.447,.881,'silver'),
        (.681,.886,'copper'),(.719,.981,'alloyDark'),(.821,1.144,'armor'),
        (.852,1.223,'ink'),(.911,1.224,'alloy'),(.982,1.192,'ivory'),(1.012,1.162,'black'),
        (1.013,.858,'ink'),(.99,.779,'ink'),(.691,.779,'seal'),(.665,.632,'black')],'ink',40)
    annulus(b,Z*13.661,Z,1.116,.101,.105,'orange',40)
    annulus(b,Z*13.893,Z,.913,.168,.209,'alloyDark',36)
    for j in range(12):
        d=rad(j,12,pi/12)
        f=frame(Z.cross(d),Z)
        p=d*1.052+Z*13.203
        b.box(p,(.177,.391,.147),'titanium',.023,.009,f)
        b.bolt(p+d*.083-Z*.077,d,.047,'ink',True)
        b.shaft(p+Z*.108+d*.037,p+Z*.514+d*.031,.039,'chrome',10)
        b.box(d*1.143+Z*13.737,(.18,.171,.171),'alloy',.031,.011,f)
    for j in range(8):
        d=rad(j,8)
        f=frame(Z.cross(d),Z)
        q=d*1.164+Z*13.848
        b.box(q,(.289,.186,.133),'ink',.037,.006,f)
    for y in SIDES:
        q=V((0,1.112*y,13.147))
        f=facing(y)
        b.box(q,(.986,.354,.219),'ivory',.082,.012,f)
        b.tag('capture',q+f[2]*.113,.782,.152,f)
    for x in SIDES:
        b.pipe([(.817*x,-1.043,12.915),(.827*x,-1.031,13.28),(.881*x,-.471,13.431)],.105,'brass',.152,12)
    approach_lights('CaptureLights','Adapter',Z*13.952,Z)
    mating(Z*14.38,True)


def bell(b,p,n,r):
    b.turn(p,n,[(-1.826*r,.49*r,'titanium'),(-1.738*r,.51*r,'bronze'),(-1.561*r,.531*r,'ink'),
        (-1.343*r,.394*r,'alloyDark'),(-.948*r,.516*r,'alloyDark'),(-.471*r,.794*r,'ink'),
        (-.125*r,.964*r,'bronze'),(-.061*r,r,'chrome'),(0,r,'alloy'),(0,.901*r,'seal'),
        (-.081*r,.88*r,'black'),(-.736*r,.511*r,'obscura'),(-1.286*r,.272*r,'obscura')],'ink',18)

def thrusters(b):
    for x in SIDES:
        h=8.858 if x>0 else 10.855
        for y in SIDES:
            f=facing(y)
            suffix=('R' if x>0 else 'L')+('F' if y>0 else 'R')
            p=V((x*2.774,y*2.167,h))
            s=socket('Jet'+suffix,p+X*x*.636,X*x,'attitude','Guidance')
            b.box(p,(.687,.728,.668),'ink',.133,.016)
            b.box(p,(.638,.66,.783),'copper',.114,.017)
            b.box(p,(.738,.466,.592),'alloyDark',.127,.014)
            b.box(p+Y*.368*y,(.634,.531,.091),'ivory',.104,.012,f)
            b.box(p+Y*.417*y,(.523,.377,.047),'alloy',.077,.009,f)
            for a in (X*x,Y*y):
                bell(s,p+a*(.636 if abs(a.x)>.5 else .71),a,.183)
            for z in SIDES:
                bell(s,p+Z*.618*z,Z*z,.158)
            for z in SIDES:
                q=p+Z*z*.242
                b.box(q+X*x*.338,(.568,.093,.071),'orange',.013,.005,side(x))
                rail(b,(1.812*x,1.732*y,h),q-X*x*.219,.071,'alloyDark','alloy')
            rail(b,(.961*x,y*1.628,h),p-X*.254*x,.072,'alloy','orange')
            b.pipe([(1.113*x,1.704*y,h-.044),(2.221*x,1.839*y,h-.272),
                    (2.417*x,2.067*y,h-.212),(2.595*x,2.096*y,h-.142)],.043,'brass',.071,8)
            for o in SIDES:
                b.bolt(local(p,f,.212*o,.122,.441),f[2],.029,'titanium')
            # The free edge is an inspection marker visible at night.
            b.box(local(p,f,0,-.24,.397),(.372,.061,.036),'sky' if x==1 else 'amber',.008,.003,f)

def guidance():
    b=Body('Guidance',(1.168,0,11.556),'Guidance')
    # A bracket above the shorter oxygen vessel carries the optical deck.
    for y in SIDES:
        rail(b,(.374,1.539*y,12.43),(2.719,.938*y,11.354),.094,'ivory','armor')
        rail(b,(.292,1.52*y,10.75),(2.11,.777*y,11.219),.094,'alloy')
        rail(b,(.358,1.632*y,11.057),(2.853,.647*y,11.283),.118,'alloyDark','alloy')
    p=V((2.396,0,11.287))
    b.box(p,(1.778,2.144,.302),'ink',.244,.032)
    b.box(p+Z*.132,(1.686,2.037,.167),'alloy',.222,.015)
    b.box(p+Z*.514,(1.379,1.904,.811),'copper',.216,.033)
    b.box(p+Z*.96,(1.621,2.003,.204),'armor',.19,.016)
    for y in SIDES:
        f=facing(y)
        q=p+f[2]*.981+Z*.548
        b.box(q,(1.574,.908,.221),'ivory',.146,.019,f)
        b.box(q+f[2]*.11,(1.457,.817,.117),'alloyDark',.113,.018,f)
        b.box(q+f[2]*.169,(1.323,.687,.049),'black',.101,.012,f)
        for x,r in [(-.268,.283),(.329,.16)]:
            c=q+X*x+f[2]*.187+Z*(.049 if x>0 else 0)
            b.turn(c,f[2],[(-.031,r,'titanium'),(.033,r,'bronze'),(.056,r*.95,'armor'),
                (.105,r*.961,'ink'),(.153,r*.941,'titanium'),(.196,r*.871,'alloyDark'),
                (.201,r*.778,'seal'),(.133,r*.677,'glass'),(.139,r*.632,'glass'),
                (.167,r*.53,'glass'),(.175,r*.218,'glass')],'glass',24)
            ringbolt(b,c+f[2]*.035,f[2],r*.912,8,.014,'alloy')
            b.shaft(c+f[2]*.17+Z*(.198*r)+X*(.131*r),c+f[2]*.18+Z*(.198*r)+X*(.131*r),
                    r*.116,'sky',12)
        b.tag('lidar' if y==1 else 'track',local(q,f,.341*-y,-.222,.197),.373,.071,f)
        ringposts(b,q+f[2]*.112,f,1.377,.742,.026)
        b.pipe([(2.842,.966*y,11.357),(3.241,.822*y,11.371),(3.251,.385*y,11.375),
             (3.263,.356*y,12.106),(2.954,.351*y,12.184)],.041,'alloyDark',.089,9)
    vent(b,(3.088,0,11.786),side(1),.986,.571,5)
    # Side-looking miniature high-gain reflector and feed tripod.
    c=V((2.341,0,12.412))
    b.shaft(c-Z*.132,c+Z*.54,.175,'titanium',18)
    b.turn(c,Z,[(-.078,.491,'titanium'),(.036,.489,'orange'),(.089,.4,'ink'),(.183,.264,'alloy')],'armor',20)
    d=V((.779,.257,.631)).normalized()
    q=V((2.582,.012,12.889))
    hinge(b,q-d*.269,Y,.19)
    b.turn(q,d,[(-.312,.129,'ink'),(-.202,.268,'brass'),(-.114,.354,'alloyDark'),
        (.036,.594,'ivory'),(.216,.837,'bone'),(.298,.927,'orange'),(.322,.924,'titanium'),
        (.319,.87,'ivory'),(.186,.722,'bone'),(.041,.532,'bone'),(-.047,.314,'bone'),
        (-.056,.216,'titanium')],'ivory',36)
    u=d.cross(Y).normalized()
    v=d.cross(u)
    for j in range(3):
        a=RAD*j/3+pi/6
        r=u*cos(a)+v*sin(a)
        b.shaft(q+r*.832+d*.284,q+d*.792+r*.038,.021,'titanium',9)
        b.shaft(q+r*.392-d*.057,q+r*.858+d*.224,.038,'alloy',9)
    b.turn(q,d,[(.667,.077,'seal'),(.736,.12,'brass'),(.81,.113,'ink'),(.941,.062,'titanium')],'alloy',14)
    q=V((1.725,.578,12.271))
    b.turn(q,Z,[(0,.086,'titanium'),(.306,.089,'orange'),(.394,.081,'seal'),(.438,.046,'alloy'),
        (1.171,.034,'amber'),(1.281,.042,'titanium')],'alloy',12)
    # Separate signal lights on the frame just below the nameplate.
    lights=Body('GuidanceLights',(0,1.799,11.281),'Guidance','Show after acquiring the navigation reference.')
    for y in SIDES:
        f=facing(y)
        for x in SIDES:
            q=V((x*.386,y*1.672,11.228))
            b.box(q,(.536,.208,.182),'ink',.036,.009,f)
            b.box(q+f[2]*.091,(.428,.149,.043),'seal',.019,.006,f)
            lights.box(q+f[2]*.118,(.371,.088,.031),'pilot' if x==1 else 'sky',.017,.004,f)
    thrusters(b)


def service_deck(b):
    # Beneath the deck a bright metallic annulus isolates the throat. Recesses
    # between the shoes hold line clamps and the vehicle's four landing lights.
    annulus(b,Z*2.757,Z,2.081,.439,.113,'silver',36)
    annulus(b,Z*2.683,Z,1.726,.083,.054,'alloy',36)
    for j in range(12):
        d=rad(j,12,pi/12)
        p=d*1.898+Z*2.702
        b.box(p,(.163,.439,.106),'rib',.024,.009,frame(d.cross(Z),d))
        b.bolt(p-Z*.058,-Z,.032,'alloy')
    markers=Body('LandingLights',(0,0,2.943),'Keel','Track the shoes on final approach. Dim after touchdown.')
    for x in SIDES:
        for y in SIDES:
            d=V((x,y,0)).normalized()
            t=Z.cross(d)
            p=V((2.372*x,2.003*y,2.907))
            f=frame(t,Z)
            b.box(p,(1.088,.421,.154),'ivory',.072,.014,f)
            b.box(p+d*.071,(.991,.356,.085),'alloy',.058,.012,f)
            b.box(p+d*.118,(.837,.241,.063),'ink',.052,.007,f)
            b.box(p+d*.159,(.619,.155,.044),'obscura',.031,.004,f)
            markers.box(p+d*.186,(.522,.08,.019),'work',.016,.003,f)
            for s in SIDES:
                b.bolt(local(p,f,s*.439,.001,.119),d,.038,'titanium')
            # The diagonal clamp is positively tied into the frame below the
            # upper knuckle. The return line anchors to the silver underside.
            b.box(p-d*.191,(.617,.283,.476),'armor',.051,.018,f)
            q=V((1.932*x,1.591*y,3.269))
            b.turn(q,Z,[(-.187,.228,'titanium'),(.033,.227,'orange'),(.102,.197,'alloyDark'),
                (.125,.161,'seal'),(.165,.133,'alloy')],'armor',16)
            b.pipe([q-Z*.192,q-d*.184-Z*.673,q-d*.612-Z*.726,q-d*.716-Z*.581],.041,'bronze',.119,9)
            b.box((x*1.192,y*2.195,3.278),(.649,.349,.274),'rib',.065,.012)
            b.box((x*1.19,y*2.192,3.447),(.584,.271,.081),'armor',.037,.007)
            ringposts(b,V((x*1.19,y*2.192,3.482)),PLAN,.487,.171,.025)
    for y in SIDES:
        f=facing(y)
        q=V((0,y*2.527,2.913))
        b.box(q,(2.604,.272,.108),'alloyDark',.062,.012,f)
        b.tag('bell',local(q,f,.313,0,.056),.698,.134,f)
        b.tag('bands',local(q,f,-.428,0,.056),.613,.119,f)
        ringposts(b,q+f[2]*.056,f,2.359,.158,.019)


def alignment():
    p=V((-1.402,.913,13.701))
    sight=socket('AlignmentCamera',p,V((1.402,-.913,4.019)).normalized(),'camera','Adapter')
    # The lens sits clear of the ring when fully extended and cannot impinge
    # on the receiver dogs. The view is slightly canted toward the target.
    u=V((1.402,-.913,4.019)).normalized()
    q=p-u*.264
    sight.turn(q,u,[(-.129,.113,'ink'),(-.038,.126,'alloy'),(0,.15,'orange'),(.042,.146,'titanium'),
                  (.079,.148,'ivory'),(.127,.133,'alloyDark'),(.178,.125,'titanium'),
                  (.21,.119,'seal'),(.22,.111,'ink'),(.218,.086,'black'),(.177,.076,'glass'),
                  (.184,.063,'glass'),(.203,.037,'glass')],'glass',20)
    a=q-Z*.206
    sight.box(a,(.331,.379,.367),'armor',.062,.01)
    sight.box(a+Z*.029,(.361,.311,.193),'ivory',.033,.009)
    sight.tag('guide',a+Y*.191,.259,.061,FRONT)
    for y in SIDES:
        end=V((-.916,.732+.131*y,12.846))
        sight.turn(end,Z,[(0,.132,'titanium'),(.092,.123,'alloyDark'),(.118,.081,'orange')],'alloy',12)
        rail(sight,end,a+Y*.101*y,.053,'alloyDark','alloy')
        hinge(sight,a+Y*.179*y,Y*y,.066)
    sight.pipe([(-.873,.613,13.142),(-1.141,.789,13.181),
                (-1.392,.871,13.049),a],.036,'black',.093,8)

def build():
    # Batch the static steel and varnish by stage. Mechanisms, contact parts
    # and optical targets remain separately addressable sibling meshes.
    b=keel()
    service_deck(b)
    bay(b)
    service(b)
    spine(b)
    gauges(b)
    exchanger(engine())
    tanks()
    transfer()
    adapter()
    alignment()
    guidance()
