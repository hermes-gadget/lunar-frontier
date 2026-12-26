"""Shell, articulated sunshade, gold-coated faceplate and station headset."""
from suitkit import *

def shield(b,q,radii,indoors):
    # Compound-curved pressure window. A superelliptic angular aperture leaves
    # a wider brow and trims back around the chin, unlike an ellipse in a plane.
    rx,ry,rz=radii
    def point(t,k,lift):
        a,c=cos(t),sin(t)
        a=copysign(abs(a)**.728,a)
        c=copysign(abs(c)**.772,c)
        lon=(1.022+.083*c)*k*a
        lat=(.351 if indoors else .616)*k*c+.048*k*a*a-.014
        if indoors:
            lat+=.114*max(0.,-c)**2*exp(-17*a*a)*k*k-.054*a*a*k
            lon*=1.086
        return q+V(((rx+lift)*cos(lat)*sin(lon),(ry+lift)*cos(lat)*cos(lon),(rz+lift)*sin(lat)))
    glass='Smoke' if indoors else 'Glare'
    profile=[(.022+i*(.977/17),0,glass) for i in range(18)]
    if indoors:
        profile.extend([(1.,.001,'Well'),(1.03,.003,'Metal'),(1.051,.003,'Gasket'),(1.116,.004,'Guard'),
                        (1.167,.006,'Oxide'),(1.184,.002,'Well'),(1.205,-.018,'Well')])
    else:
        profile.extend([(1.,.0005,'Coupler'),(1.012,.001,'Gasket'),(1.026,.007,'Well'),(1.056,.009,'Metal'),
                        (1.078,.009,'Oxide'),(1.094,.005,'Gasket'),(1.114,.005,'Shell'),(1.138,.017,'Ceramic'),
                        (1.193,.016,'Guard'),(1.212,.007,'Gasket'),(1.231,-.028,'Gasket')])
    n=64
    g=b.target()
    base=g.add([point(t*2*pi/n,k,d) for k,d,_ in profile for t in range(n)])
    # The viewing plane has +X right and +Z up, so the winding is reversed.
    g.face(range(base+n-1,base-1,-1),glass,True)
    for j,(_,_,m) in enumerate(profile[:-1]):
        for i in range(n):
            a=base+j*n+i
            r=base+j*n+(i+1)%n
            g.face((a,r,r+n,a+n),m,True)
    if not indoors:
        # Cantilevered peak inspired by the pressure socket on the lander.
        def top(i):
            t=1.16*(i/24-1)
            return pi/2+t
        lines=[]
        for w,d,y,z in ((1.037,.011,.009,-.003),(1.072,.02,.009,0),(1.188,.019,.004,0),(1.31,.016,-.011,.009)):
            lines.append([point(top(i),w,d)+Y*y+Z*z for i in range(49)])
        for j in range(3):
            first=g.add(lines[j]+lines[j+1])
            for i in range(48):
                a=first+i
                g.face((a,a+1,a+50,a+49),('Gasket','Guard','Shell')[j],True)
        cord(b,lines[0],.0025,'Oxide',7)
        for i in range(11):
            t=pi*(.17+.066*i)
            p=point(t,1.148,.022)
            out=(p-q).normalized()
            b.bolt(p,out,.0031,'Oxide')
    return point

