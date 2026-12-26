"""Consumables, food, field safety and respiratory equipment for the Hearth cabin."""
from math import sin,cos,pi,tau,sqrt
from random import Random
from fabricate import X,Y,Z,Basis,V,TOP,wall,rod,bar,hose,flex,sheet,part
from hatches import pipe_union,crest,instrument
from cabin import wall_face,writing_table,cargo_drawer,travel_mug,impeller,soft_case,tabletop


def grow(g,seed):
    """Seven to twelve blades with bent midribs, bilateral leaf veins and rolled tips."""
    rng=Random(seed)
    scale=rng.uniform(.76,1.19)
    n=rng.randint(9,13)
    for i in range(n):
        order=i/n
        a=i*2.4+rng.uniform(-.38,.38)
        h=g.at(rng.uniform(-.027,.027),rng.uniform(-.026,.026),.006,a)
        span=rng.uniform(.123,.21)*scale*(1-order*.63)
        lift=rng.uniform(.155,.271)*scale*(.8+order*.5)
        droop=(1-order)*.911
        width=.049*scale*rng.uniform(.81,1.17)
        twist=rng.uniform(-.7,.7)
        def point(t,w):
            v=w*width*(.056+sin(pi*t)**.98)*(.79+.21*t)
            u=span*(.217*t+.783*t**1.37)+abs(v)*.076*sin(t*8*pi)
            z=lift*t*(1-droop*t*t)+.176*abs(v)+v*t*twist+.007*sin(5*t)
            return h.p(u,v,z)
        rows=[[point(t/9,w) for w in [-1,-.47,0,.47,1]] for t in range(10)]
        sheet(rows,'leaf' if i<6 else 'sage',True)
        hose([point(t/9,0)+Z*.001 for t in range(8)],.0018,'twig' if i>5 else 'sage',4)
    g.rim((0,0,.009),.072,.055,.018,'iron',20)
    g.disc((0,0,.005),.057,.012,'rubber',20)


def planter(f):
    """Low closed-loop aeroponics tray. A full observation port is still accessible."""
    part('HabNursery')
    f.plate((0,1.264,.281),(2.074,.739,.557),'blue',.087,.018,6)
    f.plate((0,1.527,.288),(2.103,.163,.607),'shell',.052,.013)
    f.plate((0,1.641,.289),(1.988,.131,.551),'iron',.036,.009)
    f.plate((0,1.702,.294),(1.943,.062,.502),'shadow',.028,.007)
    f.plate((0,1.578,.599),(.746,.139,.055),'graphite',.032,.007)
    f.label('GREENHOUSE',0,1.58,.629,.047,'white',gap=.398)
    for sign in [-1,1]:
        cargo_drawer(f,sign*.525,1.232,.545,.938,.393,'WATER' if sign<0 else 'FEED','linen','mint')
        f.handhold(sign*.754,1.52,.562,.33,.106,.017,'titanium')
        f.plate((sign*.56,1.437,.595),(.174,.027,.018),'aqua',.009,.002)
    g=tabletop(f,1.736)
    for i in range(6):
        grow(g.at((i-2.5)*.311,-.298+.036*sin(i*4),.001),4367+i*53)
    for x in (-.925,.925):
        f.plate((x,2.291,.048),(.105,1.235,.11),'slate',.024,.006)
        f.handhold(x,2.426,.104,.792,.083,.015,'white',True)
        f.studs(x,2.255,.105,.057,1.042,.009)


