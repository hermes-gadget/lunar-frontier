"""Open spring wheels, segmented ceramic guards and articulated running gear."""
from math import pi, tau, radians, sin, cos
from geometry import (V, X,Y,Z,O, panel, prism, shell, cyl, ring, rod, tube, curve,
                      beam, bezel, annulus, bolt, lathe, batch, empty)
import geometry as g


def strip(sections, mat):
    """Swept quadrilateral strip. Sections contain centre, half-width, half-height."""
    shell([[p-u-v,p+u-v,p+u+v,p-u+v] for p,u,v in sections], mat, smooth=True)


def spring_wheel(center, s):
    n=X*s
    def rad(a):
        return Y*cos(a)+Z*(s*sin(a))
    def tan(a):
        return Z*(s*cos(a))-Y*sin(a)
    def at(a, radius, depth):
        return center+rad(a)*radius+n*depth

    # Inner in-wheel motor and fluted casing with a real bore through the outboard rim.
    lathe(center,n,[(-.245,.108),(-.198,.156),(-.11,.175),(.074,.175),
          (.113,.205),(.161,.205),(.171,.185),(.193,.153)],
          'Gunmetal',48)
    lathe(center,n,[(-.193,.298),(-.19,.344),(-.176,.354),
          (.168,.354),(.182,.344),(.189,.306),(.181,.296),(-.171,.296)],
          'Gunmetal',64,closed=True)
    for j in (-1,1):
        lip=center+n*(.189*j)
        annulus(lip,n,.355,.322,.032,'Titanium',64)
        ring(lip+n*.016*j,n,.346,.009,'Nickel',60,6)
        ring(lip-n*.012*j,n,.322,.006,'Seal',60,6)
    for i in range(12):
        a=tau*i/12
        # Each cast spoke is an angled dogbone, leaving triangular cooling windows.
        strip([(at(a-.02,.164,.119),tan(a)*.039,n*.049),
               (at(a+.036,.215,.121),tan(a)*.027,n*.047),
               (at(a+.116,.286,.129),tan(a+.115)*.031,n*.035),
               (at(a+.134,.32,.134),tan(a+.125)*.055,n*.047)],'Bone')
        strip([(at(a,.19,.168),tan(a)*.014,n*.0015),
               (at(a+.11,.286,.165),tan(a+.11)*.011,n*.0015)],'Gunmetal')
        strip([(at(a,.151,-.139),tan(a)*.014,n*.037),
               (at(a-.165,.319,-.162),tan(a-.165)*.03,n*.032)],'Titanium')
        bolt(at(a+.126,.33,.208),n,.012,'Graphite')
        cyl(at(a-.135,.333,.206),n,.0125,.004,'Seal',10,0)
    cyl(center+n*.18,n,.181,.044,'Graphite',48)
    lathe(center,n,[(.203,.168),(.212,.168),(.215,.157),(.215,.121),
                      (.244,.117),(.256,.106),(.256,.101)],'Titanium',40)
    ring(center+n*.228,n,.118,.008,'Seal',40,6)
    for i in range(10):
        a=tau*i/10
        cyl(at(a,.141,.216),n,.016,.004,'Gunmetal',10,0)
        bolt(at(a,.141,.219),n,.010,'Nickel')
    cyl(center+n*.26,n,.106,.025,'Gunmetal',12)
    cyl(center+n*.277,n,.083,.019,'Amber',12)
    annulus(center+n*.289,n,.069,.049,.01,'Seal',24)
    cyl(center+n*.29,n,.045,.016,'Titanium',8)
    for i in range(4):
        a=pi*i*.5+.42
        bolt(at(a,.079,.286),n,.006,'Graphite')

    # Thin hoop supports the flexible tread. The sidewalls are deliberately open.
    lathe(center,n,[(-.211,.535),(-.211,.552),(-.165,.571),(.164,.571),
          (.211,.552),(.211,.535),(.154,.541),(-.152,.541)],
          'Graphite',72,closed=True)
    for depth in (-.213,.213):
        annulus(center+n*depth,n,.571,.535,.018,'Ceramet',72)
        ring(center+n*depth,n,.545,.010,'Titanium',72,6)
    # Offset pairs of spring steel leaf assemblies at the outboard bead.
    for i in range(32):
        a=i*tau/32
        for j in (-1,1):
            for weave in (-1,1):
                depth=.176 if weave==1 else .119
                path=[]
                for k in range(6):
                    t=k/5
                    t0 = a+weave*(.014+.144*t+.041*sin(pi*t))
                    thick=(.019-.010*sin(pi*t))
                    d=(depth+(.016+.036*(weave==1))*sin(pi*t))*j
                    path.append((at(t0,.348+t*.197,d),tan(t0)*thick,n*.021))
                strip(path,'SpringMesh' if weave==1 else 'Gunmetal')
        # Reinforced paired cleats; each tread wraps over the shoulder.
        for j in (-1,1):
            sign = j*s
            cleat=[]
            for k,(depth,r0,offset) in enumerate(((0,.599,0),(.134,.599,-.056),
                    (.192,.586,-.073),(.227,.568,-.075))):
                angle=a+offset*s
                cleat.append((at(angle,r0,j*depth),rad(angle)*.026,
                              tan(angle)*(.024 if k<3 else .020)*sign*s))
            strip(cleat,'Ceramet' if i%4 else 'Titanium')
            if g.REV>1:
                for off in (.039,.12):
                    ang=a-.056*off/.134*s
                    cyl(at(ang,.6255,j*off),rad(ang),.008,.002,'Graphite',6,0)
        # Perforated clamp, fastener and registration mark on the side lug.
        panel(at(a-.074*s,.558,.227),n,.045,.063,.012,
              'Amber' if i%8==0 else 'Gunmetal',.008,0,rad(a-.074*s),seg=1)
        bolt(at(a-.074*s,.561,.233),n,.009,'Nickel')
        if g.REV >= 2:
            # Crossing strands on the flexible barrel between the grousers.
            for direction in (-1,1):
                path=[]
                for j in range(7):
                    t=j/6
                    angle=a+direction*(t-.5)*.25
                    path.append(at(angle,.577-.004*cos(t*tau),.33*(t-.5)))
                tube(path,.0044,'SpringMesh',5)
    for i in range(6):
        a=tau*i/6
        for shift in [-.014,0,.014]:
            rod(at(a,.294,shift),at(a,.17,shift+.01),.009,'Copper',8,0)


