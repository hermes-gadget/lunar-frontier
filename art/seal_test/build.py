"""H01 external proof panel. Blender +Y points out toward the approaching crew."""
from pathlib import Path
import sys

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent / "lander"))
from tooling import *
import publish

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system = 'METRIC'

mat('ivory','eae5d8',.13,.34,'enamel',.345,normal=.53)
mat('ink','34414a',.39,.37,'enamel',.39,normal=.52)
mat('orange','ff691c',.18,.39,'enamel',.42,normal=.55)
mat('brass','e89b54',.78,.30,'enamel',.34,normal=.25)
mat('alloy','b1c1c7',.72,.32)
mat('seal','10181d',.14,.64)
mat('black','19222b',.57,.39)
mat('ocean','318187',.18,.41)
mat('tube','ffe4ac',.05,.31,strength=2.25)
mat('led','a6fbec',.05,.33,strength=1.4)
# A small section of enamel, sampled at a tighter pitch than the lander finish.
for key,img in images.items():
    img.scale(256,256)

SIDES=(-1,1)
ROLL=-.23
def world(x,y,z):
    """From the airlock's nominal ground datum into the yawed instrument frame."""
    x,y=x+1.95,y-12.
    return V((cos(ROLL)*x+sin(ROLL)*y,-sin(ROLL)*x+cos(ROLL)*y,z))

def tilt(ang):
    return frame(-X,Z*cos(ang)-Y*sin(ang))


def stripe(a,p,count,pitch,h,f=FRONT):
    for j in range(count):
        o=V(p)+f[0]*(j-(count-1)*.5)*pitch
        a.prism(o,[(-.456*pitch,-h*.5),(.1*pitch,-h*.5),
                (.456*pitch,h*.5),(-.1*pitch,h*.5)],.002,'orange',f)


def code(a,p,f,size,m):
    """An H 0 1 assembly stamp cut into the panel fascia."""
    def station(u,v):
        return local(p,f,u*size*.01,v*size*.01)
    for x in [-90,-32,78]:
        a.box(station(x,0),(size*.17,size,.002),m,0,0,f)
    a.box(station(-61,0),(size*.529,size*.17,.002),m,0,0,f)
    a.bezel(station(20,0),size*.68,size,.002,size*.15,size*.18,m,f)
    a.prism(station(78,40),[(0,size*.1),(-size*.254,0),(-size*.254,-size*.16),(0,-size*.09)],.002,m,f)


def tether(a,far=False):
    # Two pressure lines run on the OUTSIDE of the existing 1.111 m handrail.
    # Three collars are centred on the original struts, not on new ground posts.
    for j in range(1,4):
        y=8.6+(.209+j*(4.1-.43)*.25)*4./4.1
        z=.9-(y-8.6)*.225+.34
        a.beam(world(-1.143,y,z),world(-1.382,y,z),.072,.086,'ink',0 if far else .006)
        if not far:
            a.box(world(-1.342,y,z),(.136,.09,.197),'ivory',.016,.004)
            a.shaft(world(-1.112,y,z-.067),world(-1.112,y,z+.067),.043,'ink',14)
            for k in SIDES:
                a.bolt(world(-1.403,y,z+k*.067),-X,.013,'brass')
    for j in range(1 if far else 2):
        z=j*.076-.035
        a.pipe([(.402,-.065,.545+z),world(-1.34,11.68,.548+z),
                world(-1.34,9.08,1.133+z),world(-1.558,8.952,1.16+z),
                world(-1.558,8.551,1.16+z)],.034 if far else .029,'ink' if j else 'brass',.119,8 if far else 12)
        if far:continue
        a.turn(world(-1.558,8.556,1.16+z),world(0,1,0)-world(0,0,0),
               [(-.101,.049),(.089,.049),(.097,.036),(.163,.036)],'alloy',12)
        for i in range(8):
            y=9.121+i*.324
            p=world(-1.34,y,1.125-(y-9.121)*.225+z)
            d=world(0,1.,-.225)-world(0,0,0)
            a.shaft(p,p+d*.032,.034,'seal',10)
    a.box(world(-1.557,8.601,1.16),(.225,.12,.257),'ink',.018,.008)


