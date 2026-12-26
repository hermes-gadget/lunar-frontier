"""Front console, laminated restraint belt, load straps and life-support pack."""
from suitkit import *

def tether(b,path,width,thick,m,ref=X,stitch=True):
    # A flattened textile sweep. Transport the width axis around the shoulder.
    path=list(map(V,path))
    shell=loft(b,[(p,width*.5,thick*.5) for p in path],m,12,ref,.451)
    if stitch:
        for j in (1,5):
            cord(b,[row[j] for row in shell],.00108,'Dyneema',4)
    return shell

def belt(layer,inside=False):
    b=Piece(layer,'Pelvis')
    width=.931 if inside else 1.
    q=V((0,-.008,1.058))
    # A soft shield rolls out of the lower waist, with a cutaway for hip flexion.
    a=Piece(layer,torso_weights)
    rows=[(.912,.184,.141,'Tape'),(.922,.203,.15,'Slate' if inside else 'Canvas'),
          (.942,.214,.157,'Slate' if inside else 'Canvas'),(.979,.218,.153,'Slate' if inside else 'Cloud'),
          (1.006,.214,.151,'Slate' if inside else 'Cloud'),(1.057,.206,.144,'Canvas')]
    def gusset(i,t,p,c,d,n):
        p.z+=(1-i/5)*.057*abs(cos(t))**1.45
        p.y+=.0066*sin(t)*sin(3*t+.37*i)*(i not in (0,5))
        p.y-=max(0,-sin(t))**2*.024*(.19,.69,1.,1.,.632,.16)[i]
        return p
    skirt=loft(a,[(V((0,-.002,h)),x*width,y*width,ink) for h,x,y,ink in rows],
        'Canvas',n=40,axis=Z,shape=.856,warp=gusset)
    seam_loop(a,skirt,0,.00192,'Tape')
    for i in (5,15,26,34):
        cord(a,[row[i] for row in skirt],.0021,'Tape' if inside else 'Dyneema')
    rows=[(-.048,.211,.151,'Gasket'),(-.042,.221,.155,'Tape'),(-.036,.221,.157,'Charcoal'),
          (.026,.216,.153,'Tape'),(.034,.214,.149,'Slate'),(.04,.211,.147,'Slate')]
    surf=loft(b,[(q+Z*z,x*width,y*width,ink) for z,x,y,ink in rows],'Slate',44,shape=.858)
    for i in (1,3): seam_loop(b,surf,i,.00191,'Dyneema' if not inside else 'Tape')
    p=q+Y*.162*width-Z*.004
    b.box(p,(.123,.067,.026),'Guard',.011,.0023,FRONT)
    toggle(b,p+Y*.012,FRONT,.089,.051)
    for s in SIDES:
        b.box(p+X*s*.072,(.018,.073,.022),'RoleCloth',.003,.0018,FRONT)
        # Captive tether loops on both hip yokes.
        u=V((s*.693,.72,0))
        f=frame(Z.cross(u),Z)
        v=q+V((s*.165,.119,-.006))*width
        b.box(v,(.066,.086,.026),'Charcoal',.008,.0023,f)
        b.box(v+u*.012,(.032,.084,.011),'Dyneema',.004,.0012,f)
        for sign in SIDES:
            b.bolt(v+u*.019+Z*.029*sign,u,.005,'Oxide')
        b.pipe([v+Z*.006-f[0]*.021,v+u*.025-f[0]*.021-Z*.018,v+u*.024-Z*.056,
                v+u*.025+f[0]*.021-Z*.018,v+Z*.006+f[0]*.021],.0044,'Metal',.014,9)
        p2=q+X*s*.218*width-Y*.026
        b.box(p2,(.092,.083,.043),'Guard' if not inside else 'Tape',.009,.0025,side(s))
        b.box(p2+X*s*.022,(.061,.041,.006),'RoleCloth',.0022,.00077,side(s))

def straps():
    b=Piece('Pressure','Chest')
    for s in SIDES:
        path=[(s*.118,-.178,1.231),(s*.142,-.162,1.357),(s*.156,-.119,1.437),
              (s*.155,-.051,1.478),(s*.153,.018,1.477),(s*.15,.083,1.442),
              (s*.136,.118,1.392),(s*.115,.144,1.314),(s*.092,.143,1.226)]
        tether(b,path,.061,.021,'Slate')
        p=V((s*.14,.112,1.411))
        f=frame(-X,(0,-.581,.814))
        b.box(p,(.068,.078,.041),'Guard',.009,.0026,f)
        b.box(p+f[2]*.022,(.055,.073,.015),'Ceramic',.007,.0021,f)
        b.box(p+f[2]*.03,(.031,.051,.005),'RoleCloth',.004,.0008,f)
        b.bolt(local(p,f,0,-.014,.034),f[2],.0042,'Gasket')
        q=V((.17*s,-.006,1.479))
        b.box(q,(.066,.114,.03),'Ceramic',.011,.004)
        b.box(q+Z*.013,(.067,.033,.008),'RolePaint',.003,.001)
        b.bolt(q+X*s*.024+Y*.029+Z*.016,Z,.0044,'Oxide',True)
        b.pipe([q-Y*.044,q-Y*.091-Z*.026,q-X*s*.016-Y*.119-Z*.066,
            q-X*s*.018-Y*.183-Z*.071],.009,'Rubber',.017,10)

