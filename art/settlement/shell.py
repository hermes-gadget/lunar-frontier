"""Broad 10 m pressure bodies, air bridge, observation ports and guide rails."""
from math import pi,tau,sin,cos
from fabricate import X,Y,Z,V,TOP,Basis,part,wall,rod,bar,hose,flex
from hull import arc_shell,port
from yard import jack
from hatches import crest,pressure_wheel,pipe_union,instrument,lamps
import shared as s
from shared import BAYS,OUTER,WALL,bay,marker,lamp,hitbox,louver,plate_label


def collar(y):
    f=wall('y',1,y)
    part(s.MODULE+'Rings')
    f.frame((0,2.422,0),(8.397,4.227,.156),(8.079,3.884),'graphite',1.237,1.077,.018,9)
    f.frame((0,2.422,.006),(8.428,4.264,.059),(8.309,4.146),'iron',1.253,1.19,.007,9)
    for side in [-1,1]:
        f.frame((0,2.422,side*.079),(8.349,4.176,.031),(8.177,4.014),
                'titanium',1.21,1.134,.006,8)
        g=wall('x',side,4.173,y*side)
        for z in (1.593,3.152):
            g.plate((0,z,.035),(.312,.239,.163),'iron',.042,.01)
            g.plate((0,z,.118),(.23,.157,.049),'linen',.029,.006)
            for k in [-1,1]:
                g.stud(.061*k,z,.144,.023,hero=True)
    if abs(y)>4.5:
        return
    f.frame((0,2.37,0),(7.551,3.34,.173),(7.181,3.03),'blue',.916,.744,.019,8)
    f.frame((0,2.376,0),(7.273,3.109,.098),(7.155,3.007),'shell',.766,.708,.011,7)
    for side in [-1,1]:
        g=wall('x',-side,-3.578,-side*y)
        g.plate((0,2.355,.022),(.113,1.464,.074),'slate',.035,.006)
        g.plate((0,2.444,.058),(.053,.773,.029),'soft',.019,.004)
        for z in [1.854,2.962]:
            g.stud(0,z,.061,.019,hero=True)


def pressure_side(side,index,open_port):
    y=BAYS[index]
    w=2.34
    f=wall('x',side,0,y*side)
    part(s.MODULE+'Jacket')
    for d,a,mt in [(WALL,.072,'linen'),(WALL+.071,.231,'graphite'),
                   (OUTER-.081,.081,'shell')]:
        size=(w-.019,1.965,a)
        pos=(0,2.305,d+a*.5)
        if open_port:
            f.frame(pos,size,(1.767,1.242),mt,.046,.264,.011,7,(0,.136))
        else:
            f.plate(pos,size,mt,.049,.011,4)
    for upper in [True,False]:
        radius=1.196 if upper else .908
        center=side*(OUTER-radius)
        z=3.287 if upper else 1.323
        start,end=(0,pi*.5) if upper else (-pi*.5,0)
        arc_shell(center,z,side,radius-.064,radius-.323,y,w,start,end,'blue',14)
        arc_shell(center,z,side,radius-.321,radius-.38,y,w-.014,start,end,
                  'linen' if upper else 'slate',14)
        panels=[(.003,.169,'thermal'),(.183,.732,'shell'),(.749,1.293,'frost'),
                (1.307,1.56,'shadow')] if upper else [
                (-1.561,-1.14,'iron'),(-1.129,-.67,'slate'),(-.654,-.387,'thermal'),
                (-.367,-.014,'linen')]
        for a,b,mt in panels:
            depth=radius-(.021 if mt=='thermal' else -.004)
            arc_shell(center,z,side,depth,radius-.074,y,w-.023,a,b,mt,max(3,round((b-a)*12)))
        if not upper:
            continue
        for a in [.389,1.12]:
            h=Basis((center+side*radius*cos(a),y,z+radius*sin(a)),
                    side*Y,(-side*sin(a),0,cos(a)))
            for k in [-1,1]:
                h.stud(.934*k,0,.006,.026,hero=True)
                h.plate((.901*k,.097,.026),(.162,.054,.071),'titanium',.021,.004)
                h.stud(.939*k,.097,.066,.017)
        h=Basis((center+side*radius*cos(.938),y,z+radius*sin(.938)),
                side*Y,(-side*sin(.938),0,cos(.938)))
        h.plate((0,0,.019),(1.744,.31,.062),'shadow',.052,.009)
        h.plate((0,0,.059),(1.571,.238,.041),'chute',.041,.006)
        for j in range(18):
            h.plate(((j-8.5)*.081,0,.083),(.041,.249,.029),'slate',.012,.003,1)
    part(s.MODULE+'Windows')
    if open_port:
        port(f,(0,2.441),1.767,1.242,OUTER,WALL,False)
        marker('Window'+('L' if side<0 else 'R')+str(index+1),(OUTER*side,y,2.441))
        # Low suns project over the aperture via a fixed double-skinned eyebrow.
        h=f.at(0,3.226,OUTER+.012)
        h.plate((0,0,.118),(2.047,.111,.377),'blue',.047,.012)
        h.plate((0,.041,.181),(1.982,.079,.346),'linen',.037,.009)
        h.plate((0,-.057,.274),(1.806,.043,.074),'iron',.016,.005)
        for j in [-1,1]:
            bar(h.p(.918*j,-.213,.024),h.p(.918*j,.013,.272),.04,.047,'titanium',.009,.003)
            h.stud(j*.927,.016,.313,.018)
        f.handhold(0,1.504,OUTER+.033,.83,.122,.022,'orange')
        f.plate((-.716,1.52,OUTER+.028),(.297,.106,.063),'slate',.021,.005)
        f.plate((-.716,1.524,OUTER+.064),(.214,.041,.024),'aqua',.011,.003)
        f.label('0'+str(index+1),.741,1.532,OUTER+.003,.078,'ink',weight=.152)
    else:
        equipment(f,index)
    for y1 in [-1.036,1.036]:
        f.plate((y1,2.32,OUTER+.015),(.061,1.576,.042),'shadow',.023,.006)
        for z in (1.611,2.292,3.055):
            f.stud(y1,z,OUTER+.039,.015,hero=True)