def cantilever(a,far=False):
    # The telescoping lip may clear the ground by a metre. Back a torque
    # tube on the outside of the original ramp stringer and through-bolt
    # the two braces to the last pair of rail sockets.
    a.beam(world(-1.176,11.36,.189),world(-1.176,12.535,-.075),.162,.164,'ink',0 if far else .009)
    a.box((0,0,.111),(.94,.414,.087),'ink',.024)
    for s in SIDES:
        y=12.381 if s==1 else 11.487
        h=.9-(y-8.6)*.225
        socket=world(-1.21,y,.084)
        p=V((.414,s*.17,.086))
        far_end=V((-.445,s*.17,.086))
        a.beam(socket,p,.149,.129,'orange',0 if far else .009)
        a.beam(p,far_end,.121,.121,'ink',0 if far else .008)
        a.beam(world(-1.197,y,h-.075),world(-1.197,y,h+.456),.144,.139,'ink',0 if far else .008)
        upper=world(-1.201,y,h+.341)
        toe=V((.125 if s==1 else -.206,s*.192,.101))
        a.beam(upper,toe,.103,.136,'ivory',0 if far else .007)
        if far:continue
        a.beam(upper*.88+toe*.12,upper*.39+toe*.61,.11,.142,'orange',.007)
        for z in [h+.02,h+.347]:
            socket_clamp(a,y,z)
        for x in (-.355,.045,.355):
            a.bolt((x,s*.233,.083),Y*s,.021,'alloy',True)


def socket_clamp(a,y,z):
    a.beam(world(-1.161,y,z),world(-1.313,y,z),.169,.151,'orange',.008)
    a.shaft(world(-1.293,y,z),world(-1.336,y,z),.059,'seal')
    a.bolt(world(-1.336,y,z),-X,.033,'alloy',True)


def frame_and_cradle():
    a=Batch("Chassis")
    cantilever(a)
    a.box((0,-.101,.901),(.971,1.369,.213),'ink',.063,.015,FRONT)
    a.box((0,0,.193),(1.002,.502,.145),'seal',.052,.011)
    a.box((0,0,.271),(1.007,.518,.071),'ivory',.048,.006)
    a.box((0,.252,.187),(.499,.075,.029),'ink',.006,.002,FRONT)
    stripe(a,(0,.27,.187),12,.038,.052)
    for s in SIDES:
        p=X*s*.449+Z*.69
        a.box(p,(.099,.384,.815),'ivory',.02,.008)
        a.box(p+Y*.195,(.068,.602,.013),'ink',.017,.003,FRONT)
        for j in [-1,0,1]:
            a.bolt(p+Y*.207+Z*j*.26,Y,.015,'alloy',True)
        a.pipe([(s*.42,.065,.307),(s*.513,.065,.307),
                (s*.513,.065,1.123),(s*.427,.065,1.185)],.023,'brass',.053)
        for h in (.432,.851):
            a.shaft((s*.513,.065,h),(s*.513,.065,h+.063),.03,'ink')
        a.box((s*.446,-.086,.934),(.22,1.394,.071),'ivory',.021,.005,side(s))
        a.box((s*.478,-.086,1.131),(.238,.275,.035),'orange',.017,.005,side(s))
        code(a,(s*.498,-.086,1.131),side(s),.091,'ink')
        for j in range(9):
            a.box((s*.488,-.084,.557+.047*j),(.141,.021,.021),'seal',.005,0,side(s))
    # Service hatch with radiating fins is also finished on its back.
    a.box((0,-.222,.796),(.797,1.042,.079),'ivory',.046,.007,INSIDE)
    a.box((0,-.264,.67),(.673,.562,.031),'ink',.019,.004,INSIDE)
    for j in range(11):
        a.box((0,-.284,.44+j*.045),(.58,.018,.049),'alloy',.006,.002,INSIDE)
    code(a,(0,-.264,1.124),INSIDE,.142,'ink')
    tether(a)


