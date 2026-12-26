"""Anatomical insulation panels, articulated knees and shoulder yokes."""
from suitkit import *

def drape(seed,scale,zones):
    # A bend produces compression at the inside and broad tension opposite it.
    # Oblique, interrupted ridges around this varying centreline break up the
    # silhouettes as well as modulating the normals.
    def wrinkle(i,a,p,c,spoke,n):
        x=c.z
        phase=seed+x*9.17
        grain=.12*sin(a*3+phase)+.098*sin(5*a-2.6*phase)+.072*cos(a*9-phase)
        seam=0.
        depth=.43
        for anchor,radius,strength,angle in zones:
            v=(x-anchor)/radius
            if abs(v)>2.3: continue
            pressure=(.65+.35*cos(a-angle))*strength*exp(-v*v)
            depth+=pressure
            line=8.04*v+1.81*sin(a+phase+angle)+.78*cos(a*3-angle-phase)+.59*sin(2.2*v+seed)
            seam+=pressure*(.66*sin(line)+.31*sin(1.82*line+.81)+.25*cos(2*a+1.4*phase))
        amount=scale*(grain+seam)
        return p+spoke.normalized()*amount+n*(.48*scale*depth*sin(2*a+1.18*phase))
    return wrinkle

def section(data,z):
    for left,right in zip(data,data[1:]):
        if z<=right[0]:
            t=clamp((z-left[0])/(right[0]-left[0]))
            return [a+(b-a)*t for a,b in zip(left[1:],right[1:])]
    return data[-1][1:]

def sample(data,pitch):
    rows=[]
    for a,b in zip(data,data[1:]):
        n=max(1,round((b[0]-a[0])/pitch))
        rows.extend(a[0]+(b[0]-a[0])*i/n for i in range(n))
    return rows+[data[-1][0]]

def trousers(s,inside):
    layer='Coveralls' if inside else 'Pressure'
    hip,kn,ank=head(s,'Thigh'),head(s,'Shin'),head(s,'Foot')
    def weights(p):
        low=easing(p.z,.455,.601)
        top=easing(p.z,.881,.997)
        centre=.889*exp(-((p.z-.527)/.063)**2) if .38<p.z<.696 else 0.
        return [(name(s,'Shin'),(1-low)*(1-centre)),(name(s,'Thigh'),(low-top)*(1-centre)),
                ('Pelvis',top),(name(s,'Kneecap'),centre)]
    b=Piece(layer,weights)
    data=[(.145 if inside else .226,.065,.06,.000),(.262,.071,.073,0.),
          (.309,.078,.086,-.004),(.363,.085,.092,-.01),(.401,.085,.09,-.013),(.441,.078,.082,-.002),
          (.477,.078,.08,.001),(.505,.081,.083,.001),(.538,.083,.091,.001),(.568,.085,.087,-.004),
          (.593,.085,.088,-.006),(.635,.096,.101,-.009),(.679,.099,.109,-.009),(.725,.104,.119,-.009),
          (.793,.112,.132,-.004),(.884,.111,.138,-.002),(.923,.104,.137,-.003),(.963,.101,.128,-.005),(.995,.085,.121,-.004)]
    rows=[]
    primary='Slate' if inside else 'Cloud'
    for z in sample(data,.009):
        c=ank.lerp(kn,(z-ank.z)/(kn.z-ank.z)) if z<kn.z else kn.lerp(hip,(z-kn.z)/(hip.z-kn.z))
        rx,ry,y=section(data,z)
        a=(.793+easing(z,.427,.889)*.11) if inside else 1.
        if z<.25: base='Tape'
        elif not inside and .303<z<.323: base='Guard'
        elif .44<z<.62: base='Charcoal' if inside else 'Canvas'
        elif .332<z<.349 or .601<z<.617: base='Tape' if inside else 'Canvas'
        else: base=primary
        rows.append((c+Y*y,rx*a,ry*a,base))
    def mask(i,j,m):
        z=rows[i][0].z
        if .476<z<.579 and 18<=j<=29: return 'Charcoal' if inside else 'Tape'
        if .32<z<.44 and 20<=j<=29: return 'Tape' if inside else 'Canvas'
        if .667<z<.936 and ((j<3 or j>29) if s>0 else 13<=j<19):
            return 'Tape' if inside else 'Canvas'
        return m
    t=drape(.8*s+.93,.0108 if not inside else .0083,[(.282,.066,.97,.97),(.427,.034,.73,1.01),
                     (.504,.069,1.15,4.64),(.611,.063,.89,.48*s),(.786,.128,.68,-.66*s),(.883,.066,1.,1.23)])
    def fold(i,a,p,c,r,n):
        pt=t(i,a,p,c,r,n)
        inner=max(0,-s*cos(a))
        pt.x+=s*.007*inner**2*easing(c.z,.675,.934)
        return pt
    surf=loft(b,rows,primary,n=32,axis=Z,shape=.934,warp=fold,mask=mask)
    for j in ((3,29) if s>0 else (13,19)):
        cord(b,[ring[j] for ring in surf],.00183,'Tape' if inside else 'Canvas',5)
    for z in (.329,.618):
        i=min(range(len(rows)),key=lambda j:abs(z-rows[j][0].z))
        seam_loop(b,surf,i,.00138,'Tape')
    knee(s,inside)
    # One double-stitched tool sheath on the outer thigh.
    b=Piece(layer,name(s,'Thigh'))
    f=side(s)
    p=V((s*(.209 if inside else .222),.002,.782))
    b.box(p,(.148,.157,.038),'Charcoal' if inside else 'Canvas',.023,.0043,f)
    q=p+X*s*.014
    b.box(q,(.14,.138,.041),'Slate' if inside else 'Cloud',.018,.0053,f)
    b.box(q+Z*.043+X*s*.022,(.14,.054,.016),'Tape' if inside else 'Dyneema',.008,.0029,f)
    for sign in SIDES:
        cord(b,[local(q,f,.056*sign,-.061,.019),local(q,f,.061*sign,-.009,.022),
                local(q,f,.061*sign,.021,.022)],.0017,'Tape')
    toggle(b,q+X*s*.031+Z*.021,f,.033,.026)
    b.box(q+X*s*.022-Z*.039,(.096,.019,.006),'RoleCloth',.003,.0009,f)

