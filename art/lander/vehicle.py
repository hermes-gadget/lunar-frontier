"""Shearwater dry structure. Axial cargo spine, armored nacelles and utility pods."""
from tooling import *
from undercarriage import undercarriage

def loft_y(g,stations,m):
    """Machined shoulder or variable-section hull, proceeding toward the bow.
    Each station is (y,x,z,width,height,top chamfer,bottom chamfer[,material]).
    """
    b=g.target()
    # Each cross section has normal -Y. Build the surfaces from bow to stern.
    sections=list(reversed(stations))
    rows=[]
    for y,x,z,w,h,t,k,*_ in sections:
        rows.append([V((x+dx,y,z+dz)) for dx,dz in arch(w,h,t,k)])
    base=b.add([p for row in rows for p in row])
    b.face(range(base+7,base-1,-1),sections[0][7] if len(sections[0])>7 else m)
    for j in range(len(rows)-1):
        i0=base+8*j
        color=sections[j][7] if len(sections[j])>7 else m
        for i in range(8):
            a=i0+i
            c=i0+(i+1)%8
            b.face((a,c,c+8,a+8),color)
    b.face(range(base+8*(len(rows)-1),base+8*len(rows)),m)

def backbone():
    b=Batch('Keel')
    b.box((0,-.513,2.013),(4.812,11.347,.567),'armor',.692,.049)
    b.box((0,-.526,1.764),(4.136,11.14,.376),'ink',.811,.034)
    b.box((0,-.306,1.554),(2.728,10.006,.177),'titanium',.514,.022)
    for i in range(7):
        y=-4.533+i*1.386
        b.box((0,y,1.471),(2.276,1.312,.138),'copper',.162,.035)
        for s in (-1,1):
            b.box((1.174*s,y,1.443),(.036,1.192,.075),'ink',.01,.006)
            b.box((2.086*s,y,1.668),(.384,.121,.28),'armor',.041,.015)
    for s in (-1,1):
        b.box((3.09*s,-.872,2.411),(2.475,9.88,.571),'ink',.312,.035)
        b.box((3.182*s,-.736,2.174),(2.252,9.507,.31),'armor',.229,.024)
        b.box((4.286*s,-.778,2.464),(.168,9.47,.448),'titanium',.042,.019)
        for i in range(5):
            y=-4.56+i*1.878
            b.box((4.345*s,y,2.433),(1.792,.351,.127),'ink',.047,.011,side(s))
            for j in range(4):
                b.box((4.418*s,y+(j-1.5)*.405,2.437),(.347,.229,.064),'armor',.034,.009,side(s))
                b.bolt((4.458*s,y+(j-1.5)*.405,2.434),X*s,.039,'alloy')
            b.box((4.437*s,y,2.581),(.055,1.269,.033),'orange',.013,.004)
            b.box((3.273*s,y,2.033),(2.073,.142,.17),'titanium',.053,.017)
        b.pipe([(1.487*s,-5.725,2.045),(1.488*s,-5.321,1.539),(1.488*s,4.299,1.54),(1.484*s,4.541,1.849)],.074,'brass',.152)
        for y in (-4.854,-3.269,-1.682,-.095,1.492,3.079,4.391):
            b.shaft((1.484*s,y-.07,1.539),(1.484*s,y+.07,1.539),.101,'ink',12)
        for t in (-1,1):
            # Inclined trunnion gusset and load path into the pressure keel.
            if s==1 and t==-1:
                # The rear trunnion sits outboard of both cargo envelopes.
                p=V((4.939,-3.33,2.50))
                for y in (-3.93,-2.73):
                    b.beam(p,(4.284,y,2.446),.214,.246,'titanium',.022)
                    b.beam((4.288,y,2.275),(4.944,-3.33,2.267),.204,.186,'ink',.022)
                continue
            p=V((4.019*s,3.044*t,3.218))
            b.beam(p,(2.236*s,3.977*t,2.339),.263,.26,'alloy',.025)
            b.beam(p,(2.211*s,1.282*t,2.339),.214,.231,'titanium',.023)
            b.beam(p,(3.063*s,2.708*t,2.442),.222,.218,'titanium',.016)
    # Rear armored bustle around FCS and electrical bus.
    loft_y(b,[(-6.28,0,3.204,3.463,2.487,.56,.45),(-6.206,0,3.219,3.609,2.668,.59,.47),
        (-5.517,0,3.514,4.351,3.283,.771,.545),(-3.38,0,3.844,4.719,3.645,.764,.523)],'ink')
    b.prism((0,-6.251,3.188),arch(3.36,2.373,.467,.537),.18,'ivory',INSIDE,.026)
    b.prism((0,-6.371,3.474),arch(2.814,1.214,.192,.143),.159,'armor',INSIDE,.022)
    b.box((0,-6.464,3.479),(2.546,.939,.097),'black',.135,.011,INSIDE)
    for s in (-1,1):
        for i in range(9):
            b.box((.64*s,-6.554,3.114+i*.089),(1.122,.034,.123),'titanium',.011,.005,INSIDE)
        b.box((s*1.27,-6.55,3.471),(.055,.342,.032),'amber',.011,.004,INSIDE)
        b.box((s*1.011,-6.394,2.682),(.619,.251,.188),'ink',.07,.014,INSIDE)
        b.tag('nozzle',(s*1.011,-6.492,2.68),.493,.098,INSIDE)
        b.pipe([(s*1.321,-6.301,2.854),(s*1.36,-6.606,2.868),(s*1.364,-6.623,3.861),(s*1.348,-6.328,3.961)],.045,'orange',.126,12)
    b.tag('shipb',(0,-6.345,2.723),1.19,.138,INSIDE)
    b.tag('cargob',(0,-6.345,2.521),.923,.069,INSIDE)

