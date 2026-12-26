"""Field kit, clothing cut and instrument loadout for the three operators."""
from suitkit import *
from gear import tether
from tailoring import drape

def pockets(layer,person,inside):
    # The sampler, tools and navigation unit attach to the same thigh rail.
    side_=1 if person=='Inez' else -1
    b=Piece(layer,name(side_,'Thigh'))
    p=V((side_*.127,.113 if inside else .128,.739))
    f=FRONT
    b.box(p,(.127,.148,.044),'Charcoal',.021,.0048,f)
    b.box(p+Y*.018,(.114,.136,.028),'Guard',.017,.003,f)
    b.box(p+Y*.03,(.106,.124,.012),'Tape',.011,.002,f)
    q=p+Y*.047
    if person=='Inez':
        # A captive open jaw, inspection pen and insulated hex driver.
        base=q-X*.018
        b.box(base,(.018,.118,.014),'Oxide',.004,.0014,f)
        b.box(base-Z*.011+Y*.007,(.011,.077,.003),'RolePaint',.003,.0007,f)
        shape=[(-.022,.006),(-.022,.028),(-.014,.033),(-.011,.016),(.001,.012),(.012,.019),
               (.011,.034),(.021,.029),(.024,.012),(.02,-.003),(.006,-.014),(-.011,-.012)]
        b.prism(base+Z*.061,shape,.018,'Metal',f,.002)
        for j in range(2):
            a=q+X*(.012+.025*j)
            b.turn(a,Z,[(-.069,.008,'Metal'),(-.045,.01,'Rubber'),(.036,.01,'RolePaint'),
                    (.055,.013,'Gasket'),(.064,.012,'Metal'),(.069,.005,'Copper'),
                    (.080+.014*j,.004,'Metal')],'Metal',13)
            if not j: b.shaft(a+Z*.078,a+Z*.098,.0041,'Metal',6)
        b.box(q-Z*.021+Y*.013,(.114,.05,.016),'RoleCloth',.006,.0014,f)
        b.box(q-Z*.019+Y*.021,(.101,.012,.004),'Tape',.003,.0006,f)
        for s in SIDES:
            b.bolt(q+X*s*.041-Z*.018+Y*.024,Y,.0036,'Metal')
    elif person=='Sam':
        # Three wrapped specimen ampoules, readable at both viewing angles.
        for i in range(3):
            a=q+X*(i-1)*.035
            b.turn(a,Z,[(-.064,.012,'Gasket'),(-.055,.016,'Oxide'),(-.041,.016,'Reef'),
               (.022,.015,'Shell'),(.047,.015,'RolePaint'),(.051,.017,'Nickel'),
               (.058,.017,'Guard'),(.067,.014,'Metal')],'Well',14)
            b.box(a+Y*.015+Z*.032,(.019,.008,.003),'Pilot' if i==1 else 'Tape',.001,.00042,f)
        b.box(q+Y*.014-Z*.026,(.127,.052,.016),'Canvas',.006,.0019,f)
        b.box(q+Y*.022-Z*.026,(.088,.027,.004),'Reef',.004,.0006,f)
        b.tag('mark13',q+Y*.025-Z*.027,.065,.014,f)
    else:
        # A sweep encoder and two spring return switches for the ascent console.
        frame_=module(b,q,f,.12,.141,.031,.013,'RolePaint')
        b.turn(frame_+Z*.016,Y,[(0,.044,'Oxide'),(.007,.044,'Metal'),(.008,.038,'Guard'),
               (.009,.036,'Well')],'Well',24)
        for i in range(12):
            t=2*pi*i/12
            u=X*sin(t)+Z*cos(t)
            a=frame_+Y*.01+Z*.016+u*.031
            b.shaft(a,a+u*.005,.00124,'Pilot' if i%3==0 else 'Metal',6)
        b.beam(frame_+Y*.012+X*.011,frame_+Y*.012-X*.019+Z*.036,.004,.004,'RolePaint',.0006,Y)
        for s in SIDES:
            b.box(frame_+Y*.002+X*s*.026-Z*.044,(.034,.013,.005),'Ceramic',.002,.00067,f)

