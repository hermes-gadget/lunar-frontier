"""Eight sealed final drives under four independent walking beams."""
import bpy
from math import sin, cos, tau, pi
from geometry import (V, X,Y,Z,O, empty,batch,duplicate,prism,poly,panel,cyl,beam,bolt,
                      ring,tube,curve,rod,annulus,lathe,shell,bezel)
import geometry as g
from insignia import ink,code,mark,text,hazard

R=.694
TRACK=1.714
AXLES=(2.61,.87,-.87,-2.61)


def swept(parts,mat):
    shell([[p-a-b,p+a-b,p+a+b,p-a+b] for p,a,b in parts],mat,smooth=True)


def wheel(c,side):
    n=X*side
    def d(t):return Y*cos(t)+Z*(side*sin(t))
    def u(t):return Z*(side*cos(t))-Y*sin(t)
    def pos(t,r,x):return c+d(t)*r+n*x
    # Vacuum wheel with paired tread drums, deep chamfered shoulders and a sealed hub.
    lathe(c,n,[(-.308,.44),(-.321,.508),(-.297,.586),(-.243,.624),(.244,.624),
               (.303,.591),(.322,.504),(.312,.447),(.242,.413),(-.242,.413)],
               'Carbon',56,closed=True)
    lathe(c,n,[(-.32,.138),(-.251,.291),(-.21,.431),(.225,.43),(.28,.334),
               (.308,.25)],'Gunmetal',48)
    for k in (-1,1):
        annulus(c+n*(.306*k),n,.483,.409,.057,'Titanium',48)
        ring(c+n*(.329*k),n,.455,.014,'Iron',48,8)
    for i in range(30):
        t=i*tau/30
        # Diagonal paired cleat with a forked heel to eject fines.
        for k in (-1,1):
            sections=[]
            for dep,rad,ang,width in [(.011,.663,.041,.042),(.145,.663,.013,.041),
                    (.252,.655,-.034,.036),(.317,.591,-.06,.029)]:
                q=t+ang*side
                sections.append((pos(q,rad,dep*k),d(q)*.03,u(q)*width*k))
            swept(sections,'Dust' if i%5 else 'Titanium')
        rod(pos(t,.467,.329),pos(t-side*.063,.594,.309),.033,'Iron',8,0)
    for j in range(8):
        a=j*tau/8
        swept([(pos(a,.186,.287),u(a)*.068,n*.042),
               (pos(a+.084,.283,.284),u(a+.084)*.044,n*.037),
               (pos(a+.14,.418,.279),u(a+.14)*.077,n*.029)],'Titanium' if j%4 else 'Ochre')
        bolt(pos(a+.14,.396,.316),n,.018,'Seal')
    cyl(c+n*.306,n,.234,.095,'Titanium',32,.009)
    annulus(c+n*.367,n,.207,.137,.051,'Carbon',32)
    cyl(c+n*.388,n,.138,.038,'Ochre',12,.005)
    cyl(c+n*.410,n,.073,.019,'Seal',8)
    for j in range(8):
        bolt(pos(j*tau/8,.172,.396),n,.016,'Nickel')


    if g.REV<2:
        return
    # Fluted hub obscures the axle seal while leaving the inspection windows open.
    ring(c+n*.405,n,.135,.009,'Nickel',36,6)
    for rad,depth,mat in ((.336,.287,'Iron'),(.428,.335,'Carbon'),(.482,.326,'Titanium')):
        ring(c+n*depth,n,rad,.008,mat,44,6)
    for k in range(8):
        angle=tau*k/8
        q=pos(angle,.176,.415)
        cyl(q,n,.026,.013,'Iron',12,0)
        bolt(q+n*.008,n,.015,'Nickel')
        for j in (-.10,0,.10):
            t=angle+.454+j
            # Machined radial cooling slots in the reduction housing.
            panel(pos(t,.319,.278),n,.023,.105,.021,'Seal',.01,.002,up=d(t),seg=2)
        cyl(pos(angle+.13,.395,.316),n,.032,.028,'Gunmetal',16,.002)
        bolt(pos(angle+.13,.395,.33),n,.017,'Nickel')
        panel(pos(angle+.094,.309,.323),n,.027,.071,.012,'Iron',.008,.002,
              up=d(angle-.062),seg=2)
        bolt(pos(angle,.111,.407),n,.008,'Iron')
    for k in range(30):
        t=k*tau/30
        # Replaceable lugs, perforated tread runners and the retaining bridge.
        cyl(pos(t,.455,.345),n,.018,.021,'Iron',10,0)
        bolt(pos(t,.455,.355),n,.01,'Titanium')
        panel(pos(t-.029*side,.534,.342),n,.047,.083,.013,'Bone' if k%5==0 else 'Iron',
              .01,.002,up=d(t+.21*side),seg=2)
        bolt(pos(t-.029*side,.535,.35),n,.012,'Carbon')
        for offset in (-.188,-.077,.077,.188):
            ang=t+side*(.028 if abs(offset)<.1 else -.008)
            cyl(pos(ang,.691,offset),d(ang),.014,.005,'Carbon',8,0)
        # Compression keys fit below the grousers.
        a=t+tau/60
        rod(pos(a,.604,.21),pos(a,.625,-.161),.024,'Iron',8,0)
        for j in (-1,1):
            a=t-.05*side
            swept([(pos(a,.546,.313*j),u(a)*.017,n*.016),
                   (pos(a,.579,.319*j),u(a)*.024,n*.021)],'Dust')