def galley(f):
    part('HabGalley')
    g=writing_table(f,1.794,2.092,.735)
    f.plate((0,1.312,.351),(2.019,.738,.72),'graphite',.056,.013)
    for i in [-1,1]:
        for k in range(2):
            code=(('MEALS','SUPPLY'),('UTENSILS','WASTE'))[int(i>0)][k]
            cargo_drawer(f,.493*i,1.154+k*.304,.721,.934,.271,code,'linen','bay')
    # Sealed hot-water and coffee dispenser. A low shelf catches stray droplets.
    f.plate((.571,2.04,.237),(.672,.651,.362),'blue',.059,.014,5)
    f.plate((.571,2.095,.43),(.584,.531,.064),'slate',.051,.008)
    f.plate((.573,2.261,.314),(.684,.207,.474),'shell',.069,.012)
    f.plate((.571,2.266,.548),(.597,.126,.051),'graphite',.034,.009)
    f.label('WATER',.472,2.27,.576,.037,'aqua',gap=.31)
    for j,m in enumerate(['orange','mint']):
        f.disc((.697+j*.094,2.27,.588),.032,.032,m,20)
        f.stud(.697+j*.094,2.27,.607,.012)
    g.plate((.574,-.571,.032),(.596,.273,.063),'iron',.029,.009)
    for i in range(12):
        g.plate((.366+i*.038,-.604,.064),(.018,.167,.016),'chute',.006,.002,1)
    for k in [-1,1]:
        g.disc((.578+k*.125,-.522,.351),.044,.059,'titanium',16)
        g.disc((.578+k*.125,-.522,.311),.025,.032,'iron',16)
    travel_mug(g.at(0,0,.073),.455,-.573,'mint',-.091)
    # Recessed meal warmer and ceramic, lidded sample bowls.
    g.plate((-.379,-.387,.021),(1.009,.503,.044),'iron',.083,.013,6)
    g.plate((-.379,-.387,.036),(.963,.46,.027),'smoke',.059,.009,5)
    g.rim((-.583,-.349,.049),.155,.15,.006,'white',34,.001)
    g.rim((-.19,-.349,.049),.157,.152,.006,'shadow',34,.001)
    for i in range(4):
        g.disc((-.382+i*.087,-.572,.061),.026,.022,'titanium',16)
        g.line((-.382+i*.087,-.573),(-.382+i*.087,-.559),.073,.005,'ink')
    g.plate((-.602,-.58,.052),(.105,.015,.007),'gold',.004,.001,1)
    for i in range(2):
        x,y,z=[(-.578,-.348,.053),(-.564,-.345,.151)][i]
        g.radial((x,y,z),[(.083,0),(.09,.017),(.129,.082),(.13,.093),(.117,.103)],
                 'shell',30)
        g.disc((x,y,z+.106),.127,.019,'quilt' if i else 'slate',26)
    # Peel-top drink capsules retained by a rail below the sill.
    for j in range(3):
        x=-.258+j*.132
        g.disc((x,-.122,.131),.047,.246,'shadow',20)
        g.disc((x,-.122,.249),.051,.032,['bay','bright','blue'][j],20)
    f.handhold(-.109,1.926,.146,.402,.055,.012,'iron')


def cylinder(f,x,z,lo,hi,r,col,band):
    """A replaceable bottle with rolled shoulders, collar and two hold-downs."""
    pos=f.p(x,0,z)
    g=TOP.at(pos.x,pos.y,0)
    g.radial((0,0,0),[(.46*r,lo),(.81*r,lo+.029),(.99*r,lo+.089),
              (r,lo+.13),(r,hi-.134),(.94*r,hi-.092),(.776*r,hi-.047),
              (.477*r,hi-.017),(.364*r,hi),(.364*r,hi+.056)],col,26)
    for i,h in enumerate([lo+.201,hi-.221]):
        g.disc((0,0,h),r+.008,.061,'graphite',24)
        g.disc((0,0,h+.024),r+.01,.016,'bright',24)
        f.plate((x,h,z-r),(.276,.117,.157),'slate',.023,.006)
        f.plate((x,h,z+r+.012),(.061,.066,.022),'titanium',.007,.003)
    g.disc((0,0,hi-.117),r+.004,.078,band,24)
    g.disc((0,0,hi+.059),r*.58,.043,'iron',12)
    g.disc((0,0,hi+.092),r*.379,.029,'brass',12)
    return f.p(x,hi+.098,z)