def eva():
    b=Piece('Helmet','Head')
    q=V((0,.013,1.686))
    visor=shield(b,q,(.172,.193,.187),False)
    p=V((0,-.012,1.681))
    rings=[
      (-.166,.086,.109,'Gasket'),(-.155,.119,.127,'Guard'),(-.14,.13,.148,'Ceramic'),
      (-.108,.148,.157,'Shell'),(-.092,.155,.163,'Shell'),(-.059,.158,.167,'Shell'),
      (.009,.16,.168,'Shell'),(.059,.157,.162,'Shell'),(.09,.143,.151,'Shell'),
      (.126,.119,.13,'Shell'),(.154,.086,.102,'Shell'),(.17,.051,.067,'Ceramic'),(.176,.028,.035,'Shell')]
    body=loft(b,[(p+Z*z,x,y,m) for z,x,y,m in rings],'Shell',n=48,shape=.916)
    for i in (2,7): seam_loop(b,body,i,.00182,'Guard')
    # Trim ribbon follows the crown all the way down to the pack-side fastener.
    for s in SIDES:
        path=[p+V((s*x,-y,z)) for x,y,z in ((.033,.149,-.077),(.035,.161,.019),(.034,.15,.077),
                (.032,.132,.118),(.031,.096,.155),(.028,.043,.174),(.026,.001,.18),(.023,-.057,.173),
                (.022,-.112,.146),(.02,-.136,.13))]
        cord(b,path,.003,'Ceramic')
    crown=[(-.164,1.608),(-.177,1.709),(-.162,1.762),(-.131,1.82),(-.084,1.85),(-.021,1.861),(.059,1.853),(.109,1.832),(.129,1.806)]
    g=b.target()
    pts=[V((.021*s,y,z)) for y,z in crown for s in SIDES]
    start=g.add(pts)
    for i in range(len(crown)-1):
        a=start+2*i
        g.face((a,a+1,a+3,a+2),'RolePaint',True)
    b.box((.0,-.172,1.716),(.119,.037,.079),'Guard',.016,.004)
    b.box((.0,-.193,1.719),(.101,.008,.047),'Well',.004,.001)
    b.tag('mark8',(0,-.198,1.722),.083,.017,INSIDE)
    b.box((0,-.183,1.656),(.061,.025,.022),'Gasket',.004,.001)
    b.box((0,-.197,1.656),(.044,.004,.009),'Pilot',.002,.0008)
    for s in SIDES:
        f=side(s)
        a=p+V((s*.147,.017,-.011))
        b.turn(a,X*s,[(0,.078,'Well'),(.011,.083,'Ceramic'),(.018,.082,'Guard'),(.021,.079,'Gasket'),
           (.027,.071,'Shell'),(.036,.068,'Shell'),(.041,.061,'Oxide'),(.042,.048,'Gasket'),
           (.046,.041,'Metal'),(.049,.035,'Guard'),(.051,.032,'RolePaint'),(.053,.021,'Well')],'Metal',36)
        for j in range(8):
            t=j*pi/4+.157
            b.bolt(a+X*s*.043+(Y*sin(t)+Z*cos(t))*.056,X*s,.0036,'Oxide',True)
        b.box(a+X*s*.052,(.027,.005,.006),'Nickel',.001,.00075,f)
        b.pipe([a+Y*.046+Z*.032,a+X*s*.023+Y*.079+Z*.044,
                a+X*s*.018+Y*.091+Z*.064,a+X*s*.022+Y*.08+Z*.094],.0065,'Guard',.019,10)
        b.box(a+X*.033*s+Y*.062+Z*.071,(.032,.031,.016),'Oxide',.005,.001,side(s))
        b.bolt(a+X*.043*s+Y*.062+Z*.071,X*s,.006,'Nickel',True)
        # Ceramic rim protector ends in an asymmetric quick release.
        path=[visor((-.81+i*.103) if s>0 else pi-(-.81+i*.103),1.179,.013) for i in range(10)]
        cord(b,path,.0056,'RolePaint',9)
        arm=a+X*.021*s-Y*.018
        b.beam(arm+Z*.047,arm-Z*.088-Y*.024,.026,.023,'Guard',.003,X)
        b.box(arm-Z*.092-Y*.022,(.029,.056,.014),'RolePaint',.003,.0017,f)
        b.bolt(arm-Z*.102-Y*.022+X*.011*s,X*s,.005,'Well',True)
        b.pipe([a-Y*.047-Z*.016,a-Y*.098-X*.022*s-Z*.033,
                a-Y*.158-X*.067*s-Z*.022,a-Y*.177-X*.096*s+Z*.034],.0061,'Gasket',.024,9)
        for j in range(3):
            b.box((s*.112,-.121,1.673+j*.014),(.038,.005,.008),'Oxide',.0019,.0007,
                  frame((.82,.57*s,0),Z))
    # Chin guard and angled latch stops. Keep the neck joint clear for pitch.
    p=V((0,.113,1.536))
    b.box(p,(.137,.047,.036),'Oxide',.011,.0026)
    b.box(p+Y*.018,(.094,.027,.026),'Well',.005,.0019)
    b.box(p+Y*.031,(.056,.009,.019),'RolePaint',.0026,.0011)
    b.box(p+Y*.036,(.033,.003,.007),'Nickel',.001,.00048)
    # Metallic wing on a flush forehead inlay.
    brow=frame(-X, V((0,-.665,.747)))
    rim=V((0,.165,1.831))
    b.box(rim-brow[2]*.008,(.078,.031,.032),'Guard',.008,.002,brow)
    b.box(rim+brow[2]*.008,(.066,.022,.003),'Well',.005,.0008,brow)
    b.tag('crest1',rim+brow[2]*.0099,.026,.019,brow)
    for side_ in SIDES:
        b.bolt(rim+X*side_*.029+brow[2]*.01,brow[2],.002,'Nickel')
    for s in SIDES:
        b.beam(p+X*.055*s,p+X*.107*s+Z*.035-Y*.036,.023,.037,'Guard',.0027,Y)
    lamps(b)