def knee(s,inside):
    layer='Coveralls' if inside else 'Pressure'
    k=head(s,'Shin')
    b=Piece(layer,name(s,'Kneecap'))
    f=FRONT
    q=k+Y*(.061 if inside else .082)
    oval(b,q-Y*.014,.068 if inside else .078,.092,.042,'Charcoal' if inside else 'Gasket',f,24,12,.749)
    if inside:
        for j in range(4):
            t=(j-1.5)*.027
            b.box(q+Y*(.028-.09*t*t)+Z*t,(.098,.023,.006),'Slate',.005,.0012,f)
        return
    # Segmented impact guard with a ribbed inset and captive side hardware.
    form=[(-.066,-.031),(-.046,-.077),(.044,-.077),(.065,-.038),(.068,.047),(.04,.078),(-.043,.078),(-.067,.046)]
    b.prism(q+Y*.022,form,.022,'Guard',f,.004)
    b.prism(q+Y*.034,[(x*.921,y*.923) for x,y in form],.019,'Shell',f,.004)
    b.box(q+Y*.044+Z*.008,(.098,.084,.012),'Ceramic',.017,.0022,f)
    for i in range(3):
        b.box(q+Y*.052+Z*(.025-i*.017),(.071-.007*i,.009,.006),'Oxide',.003,.00098,f)
    for i in SIDES:
        b.bolt(q+Y*.044+X*i*.047-Z*.036,Y,.0042,'Metal',True)
    b.box(q+Y*.043-Z*.052,(.059,.009,.003),'RolePaint',.002,.00075,f)
    q=k+X*s*.082
    b.turn(q,X*s,[(-.017,.034,'Guard'),(.006,.038,'Gasket'),(.014,.036,'Ceramic'),
                  (.017,.03,'Oxide'),(.02,.022,'Metal'),(.022,.012,'Gasket')],'Well',20)
    for i in SIDES:
        p=q+Z*i*.062
        b.box(p,(.077,.032,.019),'Tape',.004,.0019,side(s))
        b.bolt(p+X*s*.011,X*s,.006,'Metal',True)