def vessel():
    a=Batch("Vessel")
    p=V((.292,.089,.298))
    # Lined gas flask, with rounded shoulders, insulation, a valve cap,
    # anti-rotation stops and a U-shaped external strike guard.
    a.turn(p,Z,[(0,.047),(.011,.078),(.046,.094),(.085,.1),
        (.464,.1),(.484,.097),(.51,.082),(.531,.056),(.536,.032),(.576,.032)],'ivory',32)
    a.turn(p,Z,[(.162,.101),(.17,.104),(.32,.104),(.328,.101)],'ocean',32)
    a.shaft(p+Y*.103+Z*.245,p+Y*.107+Z*.245,.043,'ivory',24)
    a.prism(p+Y*.11+Z*.245,[(-.019,-.017),(.019,-.017),(0,.021)],.004,'ocean',FRONT)
    for h in (.087,.391):
        q=p+Z*h
        a.shaft(q-Z*.026,q+Z*.026,.109,'seal',28)
        a.shaft(q-Z*.015,q+Z*.015,.112,'alloy',28)
        a.box(q+Y*.111,(.069,.05,.028),'ink',.009,.004,FRONT)
        a.bolt(q+Y*.126,Y,.012,'brass')
    a.turn(p,Z,[(.545,.046),(.573,.046),(.574,.032),(.629,.032)],'brass',8,False)
    a.shaft(p+Z*.623,p+Z*.648,.061,'orange',12)
    a.pipe([p+Z*.597,p+Z*.597-X*.105,p+Z*.597-X*.105-Y*.18],.014,'brass',.033)
    for s in SIDES:
        q=p+X*.106*s
        a.pipe([q-Y*.072,q+Y*.128,q+Y*.128+Z*.528,q+Z*.653-Y*.087],.016,'orange',.053)
        a.shaft(q+Y*.128+Z*.102,q+Y*.128+Z*.341,.019,'ink',12)


def cartridge():
    a=Batch("Socket")
    a.box((.004,.054,.719),(.302,.548,.146),'seal',.02,.003,FRONT)
    for s in SIDES:
        a.shaft((s*.124,.19,.427),(s*.124,.19,1.019),.018,'alloy')
        for z in (.487,.971):
            a.box((s*.124,.144,z),(.066,.137,.064),'ink',.012,.004)
    a.shaft((0,.125,.702),(0,.148,.702),.107,'ink',32)
    a.shaft((0,.149,.702),(0,.154,.702),.078,'black',32)
    a.shaft((0,.148,.702),(0,.154,.702),.055,'brass',32)
    # A folded witness port opens to expose a compressed, double-beaded liner.
    a=Batch("Liner",(.002,.129,.703))
    for j in range(10):
        a.box((0,.171,.563+j*.031),(.197,.142,.024),'ivory' if j%2 else 'alloy',.036,.004)
    for s in SIDES:
        a.box((0,.17,.704+s*.168),(.218,.152,.049),'brass',.021,.006)
    a.box((0,.232,.706),(.064,.08,.332),'orange',.016,.006)
    a.bolt((0,.27,.706),Y,.018,'ink',True)
    a=Batch("WitnessCover",(0,.284,.496))
    a.box((0,.284,.718),(.292,.454,.033),'ivory',.023,.006,FRONT)
    a.box((0,.305,.731),(.249,.353,.017),'ink',.021,.004,FRONT)
    a.box((0,.317,.729),(.195,.302,.009),'orange',.019,.002,FRONT)
    for j in range(3):
        z=.693+.049*j
        a.prism((0,.323,z),[(-.073,-.006),(0,.023),(.073,-.006),(.073,-.027),
                (0,.002),(-.073,-.027)],.006,'seal',FRONT)
    a.shaft((-.154,.284,.496),(.154,.284,.496),.021,'alloy')
    for s in SIDES:
        a.bolt((s*.112,.307,.926),Y,.009,'ink',True)
    # On opening, the captive seals and a machined spare ferrule face the
    # operator. The reverse of the lid is a tray, not another white plate.
    f=frame(-X,-Z)
    p=V((0,.266,.723))
    a.box(p,(.252,.382,.012),'ink',.021,.003,f)
    a.bezel(p-Y*.007,.225,.356,.008,.008,.028,'seal',f)
    for s in SIDES:
        q=p+X*.052*s-Z*.067-Y*.009
        a.shaft(q,q-Y*.007,.047,'seal',24)
        a.shaft(q-Y*.007,q-Y*.011,.036,'brass',24)
        a.shaft(q-Y*.011,q-Y*.012,.028,'black',24)
        a.box(q-Y*.012+Z*.049,(.053,.011,.006),'alloy',.003,0,f)
        a.bolt(p+X*.092*s+Z*.146-Y*.009,-Y,.007,'alloy')
    for j in range(3):
        a.box(p-Y*.009+Z*(.021+.032*j),(.174,.018,.008),'alloy',.004,.002,f)
    stripe(a,p-Y*.009-Z*.137,6,.03,.023,f)