def environmental(f):
    """Main air loop. Two spare bottles feed a guarded centrifugal blower."""
    part('HabLifeSupport')
    f.plate((0,1.978,.271),(2.118,2.146,.561),'blue',.089,.016,5)
    f.plate((0,2.034,.554),(2.059,2.006,.109),'slate',.072,.011,5)
    f.frame((0,2.018,.599),(2.094,2.127,.164),(1.939,1.934),
            'shell',.092,.059,.018,5)
    f.plate((0,2.919,.644),(1.886,.175,.123),'graphite',.045,.009)
    f.label('LIFE SUPPORT',-.262,2.918,.708,.078,'white',gap=.364)
    f.plate((.667,2.921,.706),(.338,.047,.021),'aqua',.009,.003)
    f.plate((0,1.186,.617),(1.926,.258,.078),'graphite',.029,.007)
    for k in range(28):
        f.plate((.065*(k-13.5),1.18,.664),(.027,.157,.027),'iron',.008,.003,1)
    f.plate((-.471,2.089,.61),(.945,1.435,.121),'chute',.067,.009)
    # Exposed paired bottles. Bottom drains return to a common tray.
    for k in range(2):
        x=-.671+k*.412
        p=cylinder(f,x,.843,1.425,2.51,.167,'shell','mint' if not k else 'bay')
        flex([p,p+Z*.067,f.p(x+.077,2.767,.821),f.p(x+.153,2.766,.743),
              f.p(x+.149,2.714,.657)],.027,'brass' if k else 'rubber',12)
        f.plate((x,1.969,1.006),(.212,.264,.033),'slate',.033,.006)
        f.label('O2' if not k else 'N2',x,1.986,1.026,.072,'white')
        f.plate((x,1.912,1.024),(.142,.018,.013),'aqua' if not k else 'gold',.006,.002)
        f.disc((x,1.715,1.012),.081,.038,'iron')
        f.disc((x,1.715,1.032),.067,.014,'white')
        for j in range(9):
            a=pi*.89-j*pi*.096
            f.line((x+.046*cos(a),1.715+.046*sin(a)),(x+.056*cos(a),1.715+.056*sin(a)),
                   1.041,.003,'ink')
        f.line((x,1.715),(x+.026,1.758),1.042,.007,'bay')
        f.disc((x,1.715,1.044),.008,.008,'iron')
    f.handhold(-.464,1.397,.688,.837,.354,.024,'orange')
    f.plate((.494,2.377,.612),(.856,.879,.133),'linen',.082,.013)
    impeller(f,.491,2.376,.679,.334)
    f.studs(.495,2.381,.682,.709,.71,.016,hero=True)
    f.plate((.505,1.627,.618),(.837,.569,.125),'shadow',.049,.011)
    instrument(f,.302,1.627,.678,2)
    for j in range(2):
        pipe_union(f,.698,1.494+j*.257,.68,.088,'orange' if not j else 'mint')
    for s in [-1,1]:
        f.plate((s*1.003,2.318,.698),(.065,.785,.053),'iron',.022,.006)
        f.handhold(s*1.007,2.307,.737,.65,.091,.017,'orange',True)