def outer(person):
    layer=person+'EVA'
    pockets(layer,person,False)
    # Hard points behind the short PLSS antenna mark the operator's function.
    b=Piece(layer,'Chest')
    p=V((.135,-.251,1.603))
    if person=='Inez':
        b.box(p,(.071,.084,.033),'Guard',.006,.0024)
        for i in range(2):
            q=p+Y*(.04*i-.02)
            b.turn(q,Z,[(0,.015,'Metal'),(.023,.015,'RolePaint'),(.046,.013,'Gasket'),(.058,.009,'Oxide')],'Metal',12)
        b.box(p+X*.041,(.056,.024,.012),'RolePaint',.003,.001,side(1))
    elif person=='Sam':
        for i in (0,1):
            q=p-Y*.039*i
            b.pipe([q,q+Z*.064,q-X*.104+Z*.062,q-X*.104],.0081,'Reef',.013,8)
            b.shaft(q-X*.062+Z*.062,q-X*.034+Z*.062,.011,'Metal',12)
    else:
        b.turn(p,Z,[(-.021,.022,'Gasket'),(.031,.022,'RolePaint'),(.042,.013,'Metal'),(.142,.007,'Guard'),
                       (.156,.006,'Pilot')],'Oxide',14)
        b.box(p+Z*.101,(.041,.018,.026),'Guard',.004,.0018)
    # Embroidered roundel on the forearm pouch.
    arm=Piece(layer,name(1,'Forearm'))
    w=head(1,'Hand')
    u=(head(1,'Forearm')-w).normalized()
    n=V((.998,0,.039))
    n=(n-u*n.dot(u)).normalized()
    f=frame(u.cross(n),u)
    base=w+n*.103+u*.118
    arm.turn(base,n,[(-.003,.021,'Tape'),(.0022,.021,'Dyneema'),(.003,.019,'Charcoal')],'Charcoal',20)
    arm.tag(person+'Crew',base+n*.00321,.036,.035,f)