def rocker(center,s):
    n=s*X
    # A deeply gusseted bogie beam with separate axle carriers.
    p=V(center)
    for k in (-1,1):
        end=p+Y*.87*k-Z*.278
        beam(p,end,.259,.224,'Gunmetal',Z,.035,.009)
        beam(p+n*.092,end+n*.092,.101,.181,'Bone',Z,.027,.006)
        cyl(end,n,.245,.183,'Titanium',20)
        rod(end+n*.03,end+n*.271,.109,'Gunmetal',16)
        rod(end-Y*.077*k,p+Z*.316,.056,'Nickel',16)
        rod(end.lerp(p+Z*.316,.37),p+Z*.316,.086,'Ochre',16)
    cyl(p,n,.251,.314,'Carbon',28)
    cyl(p+n*.175,n,.201,.094,'Bone',28)
    cyl(p+n*.234,n,.109,.071,'Ochre',12)


def build(root):
    if g.REV>=2:
        running_detail(root)
        supports(root)
    with batch('Spine',root):
        panel((0,0,.95),Z,2.16,6.626,.574,'Gunmetal',.228,.056)
        panel((0,0,1.39),Z,2.383,6.742,.446,'Carbon',.18,.052)
        for s in (-1,1):
            n=s*X
            panel((s*1.10,0,1.19),n,6.218,.638,.189,'Iron',.14,.017)
            panel((s*1.34,0,1.586),Z,1.236,6.909,.15,'Titanium',.166,.024)
            panel((s*1.915,-.04,1.657),n,6.423,.197,.144,'Carbon',.053,.01)
            for i in range(4):
                y=AXLES[i]
                panel((s*1.985,y,1.664),n,1.436,.218,.086,'Bone',.058,.012)
                panel((s*2.033,y,1.678),n,1.307,.112,.046,'Iron',.025,.006)
    for s,tag in ((-1,'L'),(1,'R')):
        c=V((s*TRACK,0,R))
        with batch('Tread_'+tag,None,c) as motor:
            wheel(c,s)
        for i,y in enumerate(AXLES):
            key=str(i+1)+tag
            hub=c+Y*y
            spring=empty('Suspension_'+key,root,hub,.078)
            steer=empty('Steer_'+key,spring,hub,.132)
            duplicate(motor.object,steer,hub,'Wheel_'+key)
        bpy.data.objects.remove(motor.object,do_unlink=True)
        for k,end in ((-1,'R'),(1,'F')):
            p=V((s*1.194,k*1.74,.972))
            beam_node=empty('Bogie_'+end+tag,root,p)
            with batch('Carrier_'+end+tag,beam_node):
                rocker(p,s)