def equipment(f,index):
    g=f.at(0,2.286,OUTER)
    if index==0:
        g.plate((0,0,.041),(1.958,1.516,.108),'linen',.087,.017,5)
        g.plate((.114,.024,.104),(1.557,1.317,.047),'shell',.069,.008,5)
        g.plate((-.785,.014,.102),(.171,1.397,.109),s.TRIM,.046,.008)
        g.label(s.CODE,.101,.184,.132,.497,'ink',weight=.144,gap=.21)
        g.label(s.ROLE,.107,-.278,.132,.119,'ink',weight=.155,gap=.319)
        g.plate((.114,-.483,.134),(1.187,.078,.029),s.TRIM,.017,.004)
        for sign in [-1,1]:
            g.handhold(-.786,sign*.342,.159,.406,.11,.024,'orange',True)
        g.studs(.104,.009,.132,1.417,1.175,.019,hero=True)
        return
    g.plate((0,0,.049),(1.921,1.496,.173),'blue',.087,.017)
    louver(g,-.412,.019,.153,.912,1.223,11,'shell','slate')
    g.plate((.45,.032,.134),(.686,1.282,.101),'linen',.046,.008)
    for j in range(3):
        y=(j-1)*.383
        g.plate((.439,y,.185),(.538,.31,.067),'graphite',.035,.007)
        pipe_union(g,.334,y,.224,.083,'mint' if j==1 else 'bay')
        pipe_union(g,.536,y,.224,.079,'slate')
    g.studs(0,0,.135,1.788,1.372,.019,hero=True)


def outer_spine():
    part(s.MODULE+'Jacket')
    for y in BAYS:
        TOP.plate((0,y,.573),(6.443,2.34,.336),'graphite',.062,.009)
        TOP.plate((0,y,4.257),(5.881,2.34,.31),'blue',.029,.007)
        TOP.plate((0,y,4.114),(5.866,2.323,.071),'linen',.046,.008)
        TOP.plate((0,y,4.449),(5.866,2.321,.078),'shell',.047,.009)
    part(s.MODULE+'LandingGear')
    for side in [-1,1]:
        for j,y in enumerate([-3.922,0,3.922]):
            jack(4.265*side,y,side,False,j+1+(3 if side<0 else 0))
        f=wall('x',side,4.058)
        f.plate((0,1.141,.053),(8.553,.244,.236),'iron',.061,.008)
        for i in range(2):
            x=side*(4.321+i*.023)
            z=1.103+i*.109
            hose([(x-side*.194,-4.273,z),(x-side*.057,-4.236,z),(x,-4.172,z),
                  (x,-4.025,z),(x,4.034,z),(x,4.182,z),(x-side*.057,4.243,z),
                  (x-side*.234,4.279,z)],.042,'thermal' if i else 'titanium',14)
        for j in range(13):
            y=.668*(j-6)
            f.plate((y,1.16,.234),(.105,.288,.182),'graphite',.024,.008)
            for z in (1.082,1.236):
                f.stud(y,z,.325,.016)
        for k in [-1,1]:
            f.plate((k*1.67,1.174,.278),(.581,.251,.158),'linen',.039,.006)
            for j in [-1,1]:
                pipe_union(f,k*1.67+j*.126,1.175,.371,.069,'bay' if j==1 else 'mint')
        marker('Service'+('L' if side<0 else 'R'),f.p(1.67,1.175,.414))