def lamps(b):
    lens=Piece('Beams','Head')
    for s in SIDES:
        # Twin deployable lamp bars anchored just behind the brow.
        p=V((s*.168,.077,1.796))
        f=FRONT
        b.beam(p-X*s*.045-Y*.058-Z*.069,p+X*.017*s+Z*.014,.046,.044,'Guard',.0044,Z)
        b.box(p,(.07,.083,.064),'Gasket',.013,.0044)
        b.box(p+Y*.004,(.076,.067,.044),'Ceramic',.008,.0027)
        b.box(p+Z*.026,(.061,.047,.015),'RolePaint',.003,.0014)
        for j in (-1,1):
            q=p+X*j*.017+Y*.041
            b.turn(q,Y,[(-.021,.0174,'Well'),(.005,.0177,'Guard'),(.009,.0174,'Metal'),(.011,.0156,'Well'),
                 (.011,.012,'Gasket'),(.009,.011,'Lens')],'Lens',20)
            lens.shaft(q+Y*.0095,q+Y*.011,.0093,'HelmetBeam',18)
        b.pipe([p+Z*.006-Y*.041,p+Z*.014-Y*.087,p-Z*.039-Y*.098,
                p-Z*.068-Y*.074],.0051,'Gasket',.019,8)
        b.box(p+X*.04*s,(.049,.023,.009),'Guard',.004,.001,side(s))
        b.bolt(p+X*.046*s,X*s,.004,'Nickel',True)