def carapace():
    b=Batch('Carapace')
    # Broad, lapped crown plates and yaw reference stripe.
    for i,y in enumerate((-4.492,-2.53,-.571,1.388,3.347)):
        z=5.725 if i else 5.371
        f=PLAN if i else frame(X,(0,1,.316))
        b.box((0,y,z),(3.156,1.934,.174),'ivory' if i!=1 else 'mist',.141,.032,f)
        b.box((0,y,z+.072),(1.798,1.703,.114),'ink',.133,.022,f)
        if i in (1,3):
            for j in range(10):
                b.box((0,y+(j-4.5)*.139,z+.149),(1.528,.092,.078),'armor',.023,.012,f)
        else:
            b.box((0,y,z+.155),(1.683,1.6,.106),'bone',.116,.026,f)
            b.tag('wingb' if i==2 else ('07b' if i==4 else 'service'),
                  local((0,y,z+.155),f,0,0,.057),.938,.703 if i else .168,f)
        for s in (-1,1):
            p=V((2.056*s,y,z-.48))
            f1=frame(X*.707+Z*(-.707*s),Y)
            if not i: p+=Z*.072
            b.box(p,(1.192,1.908,.191),'ivory' if i!=3 else 'mist',.101,.026,f1)
            b.box(local(p,f1,s*.39,0,.105),(.066,1.707,.029),'ink',.024,.004,f1)
            for j in (-1,1):
                b.bolt(local(p,f1,-.393*s,.792*j,.099),f1[2],.038,'titanium',True)
            if i in (2,4):
                b.box(local(p,f1,0,0,.113),(.526,1.014,.083),'ink',.057,.012,f1)
                for j in range(7):
                    b.box(local(p,f1,0,.118*(j-3),.153),(.439,.048,.072),'armor',.015,.009,f1)
    for s in (-1,1):
        b.shaft((s*1.297,-3.473,5.879),(s*1.297,4.101,5.879),.058,'titanium',16)
        for j in range(5):
            b.box((s*1.295,-3.244+1.768*j,5.851),(.222,.104,.204),'ink',.023,.009)
        # A full-height ring protects the door cassette and the cabling behind it.
        p=V((s*2.179,4.91,3.918))
        b.box((2.179*s,4.625,3.918),(.695,.497,2.031),'ink',.123,.033)
        b.box((2.179*s,5.332,3.918),(.695,.237,2.031),'ink',.058,.023)
        b.box((2.381*s,5.383,3.848),(.438,.337,1.955),'ivory',.082,.024)
        b.box((2.533*s,5.098,3.848),(.133,.791,1.949),'armor',.046,.012)
        b.box((2.353*s,5.564,3.964),(.337,1.144,.077),'armor',.07,.012,FRONT)
        b.box((2.353*s,5.61,4.112),(.232,.697,.047),'black',.054,.009,FRONT)
        for j in range(4):
            b.box((2.353*s,5.64,3.875+.148*j),(.14,.084,.035),'lamp' if j>1 else 'titanium',.02,.004,FRONT)
        b.pipe([(2.386*s,5.445,2.932),(2.386*s,5.628,2.932),(2.386*s,5.628,3.348),(2.386*s,5.451,3.348)],.041,'orange')
    # Navigation visor. The dark central recess is a lidar bay with real optics.
    loft_y(b,[(4.002,0,5.605,3.368,.554,.2,.161),(4.63,0,5.629,4.088,.767,.264,.234),
              (5.302,0,5.62,3.785,.649,.184,.146),(5.702,0,5.559,3.416,.404,.137,.098)],'ivory')
    loft_y(b,[(4.393,0,5.982,2.771,.151,.065,.049),(5.076,0,6.044,2.768,.131,.045,.046),
              (5.64,0,5.873,2.364,.126,.04,.041)],'mist')
    b.box((0,5.650,5.643),(2.86,.324,.224),'ink',.079,.018,FRONT)
    b.box((0,5.776,5.648),(2.558,.247,.091),'glass',.062,.011,FRONT)
    for s in (-1,1):
        b.box((.969*s,5.841,5.662),(.53,.082,.051),'tube',.016,.006,FRONT)
        for i in range(2):
            x=(.135+i*.312)*s
            b.turn((x,5.815,5.665),Y,[(0,.122),(.062,.113,'chrome'),(.074,.112,'black'),(.084,.082,'glass'),(.093,.068,'glass')],'titanium',18)
            b.shaft((x-.026,5.907,5.69),(x-.026,5.911,5.69),.011,'pilot',10)
        # Cheek flares bind outboard equipment modules to the central vehicle.
        b.prism((s*2.128,4.899,5.305),[(-.687,-.276),(-.59,.314),(.516,.44),(.596,.091),(.439,-.23)],
                .569,'mist',side(s),.022)