def core(inside):
    layer='Coveralls' if inside else 'Pressure'
    b=Piece(layer,torso_weights)
    # Waist falls in from the pelvis and expands through the rib cage.
    rows=[(.861,.061,.087,-.018),(.885,.145,.12,-.015),(.912,.191,.142,-.012),
           (.968,.207,.15,-.017),(1.032,.201,.138,-.012),(1.073,.181,.126,-.004),
           (1.109,.18,.126,-.003),(1.154,.176,.123,-.006),(1.185,.177,.125,-.011),
           (1.218,.182,.131,-.012),(1.278,.195,.144,-.014),(1.346,.214,.15,-.019),
           (1.402,.223,.134,-.009),(1.429,.209,.119,-.01),(1.463,.166,.099,-.009),
           (1.484,.108,.079,-.013),(1.502,.085,.072,-.011)]
    main='Slate' if inside else 'Cloud'
    profile=[]
    for z in sample(rows,.0097):
        rx,ry,y=section(rows,z)
        if z<.912: m=main
        elif 1.438<z: m='RoleCloth' if inside else 'Canvas'
        else: m=main
        profile.append((V((0,y,z)),rx*(.906 if inside else 1),ry*(.87 if inside else 1),m))
    def mask(i,j,m):
        z=profile[i][0].z
        if 1.136<z<1.423 and (j<6 or 17<j<26 or j>38):
            return 'Tape' if inside else 'Canvas'
        return m
    shape=drape(.994,.0068 if inside else .0099,[(.928,.097,.79,.175),(1.132,.083,1.21,1.12),(1.361,.126,.42,.13)])
    surf=loft(b,profile,main,n=44,axis=Z,shape=.881,warp=shape,mask=mask)
    for i in (6,18,26,38):
        cord(b,[r[i] for r in surf],.0019,'Tape' if inside else 'Canvas')
    # Soft neck follows the root of the helmet, leaving room for head turns.
    c=Piece(layer,blend('Chest','Neck',V((0,0,1.489)),Z,.056))
    q=V((0,-.011,1.468))
    spec=[(-.024,.099,.095),(.006,.096,.092),(.027,.091,.093),(.051,.079,.087),
          (.065,.082,.086),(.081,.073,.081),(.102,.073,.081),(.132,.068,.073),(.146,.066,.061)]
    tube=loft(c,[(q+Z*z,x,y) for z,x,y in spec],'Charcoal',32,axis=Z)
    for i in (1,3,5):
        seam_loop(c,tube,i,.003,'Tape')
    if inside:
        c.turn(q,Z,[(-.024,.111,'Slate'),(.005,.104,'Slate'),(.021,.1,'RoleCloth'),(.03,.098,'Tape'),
           (.043,.092,'Slate'),(.051,.096,'Charcoal'),(.067,.091,'Tape')],'Tape',28)
        c.box(q+Y*.097+Z*.023,(.041,.017,.057),'Charcoal',.005,.0014)
        c.box(q+Y*.107+Z*.029,(.012,.008,.029),'Metal',.001,.0004)
        return
    c.turn(q,Z,[(.015,.106,'Well'),(.027,.109,'Gasket'),(.04,.114,'Rubber'),(.049,.115,'Gasket'),
        (.054,.117,'Metal'),(.058,.119,'Gasket'),(.072,.118,'Rubber'),(.091,.115,'Tape')],'Gasket',36)
    b=Piece(layer,'Chest')
    b.turn(q,Z,[(-.036,.139,'Guard'),(-.018,.15,'Ceramic'),(.002,.15,'Shell'),
       (.011,.146,'Gasket'),(.018,.14,'Metal'),(.024,.137,'Gasket'),(.031,.13,'Guard'),
       (.036,.126,'Metal'),(.039,.117,'Gasket')],'Slate',42)
    for i in range(10):
        a=pi*i/5
        n=V((sin(a),cos(a),0))
        f=frame(Z.cross(n),Z)
        p=q+n*.148-Z*.006
        b.box(p,(.048,.032,.014),'Guard' if i%5 else 'RolePaint',.004,.0015,f)
        b.bolt(p+n*.009,n,.0047,'Nickel',True)