def running_detail(root):
    # Segmented torsion rails and side wear strips. Deposition traps are open
    # between each moulding and the four retractable stabilisers.
    with batch('Longerons',root):
        for s in (-1,1):
            n=X*s
            panel((s*1.213,0,1.296),n,6.401,.153,.138,'Carbon',.042,.006)
            for k in (-1,1):
                rod((s*1.252,-3.199,1.34+.07*k),(s*1.252,3.199,1.34+.07*k),
                    .024,'Nickel' if k>0 else 'Ochre')
            for j in range(11):
                y=(j-5)*.573
                panel((s*1.264,y,1.351),n,.065,.239,.053,'Iron',.014,.004)
                bolt((s*1.296,y,1.338),n,.016,'Titanium')
            for j,axis in enumerate(AXLES):
                p=V((s*2.057,axis,1.677))
                panel(p,n,1.18,.118,.021,'Gunmetal',.026,.005)
                panel(p+n*.014,n,.695,.089,.014,'Bone',.015,.003)
                text(p+n*.023,n,'AXLE  /  0'+str(j+1),.043,'Graphite',weight=.17)
                for k in (-1,1):
                    q=p+Y*(k*.464)
                    hazard(q+n*.013,n,.174,.047,4,'Ochre')
                    for dz in (-1,1):
                        bolt(q-Y*k*.193+Z*.028*dz+n*.023,n,.008,'Iron')
                    bolt(p+Y*(k*.673)-n*.028,n,.017,'Iron')
                # Wheel-lift sockets and local isolation pins.
                for k in (-1,1):
                    a=V((s*1.484,axis+.466*k,1.498))
                    rod(a,a+n*.43,.043,'Gunmetal',12)
                    cyl(a+n*.372,n,.069,.108,'Titanium',16)
                    cyl(a+n*.421,n,.048,.041,'Seal',12)
                    bolt(a+n*.445,n,.021,'Ochre')
                rod((s*1.975,axis-.563,1.501),
                    (s*1.975,axis+.563,1.501),.024,'Iron')
                for t in (-1,1):
                    q=V((s*1.77,axis+.681*t,1.546))
                    panel(q,Z,.41,.075,.097,'Carbon',.027,.006)
                    bolt(q+Z*.051,Z,.018,'Nickel')
            for k in (-1,1):
                # Narrow gaps between bogies expose braided high-current jumpers.
                p=V((s*1.223,.078*k,1.017))
                curve([p+Y*k*.304,p+n*.43+Y*k*.153-Z*.41,
                       p+n*.375+Y*k*.084+Z*.207,p+n*.418+Z*.508],
                       .029,'Ochre',12)
                curve([p+Y*k*.194,p+n*.494+Y*k*.177-Z*.34,
                       p+n*.468+Y*k*.097+Z*.116,p+n*.486+Z*.515],
                       .02,'Iron',10)
            u=V((s*1.802,0,1.463))
            panel(u,n,.209,.203,.434,'Iron',.023,.006)
            cyl(u+n*.221,n,.072,.074,'Gunmetal',16)
            cyl(u+n*.264,n,.055,.029,'Titanium',16)
            bolt(u+n*.279,n,.027,'Carbon')


def supports(root):
    for sign,ref in ((1,'F'),(-1,'R')):
        for s,side in ((-1,'L'),(1,'R')):
            tag=ref+side
            p=V((s*1.927,sign*1.74,1.544))
            n=s*X
            arm=empty('Outrigger_'+tag,root,p)
            with batch('JackMount_'+tag,root):
                panel(p-n*.601,n,.206,.203,.763,'Carbon',.044,.009)
                for j in range(3):
                    panel(p-n*(.269+.11*j),n,.226,.213,.064,'Titanium',.026,.006)
            with batch('JackHousing_'+tag,arm):
                panel(p-n*.586,n,.154,.157,1.309,'Titanium',.032,.006)
                panel(p-n*.586+Z*.083,Z,1.253,.061,.021,'Iron',.009,.002)
                for j in range(12):
                    ink(p-n*(.131+j*.085)+Z*.096,Z,.016,.051,'Amber')
                panel(p-Z*.041,n,.284,.384,.224,'Ochre',.041,.009)
                cyl(p+n*.112,n,.088,.075,'Carbon',20)
                cyl(p+n*.154,n,.067,.062,'Nickel',14)
                bolt(p+n*.191,n,.029,'Graphite')
                cyl(p-Z*.234,Z,.126,.506,'Iron',24,.011)
                for k in (-1,1):
                    ring(p-Z*(.238+.197*k),Z,.118,.014,'Titanium',24,6)
                for i in range(6):
                    cyl(p-Z*(.301+i*.022),Z,.134,.012,'Carbon',24,0)
                panel(p+n*.125-Z*.25,n,.157,.117,.031,'Ceramic',.018,.005)
                hazard(p+n*.143-Z*.25,n,.132,.071,4,'Carbon')
            for j in range(2):
                position=p-Z*(.29+.047*j)
                stage=empty('Ram'+str(j+1)+'_'+tag,arm,position)
                with batch('Actuator'+str(j+1)+'_'+tag,stage):
                    radius=.104-.023*j
                    cyl(position,Z,radius,.454,'Nickel' if j else 'Gunmetal',24)
                    cyl(position-Z*.2,Z,radius+.009,.068,'Iron',24)
                    ring(position-Z*.185,Z,radius+.008,.009,'Ochre',24,6)
            q=p-Z*.57
            foot=empty('Shoe_'+tag,arm,q)
            with batch('Pad_'+tag,foot):
                cyl(q+Z*.175,Z,.056,.397,'Titanium',16)
                cyl(q+Z*.023,Y,.077,.206,'Carbon',16)
                for j in (-1,1):
                    n2=Y*j
                    cyl(q+Z*.023+n2*.097,n2,.056,.04,'Nickel',12)
                    bolt(q+Z*.023+n2*.118,n2,.02,'Carbon')
                panel(q-Z*.024,Z,.318,.276,.074,'Titanium',.061,.011)
                panel(q-Z*.071,Z,.324,.279,.039,'Carbon',.059,.009)
                for i in range(5):
                    panel(q-Z*.098+X*(i-2)*.053,Z,.021,.262,.022,'Dust',.005,.002)
