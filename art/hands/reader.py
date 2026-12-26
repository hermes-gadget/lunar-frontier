"""Echo S14. A gloved field spectrometer with a swivelling folding scope."""
from handkit import *

def handle():
    b=Piece('Reader','LeftHand')
    # A curved, tapered grip follows the four knuckles, with a retaining heel.
    rows=[(-.072,.041,.065,.018),(-.069,.041,.066,.021),(-.064,.041,.067,.021),
          (-.059,.043,.065,.015),(-.052,.044,.066,.013),(-.042,.044,.068,.0119),
          (-.03,.044,.073,.0106),(-.018,.04565,.081,.01215),(-.007,.045,.089,.013),
          (.002,.04355,.096,.01425),(.017,.044,.099,.0165),(.034,.044,.098,.01598),
          (.054,.044,.102,.015),(.065,.044,.108,.017),(.071,.044,.108,.024)]
    g=loft(b,[(V((x,y,z)),r,r,'Marker' if i<3 else 'Bumper')
               for i,(z,x,y,r) in enumerate(rows)],'Bumper',18,axis=Z,shape=.908)
    for i in (3,7,9,11,12): seam_loop(b,g,i,.00073,'Guard')
    # A lanyard ring on the heel remains visible from below.
    q=V((.044,.064,-.073))
    b.box(q,(.033,.029,.011),'Well',.006,.0015)
    b.bezel(q-Z*.013,.028,.019,.006,.004,.005,'Metal',INSIDE,.00074)
    # A small rocker under the left thumb and a black stop behind it.
    b.box(BUTTON+Y*.008+Z*.003,(.019,.017,.016),'Guard',.0035,.0008)
    b.box(BUTTON-X*.006+Y*.009+Z*.007,(.024,.019,.012),'Bumper',.004,.0007)
    key=Piece('Reader','Key')
    key.turn(BUTTON,X,[(-.009,.004,'Gasket'),(.001,.0053,'Metal'),(.005,.0042,'Oxide')],'Metal',12)
    key.box(BUTTON-Z*.014,(.015,.012,.036),'Marker',.003,.0012)
    for j in range(3):
        key.box(BUTTON-Z*(.008*j+.009)-Y*.006,(.012,.002,.0021),'Rubber',.0005,.00028)
    p=BASE-Z*.013
    b.box(p,(.134,.133,.03),'Bumper',.024,.0031)
    b.box(p+Z*.002,(.137,.126,.023),'Shell',.023,.0026)
    b.box(p+Z*.009,(.138,.114,.01),'Guard',.018,.0015)
    c=p-Y*.064
    b.box(c,(.105,.027,.011),'Ceramic',.005,.0016,INSIDE)
    b.box(c-Y*.004,(.098,.019,.006),'Well',.003,.00096,INSIDE)
    print_mark(b,'identity',c-Y*.0073,.069,.0123,INSIDE)
    for s in SIDES:
        b.bolt(c+X*s*.043-Y*.0072,-Y,.00235,'Nickel',True)
        f=side(s)
        q=p+X*.067*s
        b.box(q,(.069,.026,.012),'Shell',.003,.0013,f)
        b.box(q+X*.007*s,(.056,.019,.008),'Well',.002,.00091,f)
        print_mark(b,'range',q+X*.0113*s,.051,.0126,f)
        q=p+X*.049*s+Y*.046
        b.box(q,(.037,.044,.044),'Marker',.009,.0021)
        b.bolt(q+Z*.023,Z,.0042,'Metal',True)
    q=p+Y*.066
    b.turn(q,Y,[(-.012,.017,'Gasket'),(-.003,.021,'Guard'),(.002,.021,'Oxide'),
           (.008,.018,'Metal'),(.008,.013,'Well'),(.005,.012,'Lens')],'Lens',28)
    b.shaft(q+Y*.003,q+Y*.006,.006,'Sight',18)

def swivel():
    b=Piece('Reader','LeftHand')
    b.turn(BASE,Z,[(-.008,.047,'Bumper'),(.001,.049,'Well'),(.003,.048,'Metal'),
        (.004,.042,'Gasket'),(.005,.039,'Oxide')],'Guard',36)
    b=Piece('Reader','Turntable')
    b.turn(BASE,Z,[(.005,.038,'Gasket'),(.007,.04,'Marker'),
              (.009,.043,'Guard'),(.01,.041,'Gasket')],'Guard',36)
    b.box(HINGE+Y*.023-Z*.007,(.101,.052,.010),'Guard',.008,.0012)
    b.turn(HINGE,X,[(-.062,.007,'Gasket'),(-.059,.0104,'Metal'),(-.052,.0104,'Well'),
          (-.051,.0067,'Metal'),(.051,.0067,'Well'),(.052,.0104,'Metal'),
          (.059,.0104,'Gasket'),(.062,.007,'Well')],'Well',24)
    for s in SIDES:
        q=HINGE+X*.043*s
        b.box(q+Y*.005,(.018,.028,.019),'Shell',.005,.0018)
        b.box(q-Y*.006,(.017,.012,.018),'Marker',.003,.0011)
        b.bolt(q-Y*.013,-Y,.0035,'Metal',True)
        b.bolt(HINGE+X*s*.062,X*s,.0052,'Oxide',True)
        # A copper slip collar, dark seal, and engraved stop at each trunnion.
        ring(b,HINGE+X*s*.055,X,.0109,.0036,'Bronze',.00052,20)
        ring(b,HINGE+X*s*.033,X,.0097,.0027,'Gasket',.0005,20)
    q=HINGE-Y*.007
    b.box(q,(.068,.019,.011),'Guard',.003,.0015,INSIDE)
    print_mark(b,'pulse',q-Y*.0058,.055,.014,INSIDE)
    for s in SIDES: b.bolt(q-Y*.0058+X*s*.031,-Y,.00154,'Oxide')