def bundle(a,p,q,r):
    # Opposed metallic strands and a thin dark insulating core. Geometry
    # follows the line around the bend, so the braid also silhouettes.
    p,q=V(p),V(q)
    d=q-p
    side=Y.cross(d).normalized()
    def point(t):return p+d*t+Y*(.04*sin(t*pi))
    def strand(t,s):
        n=(d+Y*(.04*pi*cos(t*pi))).normalized().cross(side)
        phi=t*14*pi*s
        return point(t)+(side*cos(phi)+n*sin(phi))*r
    for i in range(9):
        a.shaft(point(i/9),point((i+1)/9),r,'seal',10)
    for s in SIDES:
        last=strand(0,s)
        for i in range(1,71):
            pos=strand(i/70,s)
            a.shaft(last,pos,.0033,'alloy' if s>0 else 'brass',5)
            last=pos
    a.shaft(p,p+d*.09,r*1.59,'alloy',8)
    a.shaft(q,q-d*.09,r*1.59,'alloy',8)


def regulator():
    # Empty regulator bay retains a double shutoff manifold and dock ring.
    p=V((-.283,.065,.747))
    a=Batch("Manifold")
    a.turn(p,Y,[(0,.115),(.061,.115),(.069,.097),(.082,.097)],'alloy',24)
    a.shaft(p+Y*.079,p+Y*.094,.08,'seal',24)
    for s in SIDES:
        x=p+X*s*.036
        a.shaft(x+Y*.088,x+Y*.117,.028,'brass',10)
        a.shaft(x+Y*.113,x+Y*.119,.017,'seal',10)
        for h in [.423,.624,.873]:
            a.box((x.x+s*.018,.16,h),(.067,.082,.063),'ink',.01,.004)
        a.shaft((x.x+s*.018,.16,.871),(x.x+s*.018,.16,1.047),.022,'brass')
    a.pipe([(-.233,.147,.44),(-.233,.147,.354),(-.368,.147,.354),(-.368,-.145,.354)],.021,'brass',.042)
    a=Batch("Braid")
    for s in SIDES:
        x=p.x+.054*s
        bundle(a,(x,.16,.434),(x,.16,.617),.016)
    a=Batch("Regulator",p)
    a.turn(p,Y,[(.088,.091),(.112,.102),(.131,.118),(.151,.118),
        (.164,.102),(.174,.072),(.207,.071)],'brass',32)
    a.shaft(p+Y*.133,p+Y*.14,.124,'ink',32)
    a.shaft(p+Y*.2,p+Y*.235,.059,'orange',12)
    a.shaft(p+Y*.233,p+Y*.24,.036,'ink',12)
    for j in range(10):
        radial=X*cos(j*pi/5)+Z*sin(j*pi/5)
        a.bolt(p+radial*.101+Y*.159,Y,.008,'alloy')
    a.bolt(p+Y*.239,Y,.016,'alloy',True)


def controls():
    p=V((.1,.259,1.073))
    f=tilt(.67)
    u,v,n=f
    a=Batch("Buttons")
    a.box(p-X*.098-n*.036,(1.013,.234,.148),'ink',.041,.014,f)
    a.box(p-X*.098+n*.042,(.944,.212,.031),'ivory',.024,.005,f)
    for j in range(3):
        centre=p+u*(j-1)*.233
        a.box(centre+n*.061,(.186,.149,.031),'black',.019,.005,f)
        a.box(centre+n*.086,(.141,.108,.033),'orange',.013,.005,f)
        for k in [-1,0,1]:
            a.box(centre+n*.104-v*(.011+k*.015),(.096,.007,.004),'ink',.002,0,f)
        a.box(centre+n*.103+v*.032,(.122,.035,.004),'seal',.003,0,f)
        led=Batch("Key%d"%(j+1))
        led.box(centre+n*.108+v*.032,(.107,.023,.006),'led',.003,0,f)
    for j in range(4):
        centre=p+u*(j-1.5)*.233
        a.box(centre+n*.083,(.026,.191,.093),'alloy',.007,.004,f)
    p=p+u*.451
    a.shaft(p+n*.051,p+n*.089,.087,'seal',28)
    a.shaft(p+n*.087,p+n*.102,.066,'brass',16)
    wheel=Batch("Valve",p+n*.11)
    wheel.box(p+n*.122,(.046,.156,.048),'orange',.017,.005,f)
    wheel.bolt(p+n*.15,n,.014,'black',True)