def sleeve(s,inside):
    layer='Coveralls' if inside else 'Pressure'
    arm,elbow,wrist=head(s,'Arm'),head(s,'Forearm'),head(s,'Hand')
    def weights(p):
        hand=easing(p.z,1.063,1.182)
        t=easing(p.z,1.38,1.483)*easing(abs(p.x),.297,.133)
        pivot=.75*exp(-((p.z-1.133)/.071)**2) if 1.<p.z<1.285 else 0.
        return [(name(s,'Forearm'),(1-hand)*(1-pivot)),(name(s,'Arm'),(hand-t)*(1-pivot)),
                (name(s,'Clavicle'),t),(name(s,'ElbowGuard'),pivot)]
    b=Piece(layer,weights)
    rows=[(.914 if inside else .94,.05,.049),(.932 if inside else .958,.054,.053),(.978,.069,.068),(1.008,.076,.08),
        (1.063,.078,.081),(1.102,.069,.075),(1.147,.071,.075),(1.186,.074,.073),
        (1.237,.083,.088),(1.296,.085,.093),(1.354,.09,.093),(1.396,.097,.102),
        (1.431,.093,.098),(1.458,.08,.091),(1.476,.062,.073),(1.487,.032,.062),(1.491,.015,.047)]
    profile=[]
    for z in sample(rows,.0082):
        if z<elbow.z:
            c=wrist.lerp(elbow,(z-wrist.z)/(elbow.z-wrist.z))
        elif z<arm.z:
            c=elbow.lerp(arm,(z-elbow.z)/(arm.z-elbow.z))
        else:
            drop=(z-arm.z)
            c=arm+Z*drop-X*drop*s*((.32 if inside else .22)+.52*easing(z,1.434,1.49))
            if inside: c.z-=.017*easing(z,1.422,1.491)
        ru,rv=section(rows,z)
        if z<.99: a='Slate' if inside else 'Canvas'
        elif z<1.076: a='Tape' if inside else 'Cloud'
        elif z<1.188: a='Charcoal' if inside else 'Canvas'
        elif z<1.336: a='Slate' if inside else 'Cloud'
        elif z<1.349: a='Tape'
        elif z<1.437: a=('RoleCloth' if not inside or z<1.384 else 'Slate')
        else: a='Slate' if inside else 'Cloud'
        profile.append((c,ru*(.791 if inside else 1),rv*(.779 if inside else 1),a))
    form=drape(s*.472,.0082 if inside else .0107,[(.981,.05,.87,.833),(1.115,.072,1.16,1.57),
                                                    (1.221,.047,.667,3.141),(1.329,.047,.713,2.4)])
    incline=Z.rotation_difference((elbow-wrist).normalized())
    def cuff(i,a,p,c,r,n):
        t=easing(c.z,.963 if inside else .989,.924 if inside else .95)
        q=form(i,a,p,c,r,n)
        return q.lerp(c+incline@r,t)
    surf=loft(b,profile,'Cloud',n=30,axis=Z,warp=cuff)
    for i in ((4,26) if s>0 else (11,19)):
        cord(b,[r[i] for r in surf[1:-3]],.00153,'Tape' if inside else 'Canvas',6)
    for h in (1.071,1.344,1.437):
        i=min(range(len(profile)),key=lambda j:abs(h-profile[j][0].z))
        seam_loop(b,surf,i,.00179,'Tape' if h<1.4 else 'RoleCloth')
    n=V((s*.947,.284,.095)).normalized()
    f=frame(Z.cross(n),n.cross(Z.cross(n)))
    p=elbow.lerp(arm,.49)+n*(.069 if inside else .085)
    b=Piece(layer,name(s,'Arm'))
    oval(b,p,.061,.063,.013,'Tape',f,22,9,.721)
    if s>0:
        b.box(p+n*.012,(.078,.057,.009),'Charcoal',.008,.0015,f)
        b.tag('crest1',p+n*.017,.063,.047,f)
    else:
        for i in range(3):
            b.box(p+n*.013+f[1]*(i-1)*.021,(.072,.012,.004),'RoleCloth' if i==1 else 'Canvas',.002,.0008,f)
    if not inside:
        e=Piece(layer,name(s,'ElbowGuard'))
        q=elbow-Y*.067
        oval(e,q,.067,.082,.027,'Gasket',INSIDE,18,10,.78)
        oval(e,q-Y*.011,.062,.074,.026,'Guard',INSIDE,18,10,.696)
        for i in range(3): e.box(q-Y*.036+Z*(i-1)*.021,(.072,.009,.005),'Oxide',.002,.001,INSIDE)
        p=elbow+X*s*.068
        e.turn(p,X*s,[(-.015,.026,'Guard'),(.007,.03,'Gasket'),(.014,.027,'Ceramic'),
               (.017,.022,'Oxide'),(.02,.016,'Metal'),(.022,.009,'Gasket')],'Well',16)

def build():
    for inside in (False,True):
        core(inside)
        for s in SIDES:
            trousers(s,inside)
            sleeve(s,inside)