def deck():
    part(s.MODULE+'Deck')
    TOP.plate((0,0,.772),(7.454,10,.196),'graphite',.057,.009)
    for i in range(16):
        y=.625*(i-7.5)
        TOP.plate((0,y,.881),(2.267,.614,.038),'linen' if i%3 else 'shadow',.039,.006)
        TOP.studs(0,y,.901,2.122,.46,.01,finish='iron')
        for side in (-1,1):
            TOP.plate((side*2.494,y,.881),(2.471,.614,.038),'slate',.027,.004)
            TOP.plate((side*1.199,y,.881),(.117,.619,.031),'titanium',.014,.004,2)
            for k in range(5):
                TOP.plate((side*1.199,y+(k-2)*.118,.897),(.041,.073,.009),'chute',.016,.002,1)
            TOP.line((side*.956,y-.297),(side*.956,y+.297),.902,.021,
                     'white' if i%3 else s.TRIM)
            if i%2==0:
                TOP.plate((side*1.517,y,.901),(.138,.072,.006),'graphite',.021,.001,2)
                TOP.plate((side*1.517,y,.906),(.074,.024,.006),'iron',.006,.001,1)
    for end in [-1,1]:
        f=TOP.at(0,end*3.449,.904,0 if end>0 else pi)
        for j in range(2):
            for k in [-1,1]:
                f.line((0,.085+.095*j),(k*.243,-.015+.095*j),0,.032,'white')
    hitbox('Deck',(0,0,.774),(7.507,10,.252))
    hitbox('Sill',(0,0,.37),(7.332,9.892,.56))
    hitbox('Ceiling',(0,0,4.015),(7.596,9.9,.767))
    for side in [-1,1]:
        label='L' if side<0 else 'R'
        hitbox('Wall'+label,(side*3.868,0,2.292),(.612,9.814,3.471))
        for j,y in enumerate([-3.922,0,3.922]):
            hitbox('Anchor'+label+str(j),(side*4.246,y,.551),(.754,.826,1.098))


def rear_leaf(side):
    x=side*.472
    name=s.MODULE+'Rear'+('L' if side<0 else 'R')
    part(name,(x,-4.748,2.035))
    f=wall('y',-1,4.748)
    f.frame((x,2.035,0),(.932,2.307,.067),(.549,.617),'iron',.047,.132,.009,6,
            (side*.014,.326))
    if side==1:
        f.plate((0,2.035,0),(.017,2.284,.071),'seal',.007,.002)
    for view in [-1,1]:
        g=wall('y',view,-4.748*view)
        u=-view*side
        a=-view*x
        g.frame((a,2.035,.043),(.879,2.231,.043),(.561,.638),'shell',.039,.127,.009,6,
                (u*.014,.326))
        g.frame((a+.014*u,2.361,.069),(.681,.743,.045),(.531,.599),
                'graphite',.179,.116,.011,7)
        g.frame((a+.014*u,2.361,.089),(.6,.668,.033),(.506,.573),
                'titanium',.154,.109,.006,7)
        g.frame((a+.014*u,2.361,.09),(.53,.595,.029),(.477,.547),
                'rubber',.123,.095,.005,7)
        g.studs(a+.014*u,2.362,.094,.563,.603,.014,hero=True)
        g.plate((a-u*.386,2.036,.072),(.053,2.096,.027),s.TRIM,.018,.004)
        g.plate((a,2.907,.075),(.599,.214,.049),'linen',.028,.006)
        g.label(s.CODE+('-L' if side<0 else '-R'),a,2.934,.102,.064,'ink',weight=.128)
        g.plate((a,2.856,.104),(.259,.024,.013),'aqua',.008,.002)
        g.plate((a,1.843,.068),(.581,.148,.061),'blue',.031,.007)
        g.line((a-u*.164,1.843),(a+u*.151,1.843),.101,.016,'white')
        for i in [-1,1]:
            g.line((a+u*.151,1.843),(a+u*.068,1.843+i*.042),.101,.016,'white')
        g.plate((a,1.397,.067),(.657,.61,.051),'shadow',.083,.011,5)
        g.plate((a,1.418,.088),(.611,.539,.037),'linen',.052,.007,4)
        g.studs(a,1.415,.107,.494,.428,.013,hero=True)
        for i in range(3):
            g.plate((a,1.321+.077*i,.107),(.378,.033,.021),'shadow',.012,.003,2)
        g.stripes(a,1.044,.066,.591,.056,'ink',10)
    import fabricate
    f.ink([(x+side*.014+a,2.361+b) for a,b in fabricate.rect_loop(.539,.601,.119,7)],0,'pane')
    hitbox('Moving'+('L' if side<0 else 'R'),(x,-4.748,2.035),(.932,.214,2.3),
           'Rear'+('L' if side<0 else 'R'))