def instrument():
    f=tilt(.145)
    u,v,n=f
    p=V((.106,.248,1.431))
    a=Batch("Head")
    q=p+u*.105
    a.box(q-n*.185,(1.045,.492,.414),'ivory',.056,.017,f)
    a.box(q-n*.394,(.957,.397,.157),'ink',.033,.012,f)
    a.box(q+n*.02,(.997,.461,.027),'seal',.036,.005,f)
    a.box(p+n*.033,(.746,.394,.032),'black',.029,.004,f)
    a.bezel(p+n*.047,.749,.395,.022,.018,.024,'alloy',f,.003)
    a.box(p+n*.047,(.719,.36,.014),'black',.011,.002,f)
    for s in SIDES:
        for j in SIDES:
            a.bolt(q+u*.47*s+v*.189*j+n*.034,n,.011,'alloy',True)
        a.pipe([(s*.47,.137,1.573),(s*.562,.137,1.573),(s*.562,.23,1.162),
                (s*.479,.23,1.113)],.021,'orange',.055,14)
        a.pipe([(s*.436,-.108,1.427),(s*.474,-.311,1.427),
                (s*.34,-.311,.946),(s*.334,-.18,.91)],.025,'brass',.055)
    # Hinged sun visor, with a warm integral work strip under the rim.
    b=Batch("Visor",(0,.133,1.677))
    b.box((0,.259,1.694),(1.013,.308,.045),'ivory',.041,.006)
    b.box((0,.387,1.674),(.923,.061,.055),'ink',.016,.005)
    b.box((0,.383,1.644),(.812,.025,.007),'tube',.009,.002)
    b.box((0,.284,1.72),(.793,.068,.011),'orange',.012,.003)
    for s in SIDES:
        b.shaft((s*.368,.13,1.67),(s*.506,.13,1.67),.043,'ink')
    # A high-contrast mechanical gauge works without its display battery.
    d=p+u*.45+v*.041+n*.031
    a.turn(d,n,[(0,.095),(.033,.102),(.047,.101),(.052,.09)],'brass',40)
    a.shaft(d+n*.048,d+n*.055,.088,'black',40)
    a.shaft(d+n*.054,d+n*.058,.082,'ivory',40)
    for i in range(26):
        phi=(i-12.5)*.176
        axis=u*sin(phi)+v*cos(phi)
        normal=u*cos(phi)-v*sin(phi)
        major=i%5==0
        a.box(d+n*.059+axis*(.064 if major else .067),
              (.006 if major else .003,.017 if major else .012,.002),'ink' if i<23 else 'ocean',0,0,frame(normal,axis))
        if i>=23:
            a.box(d+n*.059+axis*.077,(.013,.006,.002),'ocean',0,0,frame(normal,axis))
    origin=d+n*.064
    needle=Batch("Needle",origin)
    needle.prism(origin,[(-.007,-.024),(.007,-.024),(.003,.071),(-.003,.071)],.003,'orange',f)
    a.shaft(origin-n*.009,origin+n*.009,.012,'seal')
    a.bolt(origin+n*.01,n,.007,'alloy')
    code(a,d-v*.153+n*.009,f,.061,'ivory')


def distance():
    a=Batch("Distance")
    cantilever(a,True)
    a.box((0,0,.646),(.995,.457,1.035),'ink',.061)
    a.box((0,.16,.942),(1.,.226,.156),'orange',.025)
    a.box((0,0,1.389),(1.02,.525,.571),'ivory',.054)
    a.box((0,.267,1.397),(.906,.024,.383),'ink')
    a.shaft((.292,.174,.307),(.292,.174,.88),.092,'ivory',10)
    a.box((0,.28,1.655),(.913,.041,.031),'orange')
    tether(a,True)


frame_and_cradle()
vessel()
cartridge()
regulator()
controls()
instrument()
distance()
total=0
for part in groups:
    ob=part.finish()
    if part.name=="Distance":ob.hide_set(True)
    total+=sum(len(poly.vertices)-2 for poly in ob.data.polygons)
publish.NAME='proof_panel'
publish.SRC=here
publish.DEST=here.parents[1]/'assets/seal_test'
publish.export(groups,total)
manifest=publish.DEST/'manifest.json'
record=json.loads(manifest.read_text())
record.update(source='art/seal_test/proof_panel.blend',generator='art/seal_test/build.py',
              runtime='assets/seal_test/proof_panel.glb',
              authorship='Original Lunar Frontier H01 service hardware, reusing the lander enamel finish.',
              lod='Distance mesh and standard native mesh LOD. Gauge, folded witness port, gloved switches and valve have independent pivots.')
manifest.write_text(json.dumps(record,indent=2)+'\n')