def coat(person):
    layer=person+'Station'
    b=Piece(layer,torso_weights)
    light=person=='Sam'
    flight=person=='Noor'
    base={'Inez':'Tape','Sam':'Cloud','Noor':'Charcoal'}[person]
    width={'Inez':1.026,'Sam':1.009,'Noor':.992}[person]
    start=1.122 if flight else 1.075
    rows=[(start,.193,.145,-.005,'RoleCloth'),(start+.018,.19,.146,-.005,base),
          (1.151,.18,.136,-.002,base),(1.19,.178,.134,-.007,base),
          (1.227,.183,.135,-.009,base),(1.266,.188,.142,-.012,base),
          (1.311,.204,.147,-.011,base),(1.357,.208,.148,-.011,base),
          (1.395,.214,.143,-.009,'RoleCloth'),(1.421,.218,.134,-.009,'RoleCloth'),
          (1.449,.192,.122,-.011,'RoleCloth'),(1.467,.159,.107,-.009,'RoleCloth'),(1.49,.095,.086,-.01,'Slate')]
    seed=list(ROLES).index(person)
    def mask(i,j,k):
        if j<6 or 14<j<25 or j>34:
            return 'RoleCloth' if light else 'Slate'
        if light and i>=6: return 'Sage' if i<9 else 'RoleCloth'
        if flight and i>=8:return 'Slate'
        return k
    shape=drape(.66*seed,.0047,[(1.173,.064,.721,.31),(1.406,.064,.469,.71)])
    shell=loft(b,[(V((0,y,z)),r*width,h,k) for z,r,h,y,k in rows],base,n=40,axis=Z,
               shape=.889,warp=shape,mask=mask)
    for j in (6,15,25,35):
        cord(b,[r[j] for r in shell],.0027,'Dyneema' if not light else 'RoleCloth')
    for i in (0,8): seam_loop(b,shell,i,.0022,'Slate' if not light else 'Reef')
    b=Piece(layer,'Chest')
    p=V((0,-.165,1.344))
    b.box(p+Y*.014,(.229,.097,.044),'Slate',.014,.0038,INSIDE)
    b.box(p,(.242,.107,.022),'Tape' if light else 'Guard',.014,.0021,INSIDE)
    b.box(p-Y*.012,(.225,.084,.007),'Charcoal',.012,.0013,INSIDE)
    b.tag(person+'Call',p-Y*.016,.199,.051,INSIDE)
    for s in SIDES:
        for k in SIDES:
            b.bolt(p-Y*.016+X*s*.105+Z*k*.031,-Y,.003,'Metal')
    p=V((-.07 if flight else .067,.141,1.352))
    b.box(p-Y*.017,(.145,.057,.041),'Slate',.008,.0023,FRONT)
    b.box(p,(.161,.064,.026),'Tape' if light else 'Charcoal',.007,.0028,FRONT)
    b.tag(person,p+Y*.0135,.152,.051,FRONT)
    if light:
        # Off-centre wrap fastener keeps the sample area free of loose webbing.
        p=V((-.125,.109,1.261))
        tether(b,[(-.143,.089,1.122),p,(-.104,.134,1.365),(-.055,.121,1.42),(-.018,.089,1.476)],
               .038,.013,'RoleCloth')
        for j in range(4):
            b.bolt(p+V((.008*j,.009*j,-.029+.037*j)),Y,.0056,'Metal',True)
        p=V((.115,.131,1.232))
        b.box(p-Y*.023,(.088,.097,.051),'Slate',.011,.0031,FRONT)
        b.box(p,(.091,.113,.048),'Canvas',.011,.0031,FRONT)
        for i in (-1,0,1):
            q=p+Y*.017+X*i*.024
            b.turn(q,Z,[(-.019,.009,'Oxide'),(.048,.009,'Reef'),(.064,.011,'Nickel'),
               (.067,.011,'RolePaint'),(.076,.01,'Reef')],'Oxide',10)
        b.box(p+Y*.022-Z*.007,(.089,.066,.025),'Cloud',.008,.0027,FRONT)
        b.box(p+Y*.036-Z*.007,(.081,.009,.005),'RoleCloth',.002,.00063,FRONT)
        q=V((-.044,.14,1.317))
        b.turn(q,Y,[(-.023,.029,'Rubber'),(.007,.031,'RolePaint'),(.014,.023,'Well')],'Well',20)
        b.tag('dial0',q+Y*.0142,.027,.027,FRONT)
    if person=='Inez':
        # Protective yoke, compact inspection light and front service pocket.
        for s in SIDES:
            tether(b,[(s*.149,-.111,1.253),(s*.142,-.127,1.391),(s*.134,-.067,1.471),
                    (s*.142,.014,1.487),(s*.161,.091,1.403),(s*.146,.117,1.311),
                    (s*.139,.113,1.224),(s*.131,.101,1.14),(s*.124,.071,1.092)],.043,.019,'RoleCloth')
            q=V((s*.143,-.009,1.485))
            b.box(q,(.052,.076,.022),'Slate',.006,.0022)
            b.box(q+Z*.012,(.037,.024,.006),'RolePaint',.004,.0014)
            q=V((s*.144,.122,1.267))
            toggle(b,q,FRONT,.048,.032)
        p=V((-.072,.135,1.353))
        b.box(p,(.081,.108,.045),'Gasket',.012,.0029,FRONT)
        b.turn(p+Z*.012,Y,[(0,.033,'Oxide'),(.022,.033,'RolePaint'),(.031,.028,'Metal'),
           (.035,.023,'Lens'),(.038,.016,'Well')],'Well',18)
        b.box(p+Y*.024-Z*.031,(.044,.008,.003),'Pilot',.002,.00067,FRONT)
        p=V((.042,.139,1.241))
        b.box(p,(.14,.108,.053),'Canvas',.009,.0031,FRONT)
        b.box(p+Y*.026+Z*.023,(.139,.041,.013),'Tape',.004,.0013,FRONT)
        for i in SIDES:
            b.box(p+Y*.028+X*.047*i,(.019,.109,.014),'RoleCloth',.004,.001,FRONT)
        toggle(b,p+Y*.033+Z*.011,FRONT,.042,.029)
    if flight:
        # Diagonal pilot harness and a push-to-talk box set low on the strap.
        route=[(.117,-.141,1.391),(.134,-.083,1.46),(.149,-.003,1.482),(.162,.082,1.428),
               (.102,.139,1.347),(.037,.15,1.271),(-.031,.147,1.203),(-.114,.119,1.151),(-.128,.083,1.133)]
        tether(b,route,.059,.018,'RoleCloth',V((.771,0,-.643)))
        b.box((.034,.156,1.267),(.078,.034,.057),'Guard',.008,.0021)
        toggle(b,V((.034,.172,1.267)),FRONT,.059,.041)
        p=V((.107,.133,1.233))
        b.box(p,(.071,.139,.041),'Guard',.008,.0018,FRONT)
        b.box(p+Y*.021,(.061,.121,.009),'Well',.005,.0014,FRONT)
        for i in range(5):
            b.box(p+Y*.028+Z*(.009*i-.041),(.049,.004,.003),'Metal',.001,0,FRONT)
        b.tag('dial0',p+Y*.026+Z*.031,.043,.044,FRONT)
        b.pipe([p+Z*.06,p+X*.026+Z*.097,p+X*.018-Y*.036+Z*.188,
                p-Y*.049+Z*.216],.0044,'Rubber',.017,8)
    pockets(layer,person,True)

def build():
    for person in ROLES:
        outer(person)
        coat(person)