def console():
    b=Piece('Pressure','Chest')
    f=frame(-X,(0,-.209,.978))
    p=V((.0,.137,1.292))
    # Service unit tilts up so the wearer can see the upper edge controls.
    shape=[(-.154,-.053),(-.131,-.094),(.103,-.094),(.142,-.077),(.153,-.034),
           (.153,.058),(.114,.103),(-.104,.103),(-.154,.067)]
    b.prism(p,shape,.107,'Gasket',f,.006)
    b.prism(p+f[2]*.028,[(x*.976,y*.967) for x,y in shape],.081,'Ceramic',f,.0055)
    b.prism(p+f[2]*.062,[(x*.917,y*.881) for x,y in shape],.041,'Shell',f,.0039)
    q=local(p,f,.012,-.016,.082)
    b.box(q,(.219,.099,.021),'Guard',.014,.0023,f)
    b.box(q+f[2]*.011,(.205,.091,.009),'Dusk',.011,.0014,f)
    for j in (0,1):
        a=local(q,f,.041-j*.08,.002,.016)
        b.tag('dial'+str(j),a,.071,.069,f)
        for k in (-1,1): b.bolt(local(q,f,.093*k,.037*(1-j*2),.016),f[2],.0027,'Metal')
    # A protected red toggle and a tactile pressure selector.
    v=local(p,f,-.109,-.019,.084)
    b.box(v,(.041,.087,.023),'Guard',.005,.0014,f)
    b.box(v+f[2]*.012+f[1]*.019,(.026,.031,.007),'Well',.004,.0011,f)
    b.box(v+f[2]*.017+f[1]*.021,(.017,.024,.006),'Red',.003,.0007,f)
    b.turn(v-f[1]*.016,f[2],[(0,.019,'Gasket'),(.015,.019,'Coupler'),(.021,.016,'Well'),(.024,.014,'Guard')],'Oxide',16)
    b.box(v+f[2]*.026-f[1]*.014,(.007,.017,.005),'Metal',.002,.00063,f)
    # A common plate carries one personally assigned patch per visual layer.
    v=local(p,f,0,.056,.084)
    b.box(v,(.176,.052,.009),'Tape',.007,.0016,f)
    for role in ROLES:
        role_b=Piece(role+'EVA','Chest')
        role_b.tag(role,v+f[2]*.005,.152,.046,f)
    for s in SIDES:
        q=local(p,f,s*.116,.053,.085)
        b.box(q,(.024,.027,.01),'Gasket',.005,.0008,f)
        for j in (1,-1):
            b.box(q+f[2]*.006+f[1]*j*.005,(.016,.0042,.0021),'Pilot' if j>0 else 'Alert',.00082,0,f)
        p2=local(p,f,s*.093,-.091,.043)
        b.turn(p2,-f[1],[(-.018,.031,'Guard'),(.012,.031,'Oxide'),(.015,.028,'Metal'),
           (.024,.027,'Red' if s>0 else 'Reef'),(.032,.023,'Gasket'),(.037,.023,'Metal')],'Oxide',20)
        b.turn(p2-f[1]*.036,-f[1],[(0,.018,'Guard'),(.01,.019,'Gasket'),(.026,.015,'Guard')],'Guard',16)
        # Flexible service umbilicals run to the lower frame, below the arm.
        cur=Piece('Pressure',torso_weights)
        x=p2.x
        route=[p2-f[1]*.048,p2-f[1]*.073+X*(.009 if x>0 else -.009),
             V((x*1.41,.171,1.115)),V((x*2.28,.096,1.105)),V((x*2.55,-.009,1.102)),
             V((x*2.239,-.131,1.106)),V((x*1.752,-.198,1.144))]
        cur.pipe(route,.0124,'Rubber',.05,12)
        cur.pipe([p+Z*.014+X*.007 for p in route[1:]],.0046,'Coupler' if s>0 else 'Oxide',.05,9)
        for i in range(2,6):
            d=(route[i+1]-route[i-1]).normalized()
            ring(cur,route[i],d,.0164,.012,'Metal',.0017,12)
    u=p+f[1]*.102
    top=frame(X,f[2])
    b.box(u,(.202,.057,.011),'Guard',.007,.0012,top)
    b.box(u+f[1]*.006,(.152,.036,.005),'Well',.003,.0007,top)
    b.tag('scale',u+f[1]*.009,.132,.019,top)
    b.box(u+f[1]*.01+X*.026,(.003,.026,.003),'Pilot',.0005,.0002,top)