def sample_return(f):
    """A capture bench opposite the nursery. Latches retain the geological samples."""
    part('HabSampleReturn')
    f.plate((0,1.278,.299),(2.091,.736,.627),'slate',.059,.011)
    f.plate((0,1.579,.381),(2.115,.147,.803),'blue',.067,.017,5)
    f.plate((0,1.672,.383),(2.039,.078,.757),'shell',.038,.011,5)
    for i in range(3):
        cargo_drawer(f,(i-1)*.664,1.255,.637,.615,.446,'GEO '+str(i+1),'linen','saffron')
    g=tabletop(f,1.712)
    for j in range(4):
        x=(j-1.5)*.46
        g.disc((x,-.382,.02),.196,.061,'iron',20)
        g.disc((x,-.382,.059),.152,.056,'rubber',24)
        g.radial((x,-.382,.056),[(.126,0),(.137,.025),(.14,.196),(.113,.224),
                 (.107,.251),(.091,.263)],'titanium',26)
        g.disc((x,-.382,.223),.146,.051,'bay' if j==2 else 'blue',24)
        g.disc((x,-.382,.325),.123,.073,'graphite',12)
        g.disc((x,-.382,.371),.111,.041,'linen',12)
        g.label('R0'+str(j+1),x,-.386,.394,.044,'ink')
        for side in [-1,1]:
            g.plate((x+side*.151,-.384,.114),(.053,.073,.151),'iron',.017,.005)
            g.plate((x+side*.145,-.384,.179),(.072,.067,.042),'bright',.011,.005)
    f.handhold(0,1.651,.762,1.53,.116,.019,'orange')
    for s in [-1,1]:
        f.plate((.921*s,2.252,.066),(.159,1.384,.161),'blue',.046,.009)
        f.handhold(.921*s,2.375,.144,.863,.098,.019,'titanium',True)
        f.plate((.921*s,2.936,.154),(.091,.038,.037),'task',.011,.003)


def spare_helmet(f):
    """Service dome on a cradle. Transparent coupling is capped for storage."""
    # The visor is a nested spherical segment. Its perimeter follows two
    # concentric angular ranges instead of intersecting a planar frame.
    def dome(rx,ry,rz,start,end,lo,hi,mt):
        return [[f.p(rx*sin(t)*cos(a),ry*sin(a),rz*cos(t)*cos(a))
                 for i in range(25) for t in [start+(end-start)*i/24]]
                 for j in range(17) for a in [lo+(hi-lo)*j/16]]
    shell=dome(.212,.219,.219,-pi,pi,-1.329,1.54,'shell')
    sheet(shell,'shell')
    sheet(dome(.22,.233,.228,-1.373,1.373,-.656,.689,'graphite'),'graphite')
    glass=dome(.223,.239,.236,-1.228,1.228,-.556,.593,'visor')
    sheet(glass,'visor')
    for edge in (glass[0],glass[-1],[row[0] for row in glass],[row[-1] for row in glass]):
        hose(edge,.011,'titanium',8)
    mount=tabletop(f,0)
    for z,r,t,mt in [(.211,.054,.023,'iron'),(-.212,.178,.037,'blue'),
                     (-.243,.165,.045,'bright'),(-.262,.189,.027,'iron')]:
        mount.disc((0,0,z),r,t,mt,26)
    for s in (-1,1):
        g=Basis(f.p(s*.196,0,0),-s*f.n,f.v)
        g.disc((0,0,.011),.087,.039,'graphite',24)
        g.disc((0,0,.039),.074,.033,'bay',22)
        g.stud(0,0,.062,.042,hero=True)
        g.plate((0,-.12,.036),(.052,.127,.037),'iron',.016,.004)
        g.plate((0,-.171,.062),(.069,.033,.021),'bright',.011,.004)
        f.plate((s*.142,.123,.167),(.068,.059,.038),'slate',.021,.006)
        f.plate((s*.142,.122,.19),(.046,.028,.015),'soft',.009,.003)