def rear():
    for side in (-1,1):
        rear_leaf(side)
    for view in [-1,1]:
        outside=view<0
        part(s.MODULE+'RearRing')
        f=wall('y',view,-4.748*view+.163)
        f.frame((0,2.423,0),(8.251,4.081,.082),(1.849,2.308),'shell' if outside else 'linen',
                1.133,.163,.013,9,(0,2.035-2.423))
        f.frame((0,2.035,.043),(2.362,2.723,.087),(1.823,2.287),
                'graphite',.303,.156,.017,7)
        f.frame((0,2.035,.069),(2.193,2.58,.069),(1.806,2.273),
                'titanium',.248,.146,.009,7)
        f.frame((0,2.035,.091),(1.971,2.408,.054),(1.809,2.273),
                'rubber',.198,.14,.006,7)
        for side in [-1,1]:
            x=side*1.048
            f.plate((x,2.032,.107),(.089,1.94,.051),s.TRIM,.027,.007)
            for y in [1.172,1.674,2.408,2.926]:
                f.plate((x,y,.134),(.169,.118,.073),'iron',.026,.006)
                for k in [-1,1]:
                    f.stud(x+k*.051,y,.173,.013,hero=True)
            u=side*1.486
            f.plate((u,2.072,.061),(.639,2.039,.046),'shadow',.093,.009,5)
            f.plate((u,2.072,.086),(.554,1.961,.041),'shell',.074,.007)
            f.studs(u,2.07,.109,.434,1.83,.013,hero=True)
            f.handhold(u-side*.211,1.975,.118,.798,.093,.019,'orange',True)
            f.plate((u,2.896,.108),(.393,.097,.013),'graphite',.019,.003)
            for j in range(3):
                f.plate((u+(j-1)*.107,2.896,.117),(.081,.039,.017),'aqua',.011,.003,2)
            if side>0:
                instrument(f,1.53,2.19,.109,4)
                louver(f,1.537,1.556,.103,.306,.399,5,'shadow')
            else:
                crest(f,u,2.547,.11,.229,s.TRIM)
                f.label(s.CODE,u,2.272,.109,.133,'ink',gap=.193,weight=.146)
                f.label('MANUAL',u,1.988,.11,.043,'ink',weight=.152)
            if outside:
                q=side*3.027
                louver(f,q,2.053,.051,1.323,1.699,12,'slate')
                f.handhold(q,1.093,.131,.793,.095,.024,'orange')
                f.plate((q,3.12,.057),(1.227,.179,.073),'graphite',.033,.006)
                f.label(s.ROLE,q,3.129,.097,.087,'white',gap=.299)
            else:
                q=side*2.051
                f.plate((q,2.013,.051),(.413,1.828,.069),'blue',.047,.009)
                f.plate((q,2.533,.081),(.323,.604,.057),'linen',.029,.005)
                for j in range(6):
                    f.plate((q,2.38+j*.061,.109),(.215,.022,.021),'iron',.009,.002,1)
                f.handhold(q,1.894,.086,.464,.091,.017,'orange',True)
                f.plate((q,1.416,.079),(.267,.257,.063),'graphite',.036,.006)
                pipe_union(f,q,1.416,.114,.077,s.TRIM)
        plate_label(f,s.ROLE if outside else 'LINK',0,3.239,.119,1.414,.202,'graphite','white')
        for x in [-.587,.587]:
            f.plate((x,3.239,.135),(.146,.041,.022),'aqua',.011,.003)
        lamps(f,0,3.513,.059,1.412)
        marker('RearKeypad'+('Out' if outside else 'In'),f.p(1.53,2.19,.223))
        pressure_wheel(f,s.MODULE+'RearDial'+('Outside' if outside else 'Inside'),-1.517,1.591,.109)
    marker('PortalRear',(0,-5,.9))
    for side in [-1,1]:
        hitbox('Return'+('L' if side<0 else 'R'),(side*2.508,-4.743,2.267),
               (3.216,.498,3.771))
    hitbox('Header',(0,-4.743,3.662),(1.813,.498,1.024))