def backpack():
    b=Piece('Rucksack','Chest')
    p=V((0,-.23,1.315))
    f=INSIDE
    outline=[(-.183,-.169),(-.15,-.242),(.108,-.242),(.17,-.206),(.194,-.146),(.194,.196),
             (.159,.253),(.099,.274),(-.139,.274),(-.183,.23)]
    b.prism(p,outline,.185,'Guard',f,.008)
    b.prism(p-Y*.04,[(x*.932,y*.967) for x,y in outline],.16,'Gasket',f,.006)
    b.prism(p-Y*.085,[(x*.912,y*.947) for x,y in outline],.086,'Ceramic',f,.005)
    for s in SIDES:
        a=V((s*.19,-.227,1.303))
        b.box(a,(.134,.377,.042),'Shell',.024,.005,side(s))
        b.box(a+X*s*.017+Z*.013,(.139,.069,.02),'RolePaint',.006,.0018,side(s))
        b.box(a+X*s*.022-Z*.072,(.105,.061,.008),'Well',.004,.0015,side(s))
        b.tag('mark5',a+X*s*.027-Z*.073,.081,.021,side(s))
        for j in range(4):
            b.box(a+X*s*.022+Z*(.075+.019*j),(.094,.011,.008),'Oxide',.002,.0007,side(s))
        b.pipe([a-Y*.049+Z*.107,a+X*s*.034-Y*.059+Z*.148,
                a+X*s*.037-Y*.021+Z*.209,a+Y*.039+Z*.195],.0073,'Metal',.028,9)
        q=V((s*.164,-.219,1.12))
        b.turn(q,Z,[(-.036,.046,'Oxide'),(-.015,.052,'Metal'),(.003,.052,'Well'),(.011,.041,'Guard')],'Guard',18)
        q=V((s*.129,-.193,1.48))
        b.beam(q,q+Y*.111-Z*.064,.053,.052,'Tape',.004,X)
    q=p-Y*.14+Z*.154
    b.box(q,(.326,.142,.042),'Shell',.017,.004,f)
    b.box(q-Y*.019,(.276,.091,.016),'Guard',.011,.002,f)
    b.box(q-Y*.027,(.263,.078,.006),'Charcoal',.006,.001,f)
    for role in ROLES:
        Piece(role+'EVA','Chest').tag(role+'Call',q-Y*.0307,.235,.056,f)
    fasteners(b,q-Y*.021,f,.299,.117,.0041)
    # Accessible lithium module and oxygen accumulator with their own latches.
    q=p+V((-.048,-.138,-.044))
    b.box(q,(.222,.227,.039),'Guard',.019,.0038,f)
    b.box(q-Y*.019,(.206,.214,.027),'Shell',.013,.0024,f)
    b.box(q-Y*.032+Z*.036,(.159,.088,.012),'Well',.008,.0019,f)
    for j in range(5):
        b.box(q-Y*.04+Z*(.007+.0145*j),(.134,.007,.005),'Oxide',.002,.00063,f)
    b.tag('crest0',q-Y*.033-Z*.054,.087,.067,f)
    for s in SIDES:
        q2=q+X*s*.084-Y*.034-Z*.043
        b.box(q2,(.023,.065,.008),'Ceramic',.003,.001,f)
        toggle(b,q2-Y*.006,INSIDE,.022,.029)
    q=V((.115,-.347,1.254))
    b.turn(q,Z,[(-.145,.033,'Gasket'),(-.13,.048,'Metal'),(-.112,.048,'Oxide'),(-.094,.047,'RolePaint'),
              (-.072,.046,'Shell'),(.026,.046,'Ceramic'),(.051,.046,'Shell'),(.083,.046,'Metal'),
              (.102,.038,'Oxide'),(.117,.024,'Gasket'),(.131,.017,'Coupler')],'Gasket',24)
    for z in (-.099,.067): ring(b,q+Z*z,Z,.051,.016,'Guard')
    b.box(q-Y*.047,(.048,.058,.011),'Well',.005,.0013,f)
    b.tag('mark1',q-Y*.053,.043,.012,f)
    b.pipe([q+Z*.127,q+Z*.162,q+Z*.173+X*.041,q+Z*.175+X*.043+Y*.071],.0078,'Coupler',.021,10)
    p=V((-.135,-.251,1.564))
    b.turn(p,Z,[(0,.028,'Guard'),(.046,.027,'Gasket'),(.057,.02,'Metal'),(.064,.016,'Well'),
               (.158,.008,'RolePaint'),(.176,.007,'Oxide')],'Oxide',16)
    b.box((.063,-.232,1.584),(.171,.087,.036),'Shell',.008,.0036)
    for j in range(6):
        b.box((.003+.023*j,-.234,1.604),(.01,.064,.009),'Guard',.002,.0014)
    # A fold-flat carry grip spans a real cutout in the rear protective rail.
    b.pipe([(-.077,-.345,1.093),(-.076,-.376,1.069),(.041,-.376,1.069),(.042,-.343,1.094)],.009,'RolePaint',.023,10)
    for s in SIDES:
        p=V((s*.123,-.349,1.562))
        b.box(p,(.044,.023,.022),'Guard',.003,.0014,f)
        b.box(p-Y*.013,(.031,.009,.004),'Pilot',.001,.0005,f)

def build():
    belt('Pressure')
    belt('Coveralls',True)
    straps()
    console()
    backpack()