def station():
    b=Piece('Headset','Head')
    q=V((0,.033,1.702))
    shade=Piece('Shade','FaceShield')
    lens=shield(shade,q,(.128,.139,.142),True)
    p=V((0,-.004,1.685))
    rows=[(-.152,.081,.088),(-.13,.088,.106),(-.102,.095,.117),(-.076,.105,.124),(-.032,.115,.128),
          (.016,.116,.126),(.067,.109,.119),(.088,.098,.109),(.12,.07,.08),(.132,.041,.053),(.136,.022,.025)]
    rows=rows[:5]+[(-.011,.116,.128)]+rows[5:6]+[(.047,.113,.124)]+rows[6:]
    def socket(i,t,pt,c,spoke,n):
        pt.y-=.041*max(0,sin(t))**2.4*easing(c.z,1.636,1.681)*easing(c.z,1.765,1.731)
        return pt
    hood=loft(b,[(p+Z*z,x,y,'Slate' if i<9 else 'RoleCloth') for i,(z,x,y) in enumerate(rows)],
              'Slate',44,warp=socket)
    seam_loop(b,hood,9,.0027,'Tape')
    for s in SIDES:
        path=[p+V((x*s,-y,z)) for x,y,z in ((.055,.092,-.092),(.062,.117,-.031),
                (.055,.114,.042),(.049,.103,.083),(.044,.067,.12),(.041,0,.134),(.048,-.07,.119),(.045,-.106,.083))]
        cord(b,path,.0023,'Tape')
        a=V((s*.106,-.011,1.674))
        b.turn(a,X*s,[(0,.056,'Gasket'),(.011,.058,'Tape'),(.026,.056,'Guard'),(.032,.051,'RolePaint'),
                (.035,.039,'Guard'),(.042,.035,'Metal'),(.042,.03,'Gasket')],'Well',24)
        for j in range(4):
            t=j*pi*.5+.785
            b.bolt(a+X*s*.037+(Y*sin(t)+Z*cos(t))*.042,X*s,.0029,'Nickel')
        b.box(a+X*s*.044,(.031,.006,.003),'Pilot',.0011,0,side(s))
        hub=V((.133*s,.011/.872,1.677+.014/.917))
        b.turn(hub,X*s,[(-.024,.017,'Gasket'),(.007,.017,'Metal'),(.011,.014,'Guard')],'Guard',16)
        tip=lens(0 if s>0 else pi,1.095,.005)
        shade.beam(hub,tip,.019,.013,'Guard',.002,X)
        shade.beam(hub+X*s*.008,tip+X*s*.008,.008,.003,'RolePaint',.0009,X)
        shade.box(tip,(.025,.019,.022),'Oxide',.003,.0019,side(s))
        shade.bolt(tip+X*s*.012,X*s,.0045,'Metal',True)
        b.pipe([a-Y*.023,a-Y*.076-Z*.047,a-X*.031*s-Y*.083-Z*.095,
                 a-X*.043*s-Y*.054-Z*.117],.004,'Gasket',.018)
    # Cut panel respirator with a contoured nose bridge and one carbon filter.
    # The shell tapers under the jaw. Its fabric edges tuck under the headset.
    rows=[(1.532,.041,.041,.051,'Tape'),(1.54,.049,.051,.057,'Guard'),
          (1.554,.055,.065,.066,'Slate'),(1.586,.058,.081,.078,'Sage'),
          (1.623,.063,.097,.077,'Sage'),(1.642,.062,.102,.071,'Tape'),
          (1.664,.064,.097,.063,'Slate')]
    def fold(i,t,pt,c,spoke,d):
        bridge=max(0,sin(t))**9.8
        return pt+V((0,bridge*(.012+.025*i/6),bridge*.024*i/6))
    panel=loft(b,[(V((0,y,z)),w,h,k) for z,y,w,h,k in rows],'Slate',36,axis=Z,shape=.851,warp=fold)
    for i in (1,4,5):
        cord(b,panel[i][1:18],.0021,'Tape')
    cord(b,panel[-1][:19],.0031,'Charcoal',7)
    for i in (7,11):
        cord(b,[row[i] for row in panel],.001,'Canvas',5)
    for s in SIDES:
        p=V((s*.074,.092,1.607))
        b.beam(p,p+X*s*.034-Y*.116+Z*.041,.029,.015,'Tape',.0022,X)
        b.beam(p-Z*.026,p+X*s*.034-Y*.104+Z*.009,.012,.011,'Slate',.0016,X)
        f=frame((-.86,.51*s,0),(.125*s,.21,.97))
        a=V((s*.052,.124,1.603))
        if s>0:
            b.turn(a,f[2],[(0,.028,'Gasket'),(.011,.03,'Ceramic'),(.015,.03,'Oxide'),
              (.017,.024,'Well'),(.018,.021,'Dusk')],'Well',30)
            for i in range(-3,4):
                w=.037*sqrt(1-(i/3.3)**2)
                b.box(local(a,f,0,i*.0053,.019),(w,.0024,.0021),'Guard',.0004,.0002,f)
        else:
            module(b,a,f,.055,.028,.014,.004,'Slate','Dusk')
            b.tag('mark4',local(a,f,0,0,.0097),.043,.008,f)
        for i in (0,1):
            q=V((s*.107,.024,1.626+i*.014))
            b.box(q,(.018,.011,.006),'Metal',.001,.0007,side(s))
    b.pipe([(-.132,-.025,1.662),(-.155,.049,1.599),(-.119,.136,1.598),(-.04,.156,1.594)],.0036,'Well',.023,9)
    oval(b,(-.027,.156,1.594),.019,.0094,.0094,'Gasket',FRONT,14,8,.75)
    # Rolled bill, seam and central mission tab project beyond the safety glass.
    path=[V((.106*sin(j*.108),.119*cos(j*.108),1.769-.021*abs(sin(j*.108)))) for j in range(-11,12)]
    for j in range(4):
        cord(b,[p+Z*.004*j-Y*.006*j for p in path],.0051,'RoleCloth' if j>0 else 'Gasket')
    stitches(b,[p+Z*.01-Y*.003 for p in path],'Dyneema',.00091,.013)
    p=V((0,.111,1.784))
    f=frame(-X,(0,-.607,.795))
    b.box(p,(.063,.033,.013),'Slate',.0054,.0017,f)
    b.tag('crest1',p+f[2]*.0069,.034,.025,f)
    # The pressure helmet is over twice the volume of the fitted indoor hood.
    for item in (b,shade):
        for buf in item.buffers.values():
            buf.points=[(.828*v[0],.872*v[1],1.677+.917*(v[2]-1.677)) for v in buf.points]

def build():
    eva()
    station()