def fender(center,s):
    n=X*s
    # Partial deflectors leave the top shoulder, fasteners and wheel carrier visible.
    def d(a):
        return Z*cos(a)+Y*sin(a)
    def point(a,r,x):
        return center+n*x+d(a)*r
    for j, (start,end) in enumerate([(-48,-20),(-17,14),(17,43)]):
        t0=radians(start)
        t1=radians(end)
        contour=[]
        for k in range(10):
            t=t0+(t1-t0)*k/9
            # n cross -d gives +Y for the starboard wheel.
            contour.append((point(t,.711,-.044),n*.205,-s*d(t)*.011))
        strip(contour,'Bone' if j==1 else 'Ceramic')
        for side in (-1,1):
            xx=-.044+side*.203
            tube([point(t0+(t1-t0)*k/9,.716,xx) for k in range(10)],
                .009,'Gunmetal',8)
            for t in (t0+.058,t1-.058):
                bolt(point(t,.722,xx-side*.034),d(t),.011,'Graphite')
        for t in (t0,t1):
            rod(point(t,.701,-.245),point(t,.701,.16),.013,'Titanium',8)
        if j==1:
            for a in (-.117,.057):
                rod(point(a,.726,-.174),point(a,.726,.093),.008,'Bone',8)
        if j==2:
            panel(point(t1-.069,.725,.025),d(t1-.069),.193,.045,.006,
                  'Amber',.004,0,up=d(t1-.069).cross(X),seg=1)
    for x in (-.235,.107):
        tube([point(radians(a),.682,x) for a in range(-51,49,4)],.013,'Titanium',8)
    for a in (-.58,.515):
        rod(point(a,.258,-.295),point(a,.696,-.234),.032,'Gunmetal')
        cyl(point(a,.644,-.24),n,.052,.071,'Titanium',12)
        rod(point(a,.677,-.256),point(a,.68,.151),.017,'Graphite',8)
    # Grounded knuckle sits above the axle, behind the steering flange.
    cyl(center-n*.275,n,.194,.117,'Titanium',24)
    cyl(center-n*.294,Z,.118,.508,'Gunmetal',16)
    for i in (-1,1):
        rod(center-n*.291+Z*.194,point(i*.625,.683,-.24),.024,'Amber',10)