def display(b,p,r):
    # Dedicated radial UVs preserve the round dial at close perspective.
    buf=b.target()
    n=64
    lo,bt,rt,top=LABELS['graticule']
    def coord(c,s): return ((lo+rt+(rt-lo)*c)*.5,(top+bt+(top-bt)*s)*.5)
    rings=[(cos(2*pi*j/n),sin(2*pi*j/n)) for j in range(n)]
    base=buf.add([p]+[p+(X*c+Y*s)*r for c,s in rings])
    for j in range(n):
        t=(j+1)%n
        buf.face((base,base+j+1,base+t+1),'Graticule',False,
                 [coord(0,0),coord(*rings[j]),coord(*rings[t])])

def optics():
    b=Piece('Reader','Hinge')
    b.turn(HINGE,X,[(-.032,.008,'Metal'),(-.029,.0094,'Oxide'),(-.019,.0094,'Gasket'),
        (.019,.0094,'Oxide'),(.029,.0094,'Metal'),(.032,.008,'Gasket')],'Gasket',18)
    b.box(HINGE+Y*.015,(.062,.029,.015),'Oxide',.004,.0016)
    c=DIAL
    b.turn(c,Z,[(-.011,.058,'Guard'),(-.008,.066,'Bumper'),(-.006,.069,'Well'),
        (-.0002,.0698,'Marker'),(.0026,.0698,'Ceramic'),(.007,.068,'Shell'),
        (.010,.0665,'Shell'),(.01165,.064,'Metal'),(.01165,.061,'Well'),
        (.009,.060,'Oxide'),(.009,.058,'Well'),(.004,.057,'Lens')],'Lens',56)
    display(b,c+Z*.0042,.0577)
    # Captive grips on the bezel protect its glass. The two light rails are
    # visible edge-on when closed, signalling which way the instrument lifts.
    for s in SIDES:
        a=c+X*.067*s
        b.box(a,(.02,.061,.028),'Bumper',.007,.0021)
        b.box(a+X*.005*s+Z*.003,(.012,.052,.023),'Shell',.004,.00096)
        b.box(a+X*.004*s+Z*.015,(.011,.046,.004),'Guard',.0016,.00064)
        for j in range(4):
            q=a+X*.004*s+Z*.017+Y*(j-1.5)*.01
            b.box(q,(.005,.0073,.0019),'Sight' if j<3 else 'Oxide',.0007,.00024)
        for j in (-1,1):
            q=a+Y*.023*j+X*.012*s
            b.bolt(q,X*s,.0023,'Metal',True)
        a=c+Y*.068*s
        b.box(a,(.048,.013,.019),'Bumper',.003,.0018)
        b.box(a+Z*.006,(.04,.015,.011),'Marker',.003,.0012)
        if s<0: b.box(a+Z*.012,(.022,.005,.004),'Well',.0007,.00049)
    a=c+Y*.072
    b.box(a,(.068,.016,.015),'Guard',.003,.0013)
    b.box(a+Z*.007,(.057,.016,.009),'Shell',.003,.001)
    print_mark(b,'spot',a+Z*.0122,.048,.0117)
    for j in range(8):
        t=pi*(.125+j*.25)
        d=X*cos(t)+Y*sin(t)
        b.bolt(c+d*.0642+Z*.0115,Z,.0024,'Oxide',True)
    # A solid sweep needle and short luminous tail, both on one spindle.
    a=c+Z*.00559
    b=Piece('Needle','Sweep')
    b.prism(a,[(-.0012,-.013),(-.0012,.05),(0,.055),(.0014,.05),(.0014,-.013)],.00134,'Sight')
    b.box(a-Y*.011,(.005,.009,.0015),'AmberGate',.001,.00026)
    b.turn(c,Z,[(.0044,.006,'Oxide'),(.006,.0075,'Well'),(.0083,.0066,'Metal'),
        (.0089,.0059,'Marker'),(.0091,.0039,'Well'),(.0094,.0025,'Sight')],'Sight',22)
    for i in range(7):
        ang=(i+.8)*.043
        d=Y*cos(ang)-X*sin(ang)
        q=a+d*(.048-i*.00065)
        b.shaft(q-.00052*Z,q+.00036*Z,.00146-i*.00012,'Sight',8)

def build():
    handle()
    swivel()
    optics()
    for key in ('Reader','Needle'):
        for bit in pieces[key]:
            for buf in bit.buffers.values():
                buf.points=[grip(p) for p in buf.points]