def field_jacket(f):
    """An unoccupied, slumped shell with flexible sleeves and stitched pockets."""
    # A shaped hanger supports a folded jacket. Move the cross sections slightly
    # so that relaxed fabric reads separately from the rigid equipment around it.
    coat=[(-.531,.194,.084),(-.514,.229,.119),(-.491,.238,.121),(-.452,.234,.112),
          (-.373,.232,.099),(-.327,.222,.112),(-.316,.232,.103),(-.299,.217,.093),
          (-.183,.24,.103),(-.041,.263,.129),(.065,.242,.133),(.106,.192,.113),
          (.141,.133,.082),(.167,.109,.075)]
    def surface(spec,mt):
        rows=[]
        for height,w,d in spec:
            row=[]
            for i in range(37):
                a=2*pi*i/36
                k=.007*sin(9*a+height*4)+.009*sin(5*a-height)+.004*cos(13*a+height*6)
                row.append(f.p((w+k)*cos(a),height+.008*sin(7*a+height*2),-(d+k)*sin(a)))
            rows.append(row)
        sheet(rows,mt)
    surface(coat,'canvas')
    surface([(.117,.138,.098),(.162,.141,.102),(.207,.119,.09)],'indigo')
    surface([(-.519,.246,.123),(-.472,.245,.125)],'indigo')
    surface([(-.119,.264,.127),(-.068,.269,.133)],'sheet')
    # Both sleeves are softly gathered at the elbows, with reflective bars.
    for s in (-1,1):
        def p(l,h,d):
            return f.p(s*l,h,d)
        path=[p(.205,.023,-.014),p(.274,-.003,-.026),p(.302,-.109,-.028),
              p(.308,-.206,.011),p(.287,-.302,.078),p(.244,-.369,.122),p(.204,-.454,.132)]
        flex(path,.084,'canvas',14,4)
        for i,t,color,length in [(1,.47,'sheet',.038),(2,.86,'canvas',.012),
                                  (3,.14,'canvas',.017),(4,.59,'sheet',.042),(5,.78,'indigo',.046)]:
            u=path[i].lerp(path[i+1],t)
            v=(path[i+1]-path[i]).normalized()*length/2
            rod(u-v,u+v,.088,color,14,.002)
        h=f.at(s*.124,-.251,.143,s*-.184)
        h.plate((0,0,0),(.156,.149,.026),'canvas',.026,.006)
        h.plate((0,.048,.014),(.161,.052,.017),'indigo',.011,.003)
        h.disc((0,.047,.031),.009,.012,'titanium',10)
    f.plate((0,-.157,.139),(.026,.642,.028),'indigo',.009,.003)
    f.plate((0,-.156,.154),(.009,.619,.006),'iron',.004,.002)
    f.plate((0,.073,.166),(.023,.061,.015),'titanium',.006,.002)
    f.plate((-.122,.016,.137),(.147,.076,.022),'indigo',.012,.004)
    crest(f,-.12,.016,.15,.062,'sheet')
    flex([f.p(0,.138,0),f.p(.008,.229,.014),f.p(.018,.252,0),
          f.p(.004,.254,-.036),f.p(-.013,.215,-.051)],.012,'iron',10)
    rod(f.p(-.266,.062,-.014),f.p(0,.179,-.022),.022,'titanium')
    rod(f.p(.266,.062,-.014),f.p(0,.179,-.022),.022,'titanium')


def field_gear(f):
    part('HabFieldGear')
    f.plate((0,2.004,.149),(2.082,2.122,.311),'blue',.082,.015)
    f.plate((0,2.058,.308),(1.933,1.906,.055),'chute',.063,.012)
    f.plate((0,1.17,.433),(2.062,.514,.891),'slate',.057,.011)
    for i in range(2):
        cargo_drawer(f,(-.484 if not i else .484),1.165,.869,.912,.37,
                     'EQUIP' if not i else 'SPARES','linen','mint')
    f.plate((0,1.446,.466),(2.106,.101,.896),'shell',.035,.009)
    f.plate((0,2.965,.442),(2.096,.127,.836),'linen',.033,.008)
    for x in [-.973,.973]:
        f.plate((x,2.177,.427),(.094,1.424,.802),'linen',.026,.009)
        f.handhold(x,2.259,.806,.819,.094,.018,'orange',True)
    f.plate((-.422,2.284,.422),(.886,.097,.824),'blue',.032,.007)
    f.plate((-.424,2.327,.609),(.731,.046,.431),'iron',.015,.005)
    spare_helmet(f.at(-.438,2.615,.589))
    soft_case(f,-.404,1.813,.806,.728,.513,.429,'quilt','indigo','MED')
    f.plate((-.751,2.274,.826),(.206,.094,.018),'orange',.014,.002)
    f.label('MED',-.751,2.278,.837,.041,'ink')
    f.plate((.018,2.21,.425),(.053,1.443,.811),'slate',.018,.005)
    rod(f.p(.031,2.738,.504),f.p(.973,2.738,.504),.027,'titanium')
    field_jacket(f.at(.489,2.501,.537))
    f.plate((.529,1.644,.337),(.588,.232,.092),'shadow',.047,.007)
    f.handhold(.519,1.656,.397,.433,.093,.014,'bright')
    f.label('EVA PREP',.514,2.962,.868,.055,'ink')
    f.label('SPARE',-.44,2.962,.868,.055,'ink')