def chassis(root,cx,cy,cz):
    with batch("CentralKeel",root):
        panel((0,-.064,.778),Z,1.342,4.79,.283,'Gunmetal',.16,.032)
        panel((0,-.64,.93),Z,1.752,3.856,.194,'Graphite',.124,.026)
        for s in (-1,1):
            n=X*s
            panel((s*.672,-.066,.676),n,4.464,.219,.1,'Titanium',.042,.008)
            panel((s*.738,-1.07,.717),n,.788,.418,.199,'Graphite',.058,.015)
            panel((s*.855,-1.07,.713),n,.728,.345,.054,'MLI',.04,.008)
            for k in range(5):
                panel((s*.891,-1.34+k*.138,.715),n,.031,.345,.027,'Titanium',.005,.001)
            for z,r,mat in ((.812,.024,'Amber'),(.752,.019,'Seal'),(.862,.023,'Nickel')):
                rod((s*.882,-2.489,z),(s*.882,2.165,z),r,mat)
                for i in range(8):
                    cyl((s*.882,-2.3+.60*i,z),Y,r+.006,.032,'Gunmetal',10,0)

    for s,tag in [(-1,'L'),(1,'R')]:
        n=s*X
        for y0,idx in ((cy,'F'),(0,'M'),(-cy,'R')):
            key=idx+tag
            p=V((cx*s,y0,cz))
            arm=empty("Wishbone_"+key,root,(s*.70,y0,.685))
            with batch("PinnedLinks_"+key,arm):
                for direction in (-1,1):
                    dy=direction*Y
                    root_p=V((s*.71,y0,.649))
                    out=p-n*.279
                    for height in (-1,1):
                        a=root_p+dy*.348+Z*(.145*height)
                        b=out+dy*.065+Z*(.132*height)
                        beam(a,b,.087,.084,'Bone',Z,.018,.006)
                        beam(a+n*.054+Z*.041,b+Z*.041,.047,.018,'Titanium',Z,.008,.002)
                        for pt in (a,b):
                            cyl(pt,Y,.091,.131,'Gunmetal',16,.006)
                            cyl(pt+dy*.062,Y,.063,.055,'Titanium',16)
                            bolt(pt+dy*.089,dy,.031,'Graphite')
                    # Damper bodies, dust wipers and high-vis jam collars.
                    bottom=out-n*.074+dy*.129-Z*.12
                    top=V((s*1.16,y0+direction*.39,1.053))
                    delta=top-bottom
                    rod(bottom,top,.035,'Nickel')
                    rod(bottom+delta*.33,top,.057,'Gunmetal')
                    rod(bottom+delta*.37,bottom+delta*.92,.061,'Amber')
                    for i in range(4):
                        cyl(bottom+delta*(.32+.05*i),delta,.066,.013,'Titanium',12,0)
                    for pt in (top,bottom):
                        cyl(pt,n,.079,.11,'Gunmetal',16,.003)
                        cyl(pt+n*.055,n,.051,.026,'Titanium',16)
                        bolt(pt+n*.069,n,.022,'Seal')
                    # Knuckle to chassis flexible service umbilical.
                    curve([root_p+dy*.231,root_p+dy*.611+n*.255+Z*.38,
                            out+dy*.441+Z*.129,out+Z*.105],.017,'Amber',8)
                rod((s*.625,y0,cz),p-n*.227,.092,'Gunmetal',16)
                for j in range(6):
                    cyl(p-n*(.34+.034*j),n,.114,.018,'Seal',20)
                for j in range(2):
                    pt=p-n*(.58+.16*j)
                    cyl(pt,n,.109,.063,'Titanium',18)
                    ring(pt,n,.111,.008,'Amber',20,6)
        # Visible external bell cranks in the wide openings between axles.
        with batch("Bogie_Flange_"+tag,root):
            for j in (-1,1):
                middle=V((s*1.057,j*.907,.781))
                if j==1 and s==-1:
                    continue
                top=middle+Z*.29
                beam(middle,top,.19,.117,'Graphite',Y,.038,.008)
                for k in (-1,1):
                    end=V((s*1.206,j*.907+k*.563,.487))
                    beam(middle,end,.148,.092,'Bone',n,.028,.008)
                    beam(middle+n*.056,end+n*.056,.072,.021,'Gunmetal',n,.022,.003)
                    for pt in (end,):
                        cyl(pt,n,.103,.175,'Gunmetal',16,.009)
                        cyl(pt+n*.086,n,.071,.039,'Titanium',12)
                        bolt(pt+n*.105,n,.039,'Graphite')
                cyl(middle,n,.197,.221,'Gunmetal',24,.008)
                cyl(middle+n*.117,n,.156,.074,'Titanium',20,.007)
                cyl(middle+n*.16,n,.103,.038,'Amber',12)
                for q in range(8):
                    a=tau*q/8
                    bolt(middle+n*.156+(Y*cos(a)+Z*sin(a))*.129,n,.014,'Seal')
                cyl(middle+n*.183,n,.056,.03,'Seal',8)