def entrance():
    part(s.MODULE+'FrontRing')
    # The annular bridge covers the gap between hulls. Its central recess
    # receives the upstream module's powered rear door and projecting bypass.
    f=wall('y',1,4.746)
    f.frame((0,2.416,.015),(8.244,4.083,.221),(3.712,2.879),
            'shell',1.163,.523,.017,9,(0,-.102))
    f.frame((0,2.316,.177),(5.97,3.711,.194),(5.617,3.358),
            'graphite',.829,.641,.019,9)
    f.frame((0,2.316,.238),(6.06,3.786,.091),(5.966,3.686),
            'thermal',.869,.818,.008,8)
    # A narrow contact gasket reaches 73 mm into the adjoining endcap.
    f.frame((0,2.316,.277),(5.893,3.647,.093),(5.608,3.352),
            'rubber',.787,.641,.011,8)
    g=wall('y',-1,-4.65)
    g.frame((0,2.313,.039),(4.056,3.238,.109),(3.684,2.887),
            'blue',.717,.534,.016,8)
    for sign in (-1,1):
        q=sign*3.527
        f.plate((q,2.308,.128),(.765,1.891,.073),'shadow',.084,.011)
        f.plate((q,2.339,.165),(.644,1.737,.041),'linen',.043,.007)
        louver(f,q,2.543,.179,.539,.828,7)
        f.handhold(q,1.903,.188,.361,.073,.017,'orange')
        f.label(s.CODE,q,1.675,.188,.091,'ink',gap=.319)
        g.plate((sign*1.928,2.241,.1),(.063,1.711,.035),'soft',.012,.004)
        g.handhold(sign*2.122,2.109,.053,.894,.126,.026,'orange',True)
        hitbox('Entry'+('L' if sign<0 else 'R'),(sign*2.962,4.761,2.228),(2.433,.315,3.656))
    g.plate((0,3.762,.137),(2.556,.212,.094),'slate',.036,.007)
    g.label(s.CODE+' / '+s.ROLE,0,3.769,.186,.074,'white',gap=.399)
    marker('PortalFront',(0,5,.9))
    marker('Start',(0,3.473,.9))


def upper_deck():
    part(s.MODULE+'Radiators')
    # Broad transverse radiator arrays sit above the cabin, separated by a
    # ventilated warm spine with visible tie-down shoes and trace heaters.
    for y in BAYS:
        for side in (-1,1):
            q=TOP.at(side*1.483,y,4.485)
            q.plate((0,0,.057),(1.671,1.999,.106),'graphite',.097,.014)
            q.frame((0,0,.119),(1.577,1.904,.066),(1.405,1.743),
                    'titanium',.071,.047,.011,4)
            q.plate((0,0,.129),(1.432,1.784,.024),'chute',.051,.006)
            for i in range(19):
                q.plate((.071*(i-9),0,.157),(.032,1.692,.049),'slate',.009,.002,1)
            for k in (-1,1):
                q.plate((0,k*.376,.182),(1.466,.051,.032),'iron',.012,.004)
                q.studs(0,k*.377,.198,1.312,.034,.01)
            q.studs(0,0,.157,1.481,1.807,.017,hero=True)
            q.handhold(side*1.161,0,.031,1.762,.156,.029,'orange',True)
            for k in (-1,1):
                q.plate((side*1.161,k*.871,.031),(.241,.207,.061),'slate',.036,.007)
        g=TOP.at(0,y,4.482)
        if s.MODULE=='Workshop':
            g.plate((0,0,.11),(.994,1.99,.178),'blue',.079,.014)
            for k in (-1,1):
                x=.261*k
                rod(g.p(x,-.935,.319),g.p(x,.935,.319),.209,'linen',26,.041)
                for j in (-1,1):
                    rod(g.p(x,j*.644,.319),g.p(x,j*.727,.319),.223,'iron',22)
                    rod(g.p(x,j*.605,.319),g.p(x,j*.657,.319),.221,'mint',22)
                rod(g.p(x,-.984,.32),g.p(x,.984,.32),.089,'titanium',20)
        else:
            g.plate((0,0,.093),(.963,2.126,.194),'linen',.064,.013)
            g.plate((0,0,.194),(.836,1.976,.07),'blue',.043,.008)
            for i in range(11):
                g.plate((0,(i-5)*.169,.229),(.714,.113,.035),'iron',.021,.004,1)
            for j in [-1,1]:
                g.plate((j*.324,0,.247),(.061,1.871,.027),s.TRIM,.011,.003,1)
    for side in [-1,1]:
        x=.541*side
        rod((x,-4.461,4.629),(x,4.461,4.629),.037,'thermal',16)
        for j in range(9):
            y=(j-4)*1.077
            TOP.plate((x,y,4.587),(.11,.069,.175),'graphite',.011,.005,2)