def endcaps():
    # Facing each end of the cabin are two cabinet returns. These are the
    # most visible surfaces during a normal walk from one doorway to the other.
    part('HabBerth')
    f=wall('y',1,-2.46,-2.204)
    f.plate((0,2.273,.008),(.727,1.123,.032),'blue',.087,.006)
    f.plate((0,2.29,.029),(.663,1.054,.021),'linen',.062,.005)
    # A field print is an original relief. The ink sits on the panel surface.
    p=f.at(0,2.372,.041)
    p.plate((0,0,0),(.576,.694,.008),'indigo',.027,.002)
    p.disc((.074,.094,.006),.162,.004,'bay',36,.001)
    for i in range(17):
        a=pi*2*i/17
        x=.199*cos(a-.24)
        y=.09+.191*sin(a-.24)
        if y>.055:
            p.disc((x,y,.006),.006,.001,'sheet',7,0)
    for j,mt in enumerate(['slate','shadow','linen']):
        line=[(-.286,-.314),(.286,-.314)]
        for k in range(23):
            u=k/22
            line.append((.286-u*.572,.023-.125*j+.045*sin(8*u+j*2)
                         +.013*cos(37*u-j*3)+.014*cos(16*u+j*4)))
        p.ink(line,.009+j*.001,mt)
    f.label('HEARTH',0,1.933,.042,.048,'ink',gap=.738)
    f.studs(0,2.277,.045,.574,.942,.011)
    f.handhold(0,1.56,.003,.452,.074,.017,'titanium')
    part('HabStores')
    f=wall('y',1,-2.469,2.351)
    f.plate((0,1.993,.011),(.472,1.821,.069),'slate',.079,.012)
    f.plate((0,2.623,.043),(.383,.371,.027),'linen',.038,.005)
    f.label('CT',0,2.669,.06,.104,'ink',gap=.29)
    f.stripes(0,2.529,.06,.311,.051,'bay',7)
    f.handhold(0,2.002,.043,.549,.086,.021,'orange',True)
    for j in range(8):
        f.plate((0,1.258+.041*j,.047),(.273,.02,.031),'chute',.007,.002,1)
    part('HabLifeSupport')
    f=wall('y',-1,-2.45,2.409)
    f.plate((0,2.078,.018),(.409,1.538,.06),'shadow',.071,.01)
    f.plate((0,2.511,.052),(.325,.495,.024),'blue',.043,.005)
    f.label('AIR',0,2.564,.067,.076,'white')
    f.plate((0,2.386,.065),(.214,.035,.019),'aqua',.008,.002)
    for j in range(11):
        f.plate((0,1.548+j*.048,.053),(.298,.025,.031),'iron',.009,.002,1)
    f.studs(0,2.083,.053,.344,1.318,.012)
    part('HabFieldGear')
    f=wall('y',-1,-2.487,-2.285)
    f.plate((0,2.192,.011),(.626,1.163,.041),'slate',.054,.009)
    f.plate((0,2.315,.032),(.544,.788,.031),'linen',.047,.006)
    f.frame((0,2.325,.051),(.481,.675,.021),(.431,.613),'iron',.043,.032,.003,4)
    f.label('MED',0,2.111,.056,.069,'ink')
    f.plate((0,2.406,.062),(.308,.304,.037),'bay',.059,.007)
    f.line((-.088,2.406),(.088,2.406),.082,.054,'white')
    f.line((0,2.318),(0,2.494),.082,.054,'white')
    f.handhold(0,1.769,.032,.399,.079,.015,'titanium')
