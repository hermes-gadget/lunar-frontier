"""A real shallow paraboloid, its lattice and the three optical struts."""
from concentrator import *

STRUTS=(6,14,22)
TIPS=(3,7,11,15,19,23)


def coating(i,j):
    # Bands intentionally vary in reflectance rather than repeating a tile.
    row=((2,3,1,0,3,2,0,1,4,0,2,1),(0,1,3,3,0,2,1,4,2,0,2,3),
         (4,1,1,2,0,3,0,1,3,4,0,5),(0,5,2,3,1,2,0,1,0,3,2,4),
         (5,1,0,3,0,2,1,1,3,2,0,2))
    return LENS[row[j][(i+i//11+2*j)%12]]


def mirrors(b):
    # Four corners per optical plane are exactly on one paraboloid chord.
    # Clip each at the corner pads, then give the sheet a distinct silver lip.
    da=pi/(2*SECTORS)
    for i in range(SECTORS*2):
        u,t=sector((i+.5)*.5)
        for j,(r0,r1) in enumerate(zip(BANDS,BANDS[1:])):
            a=r0+.016
            c=r1-(.045 if j==len(BANDS)-2 else .015)
            half0=a*sin(da)-.0085
            half1=c*sin(da)-.0085
            inside=PIVOT+u*(a*cos(da))+Y*sag(a)
            outside=PIVOT+u*(c*cos(da))+Y*sag(c)
            v=(outside-inside).normalized()
            f=frame(t,v)
            h=(outside-inside).length
            shape=[(-half0+.012,0.),(half0-.012,0.),(half0,.017),
                   (half1,h-.025),(half1-.025,h),(-half1+.025,h),
                   (-half1,h-.025),(-half0,.017)]
            patch=b.target()
            base=patch.add([local(inside,f,x,y,d) for d in (-.052,-.009,0.) for x,y in shape])
            patch.face(range(base+7,base-1,-1),'anthracite' if (i//2+j)%3 else 'armor')
            patch.face(range(base+16,base+24),coating(i,j))
            for k in range(8):
                p=base+k
                q=base+(k+1)%8
                patch.face((p,q,q+8,p+8),'ink')
                patch.face((p+8,q+8,q+16,p+16),'chrome')


def lattice(b):
    for i in range(SECTORS):
        u,t=sector(i)
        # Open Warren truss. The crown of the swept chord remains in front
        # of the trunnions at the horizon and above the forks at zenith.
        depths=(.112,.208,.368,.357,.276,.163)
        for j,(r0,r1) in enumerate(zip(BANDS,BANDS[1:])):
            a=parabola(u,r0,-.078)
            d=parabola(u,r1,-.078)
            c=parabola(u,r0,-depths[j])
            e=parabola(u,r1,-depths[j+1])
            b.beam(a,d,.065,.068,'ribs',.0,up=Y)
            b.beam(c,e,.079,.058,'mist' if i%2 else 'ivory',.0,up=Y)
            b.beam(c if j%2 else a,d if j%2 else e,.047,.035,
                   'brass' if i%4==0 else 'titanium',0.,up=Y)
            if j:
                b.beam(a,c,.091,.042,'alloy',0.,up=u)
            if i%4==0 and j in (1,3):
                # Mid-bay tie braces between every fourth pair of main arms.
                b.beam(c,parabola(radial(i+1),r1,-.088),.044,.036,'brass',0.,up=Y)
                b.beam(c,parabola(radial(i-1),r1,-.088),.044,.036,'brass',0.,up=Y)
        for r,off,w,m in [(1.272,.16,.078,'titanium'),(2.892,.277,.071,'brass'),
                         (3.718,.103,.063,'titanium'),(RADIUS,.126,.074,'ink')]:
            for k in (0.,.5):
                b.beam(parabola(radial(i+k),r,-off),
                       parabola(radial(i+k+.5),r,-off),w,.069,m,0.,up=Y)
        # Perimeter bumper follows the outside profile. Six pairs of dark
        # notches and orange witness plates break up the polished edge.
        for k in (.0,.5):
            a=parabola(radial(i+k),RADIUS,-.085)
            d=parabola(radial(i+k+.5),RADIUS,-.085)
            p=(a+d)*.5
            f=frame((d-a).normalized(),-Y)
            col='orange' if i in TIPS and k else ('anthracite' if i in TIPS else 'ivory')
            b.box(p,((a-d).length-.019,.19,.082),col,.028,.006,f)
            b.box(p+.052*f[2],(.29,.094,.026),'ink',.019,0.,f)
            b.box(p+.066*f[2],(.219,.041,.015),'alloy',.007,0.,f)
        q=parabola(u,RADIUS-.058,-.091)
        b.box(q,(.075,.147,.121),'titanium',.01,.002,frame(t,Y))
        if i%2==0:
            b.bolt(q-Y*.081,-Y,.026,'alloy')


def knuckle(b):
    p=PIVOT
    b.turn(p,X,[(-.687,.139,'chrome'),(-.54,.139,'alloy'),(-.499,.203,'orange'),
        (-.44,.208,'armor'),(-.39,.215,'anthracite'),(.389,.215,'armor'),
        (.44,.208,'orange'),(.499,.203,'alloy'),(.54,.139,'chrome'),(.687,.139)],'alloy',24)
    b.turn(p,Y,[(-.196,.175,'ink'),(-.088,.261,'armor'),(.125,.315,'armor'),
        (.182,.367,'brass'),(.217,.387,'seal'),(.247,.406,'ink'),(.322,.486,'ivory'),
        (.339,.558,'mist'),(.414,.582,'armor'),(.457,.576,'alloy'),
        (.48,.524,'ink'),(.499,.449,'anthracite'),(.484,.392,'seal'),(.503,.321,'brass'),
        (.51,.289,'cold'),(.514,.217,'alloy'),(.524,.193,'cold')],'cold',48,False)
    b.shaft(p+Y*.52,p+Y*.548,.149,'brass',32)
    b.shaft(p+Y*.548,p+Y*.564,.122,'glass',24)
    for i in range(12):
        u,t=sector(i*2)
        b.bolt(p+Y*.493+u*.472,Y,.029,'chrome')
        if i%2==0:
            b.box(p+Y*.383+u*.559,(.173,.18,.16),'orange',.021,.007,frame(t,u))


def bowl(b,skin):
    knuckle(b)
    mirrors(skin)
    lattice(b)


def tripod(b,origin):
    for i in STRUTS:
        u,t=sector(i)
        # The outer shoe straddles two mirror leaves. Both limbs meet a
        # flanged yoke on the common focal manifold.
        root=parabola(u,4.29,.034)
        tangent=(u+Y*(4.29/(2*FOCAL))).normalized()
        f=frame(t,tangent)
        n=f[2]
        b.box(root,(.369,.439,.154),'armor',.053,.014,f)
        b.box(root+n*.079,(.307,.341,.086),'orange',.041,.009,f)
        collar=origin+u*.416+Y*.017
        a=root+n*.132
        for end,w,color in [(a,.167,'ivory'),(collar,.181,'orange')]:
            b.shaft(end-t*w,end+t*w,.095,'titanium',16)
            for s in SIDES:
                b.shaft(end+t*w*s,end+t*(w+.024)*s,.08,color,12)
                b.bolt(end+t*(w+.024)*s,t*s,.047,'chrome',True)
        axis=(collar-a).normalized()
        for s in SIDES:
            h=a+t*(s*.079)
            tip=collar+t*(s*.079)
            b.shaft(h,tip,.038,'alloy',12)
            b.shaft(h+axis*.133,tip-axis*.171,.059,'ink' if s>0 else 'ivory',12)
            for q in (.361,1.344,2.367,3.391,(tip-h).length-.356):
                p=h+axis*q
                b.shaft(p-axis*.036,p+axis*.036,.064,'orange' if q<.5 else 'titanium',12)
        for q in (.1,1.326,2.378,3.417,(collar-a).length-.128):
            b.box(a+axis*q,(.269,.108,.114),'titanium',.018,.004,frame(t,axis))
        # Rear tie lines brace the side of the collector with a V on the
        # front of the bowl. The two smaller spars leave the optics visible.
        for sign in SIDES:
            corner=parabola(radial(i+sign*1.5),4.417,.022)
            b.shaft(corner,origin+Y*.242+u*.344+t*sign*.113,.011,'titanium',7)
            b.shaft(corner-Y*.048,corner+Y*.042,.051,'brass',12)
        # Exposed coolant return has a strain-relief loop at both ends.
        out=axis.cross(t).normalized()
        if out.dot(Y)<0: out=-out
        for s in SIDES:
            v=t*s*.078
            line=[root+v+n*.015, a+v+out*.226, a+v+out*.235+axis*.366,
                  a+v+out*.095+axis*.549, collar+v+out*.096-axis*.477,
                  collar+v+out*.189-axis*.288,collar+v+out*.203,
                  origin+v+Y*.173+u*.337]
            b.pipe(line,.024,'brass' if s>0 else 'black',.135,9)
        # Back of each loop descends along the open lattice to the axle.
        for s in SIDES:
            path=[parabola(u,r,-off)+t*(s*.097) for r,off in
                  [(4.296,.047),(4.318,.263),(3.511,.341),(2.803,.424),
                   (1.988,.456),(1.407,.282),(.745,.141),(.457,.124)]]
            b.pipe(path,.027,'brass' if s>0 else 'ink',.156,9)
        for r,off in [(4.067,.279),(3.013,.413),(2.127,.454),(1.32,.267)]:
            b.beam(parabola(u,r,-off)+t*.15,parabola(u,r,-off)-t*.15,.063,.08,'titanium',.006,up=Y)


def receiver(b):
    p=PIVOT+Y*(VERTEX+FOCAL)
    tripod(b,p)
    # The recessed mouth is on the axial datum. A bright knurled locking
    # collar is visible when approaching from below the face of the dish.
    b.turn(p,Y,[(-.317,.152,'cold'),(-.322,.205,'gilt'),(-.287,.241,'black'),
        (-.217,.273,'titanium'),(-.195,.291,'orange'),(-.166,.293,'copper'),
        (-.134,.314,'copper'),(-.083,.372,'seal'),(-.037,.375,'armor'),(-.028,.428,'alloy'),
        (.045,.428,'ink'),(.072,.371,'copper'),(.225,.369,'gilt'),
        (.244,.379,'alloy'),(.264,.377,'ink'),(.279,.341,'ivory'),
        (.371,.316,'ivory'),(.416,.263,'ink'),(.421,.194,'chrome'),(.425,.162,'glass')],
        'glass',36,False)
    b.shaft(p+Y*.426,p+Y*.445,.124,'black',24)
    b.shaft(p+Y*.445,p+Y*.448,.105,'cold',24)
    for i in range(12):
        u,t=sector(i*2)
        b.box(p+u*.372+Y*.156,(.061,.206,.072),'armor',.011,.003,frame(t,-Y))
        b.bolt(p+Y*.392+u*.28,Y,.021,'chrome')
        if i%4==1:
            b.shaft(p+u*.304-Y*.175,p+u*.32-Y*.074,.037,'brass',12)
            b.box(p+Y*.341+u*.324,(.127,.108,.029),'orange',.017,.003,frame(t,-Y))
        if i%4==0:
            b.pipe([p+u*.277-Y*.171,p+u*.423-Y*.172,p+u*.463-Y*.127,
                    p+u*.427+Y*.143,p+u*.355+Y*.193],.021,'titanium',.053,9)
    # Bright telltale, deliberately no beam through vacuum.
    lead=Module('FocusLens',p+Y*.45,b,motion='Lit only while tracking direct sunlight.')
    lead.shaft(lead.origin-Y*.005,lead.origin+Y*.005,.087,'pool',24)
    lead.turn(p,Y,[(.225,.374),(.233,.387),(.257,.389),(.262,.377)],'pool',36,True,False)
    lead.turn(p,Y,[(.39,.293),(.413,.276),(.425,.266),(.427,.229)],'pool',36,True,False)
    for i in (2,10,18):
        u,t=sector(i)
        q=p+u*.416+Y*.144
        f=frame(-t,Y)
        b.box(q,(.282,.109,.043),'black',.023,.004,f)
        b.tag('heat',q+u*.024,.236,.064,f)