def ceiling():
    part(s.MODULE+'Lighting')
    for idx,y in enumerate(BAYS):
        f=Basis((0,y,4.079),X,-Y)
        f.plate((0,0,.069),(2.459,2.122,.165),'blue',.119,.021,5)
        f.plate((0,0,.167),(2.337,2.016,.087),'shadow',.091,.014,6)
        f.frame((0,0,.187),(1.457,1.886,.151),(1.209,1.73),'shell',.158,.114,.014,6)
        f.plate((0,0,.222),(1.224,1.763,.067),'slate',.121,.011,5)
        f.plate((0,0,.244),(1.064,1.528,.049),'linen',.037,.009,5)
        f.studs(0,0,.272,.898,1.381,.022)
        for i in range(11):
            f.plate((0,(i-5)*.052,.271),(.599,.029,.021),'slate',.013,.003,2)
        f.label(s.CODE,0,-.539,.273,.087,'ink',gap=.33)
        for side in [-1,1]:
            x=.921*side
            f.plate((x,0,.218),(.316,1.903,.114),'graphite',.077,.012)
            f.plate((x,0,.278),(.246,1.772,.052),'task' if s.MODULE=='Workshop' else 'soft',
                    .061,.009,4)
            for j in [-1,1]:
                f.plate((x,j*.747,.301),(.287,.061,.044),'titanium',.009,.002,1)
            # Canted ceiling fairing doubles as diffused task lighting above desks.
            q=Basis((side*2.581,y,3.933),X*.927-Z*(.375*side),-Y)
            q.plate((0,0,.027),(1.216,2.071,.256),'slate',.071,.015,4)
            q.plate((0,0,.148),(1.146,2.009,.068),'linen',.059,.01)
            q.plate((0,0,.171),(.467,1.926,.078),'blue',.038,.009)
            q.plate((0,0,.214),(.256,1.783,.061),'sky' if s.MODULE=='Workshop' else 'soft',.039,.011)
            for sign in (-1,1):
                q.plate((.421*sign,0,.201),(.053,1.831,.031),s.TRIM,.013,.004)
        lamp(chr(65+idx),(0,y,3.648),(0,y,.9),
             (1,.808,.615) if s.MODULE=='Crew' else (.784,.913,1),139,(1.694,1.761))
    for side in [-1,1]:
        for j in range(3):
            x=side*(1.411+j*.172)
            z=3.811-j*.016
            rod((x,-4.449,z),(x,4.446,z),.048,['brass','iron','rubber'][j],16)
            for k in range(9):
                y=(k-4)*1.068
                rod((x,y-.046,z),(x,y+.046,z),.059,'titanium',12)
        for k in range(9):
            y=(k-4)*1.068
            TOP.plate((side*1.572,y,3.892),(.509,.073,.417),'graphite',.024,.007)
            TOP.plate((side*1.572,y,3.676),(.553,.107,.039),'linen',.021,.004)
    marker('RearLight',(0,-4.306,3.432))


def build():
    for y in [-4.628,-2.34,0,2.34,4.628]:
        collar(y)
    for j,y in enumerate(BAYS):
        for side in (-1,1):
            glazed=(side<0 or j in (1,2)) if s.MODULE=='Workshop' else (side<0 or j==3)
            pressure_side(side,j,glazed)
    outer_spine()
    upper_deck()
    deck()
    rear()
    entrance()
    ceiling()