def thrusters(b,base,n):
    # Three small reaction nozzles in a single canted nest.
    u,v,f=n
    b.box(base,(.666,.452,.362),'armor',.083,.021,n)
    for i in range(3):
        angle=i*pi*2/3
        off=(u*cos(angle)*.176+v*sin(angle)*.114)
        p=V(base)+off
        axis=(f+off*1.6).normalized()
        b.turn(p,axis,[(.132,.079,'ink'),(.204,.066,'titanium'),(.334,.099,'alloy'),
            (.348,.106,'alloy'),(.352,.083,'seal'),(.226,.041,'seal')],'ink',16)

def sponson(s):
    b=Batch('ObservationPod' if s<0 else 'SurveyPod')
    xc=3.324*s
    start=.721 if s>0 else .424
    loft_y(b,[(start,xc,3.840,1.689,2.308,.371,.265),(start+.207,xc,3.88,1.982,2.601,.368,.417),
      (3.342,xc,3.916,2.107,2.603,.34,.436),(4.083,xc,3.757,2.018,2.361,.377,.373),
      (4.522,xc,3.544,1.673,1.934,.317,.282)],'ink')
    # Upper shell built from separate nonparallel chines.
    loft_y(b,[(start-.017,xc,4.958,1.721,.642,.211,.136),(start+.223,xc,5.004,2.064,.829,.279,.138),
      (2.356,xc,5.019,2.192,.871,.294,.168),(2.583,xc,4.961,2.131,.769,.255,.132)],'ivory')
    loft_y(b,[(2.615,xc,4.943,2.142,.763,.247,.159),(3.254,xc,4.866,2.161,.741,.256,.156),
      (4.412,xc,4.543,1.973,.642,.204,.111),(4.767,xc,4.363,1.758,.471,.151,.123)],'ivory' if s>0 else 'orange')
    b.prism((xc,4.536,3.71),arch(1.832,1.287,.243,.217),.222,'titanium',FRONT,.021)
    b.prism((xc,4.635,3.797),arch(1.732,1.05,.183,.171),.169,'black',FRONT,.018)
    b.prism((xc,4.721,3.847),arch(1.543,.699,.133,.109),.038,'glass',FRONT,.008)
    # Survey array beneath a lip. Deliberately offset the optics port and drive.
    for k in range(2):
        x=xc+(.388-.768*k)*s
        if k==0 or s<0:
            b.turn((x,4.729,3.818),Y,[(0,.283),(.063,.28,'alloy'),(.086,.254,'ink'),(.103,.217,'glass'),(.117,.155,'glass')],'armor',24)
            b.shaft((x-.051,4.837,3.901),(x-.051,4.852,3.901),.044,'pilot' if k else 'titanium',12)
        else:
            b.box((x,4.749,3.801),(.688,.418,.077),'armor',.072,.009,FRONT)
            for j in range(3):
                b.box((x,4.79,3.695+.109*j),(.57,.061,.034),'lamp',.018,.004,FRONT)
    b.box((xc,4.606,3.064),(1.571,.463,.233),'ivory',.126,.023,FRONT)
    b.box((xc+s*.199,4.713,3.086),(.741,.177,.116),'black',.049,.008,FRONT)
    for j in range(5):
        b.box((xc+s*.199+(j-2)*.127,4.777,3.083),(.068,.116,.016),'titanium',.018,.004,FRONT)
    b.tag('cam',(xc-s*.486,4.728,3.068),.338,.07,FRONT)
    b.pipe([(xc-s*.561,4.531,2.961),(xc-s*.561,4.89,2.961),(xc+s*.616,4.89,2.961),(xc+s*.616,4.537,2.961)],.041,'orange',.086,12)
    b.tag('shipb' if s>0 else 'shipw',(xc,4.771,4.385),1.036,.118,FRONT)
    f=side(s)
    # Broad unbroken ID plate and blade-like bright upper registration.
    b.prism((4.373*s,1.832,3.803),[(-.983,-.603),(-.553,-.904),(.297,-.904),(.932,-.076),(.932,.685),(-.78,.685),(-.983,.458)],
            .169,'bone',f,.022)
    b.box((4.367*s,1.746,4.553),(1.944,.073,.136),'orange',.024,.006,f)
    for i in range(2):
        b.bolt((4.462*s,1.838+s*.736*(i*2-1),4.344),f[2],.034,'titanium',True)
    b.box((4.355*s,3.32,4.119),(1.162,.692,.162),'mist',.095,.015,f)
    b.box((4.447*s,3.32,4.177),(.972,.412,.11),'seal',.073,.011,f)
    for i in range(7):
        b.box((4.501*s,3.32+.119*(i-3),4.173),(.052,.336,.102),'armor',.018,.006,f)
    b.box((xc,1.634,5.424),(1.166,1.167,.152),'ink',.105,.017)
    b.box((xc,1.634,5.511),(.884,.878,.084),'mist',.079,.017)
    b.tag('service',(xc,1.634,5.56),.618,.117)
    thrusters(b,(4.324*s,3.903,3.451),side(s))

def tanks():
    b=Batch('CryogenicBay')
    # Long wrapped tanks are offset and vertically paired on the port side.
    for i in range(2):
        x=-3.419+.094*i
        z=3.304+i*1.346
        p=V((x,-5.416+.213*i,z))
        axial=[(.013,.123),(.057,.279),(.135,.421),(.255,.538),(.403,.637),(.581,.681),(.772,.701),
               (4.841,.701),(5.054,.684),(5.201,.641),(5.36,.548),(5.489,.428),(5.573,.262),(5.623,.117)]
        b.turn(p,Y,axial,'copper' if i else 'silver',28)
        for j in range(4):
            y=.793+j*1.268
            b.turn(p+Y*y,Y,[(-.121,.697,'seal'),(-.085,.734,'alloy'),(-.067,.751,'ink'),(.067,.751,'titanium'),
                   (.078,.734,'seal'),(.117,.696,'ink')],'ink',28,True,False)
            b.box((x-.744,p.y+y,z),(.151,.256,.087),'titanium',.031,.009,side(-1))
            b.bolt((x-.792,p.y+y,z),-X,.043,'alloy',True)
        b.turn(p,-Y,[(-.071,.183),(.05,.173,'brass'),(.156,.164,'titanium'),(.213,.103,'armor'),(.258,.095)],'ink',18)
        b.pipe([p-Y*.198,p-Y*.425,p-Y*.497+X*.523,p-Y*.469+X*1.398,p+X*1.656],.079,'alloy',.179,12)
        b.pipe([p-Y*.118,p-Y*.265,p-Y*.328-X*.445,p+Y*.111-X*.82,p+Y*5.524-X*.82,p+Y*5.615],
               .039,'brass' if i else 'orange',.265,10)
    for j in range(3):
        y=-4.726+j*2.276
        b.box((-3.35,y,5.331),(1.976,.231,.194),'armor',.06,.02)
        b.beam((-4.431,y,2.505),(-4.228,y,5.316),.174,.181,'ivory',.018)
        for z in (2.925,4.124,5.09):
            b.bolt((-4.434+(z-2.505)*.071,y,z),-X,.052,'ink',True)
    for y in (-3.548,-1.246):
        b.box((-3.53,y,5.425),(1.842,2.025,.168),'ivory',.219,.021)
        b.box((-3.53,y,5.533),(1.336,1.864,.086),'ink',.164,.014)
        for i in range(12):
            b.box((-3.53,y+(i-5.5)*.131,5.585),(1.117,.061,.053),'armor',.015,.009)
    # Port frost guards and connection placards.
    for i in range(2):
        z=3.32+i*1.348
        b.box((-4.288,-1.383,z),(.933,.514,.12),'mist',.089,.012,side(-1))
        b.tag('cryo' if i==0 else 'fuel',(-4.351,-1.37,z+.086),.723,.141,side(-1))
        b.tag('frozen',(-4.351,-1.37,z-.116),.371,.151,side(-1))
    b.pipe([(-4.031,-5.152,3.29),(-4.603,-5.152,3.29),(-4.603,-5.152,4.703),(-4.031,-5.152,4.703)],.048,'orange',.182,12)

def exterior():
    backbone()
    carapace()
    sponson(1)
    sponson(-1)
    tanks()
    from thermal import thermal_pass
    thermal_pass()
    undercarriage()
    from handling import payload
    payload()
