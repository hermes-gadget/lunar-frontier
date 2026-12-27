"""Service shoulders, analogue thermal instruments and field markings."""
from workshop import *


def nameplate(a, p, f):
    u, v, n = f
    p = a.panel(p, f, .958, 1.081, 'paint', .069)
    a.label(p+v*.132, f, 'G12', .312, 'bone', .169, .198)
    a.label(p-v*.146, f, 'GALLERY BORER', .068, 'ivory', .141, .202)
    a.box(p-v*.291, (.733,.053,.01), 'orange', 0, 0, f)
    a.label(p-v*.402, f, '12 kW', .06, 'mist', .135, .23)
    if not a.low:
        for j in range(3):
            a.box(p+v*.39+u*(.289-j*.064),(.036,.035,.008),'orange',0,0,f)
        a.label(p+v*.39-u*.22, f, 'SERIES', .038, 'mist', .136)
    else:
        for i in BOTH:
            for j in BOTH:
                a.band(p+u*(i*.397)+v*(j*.45),n,.021,.026,'alloy',12)


def dial(a, p, s):
    f = face(s)
    u, v, n = f
    a.turn(p,n,[(0,.332),(.052,.332,'alloy'),(.079,.301,'seal'),
                (.079,.278,'ink'),(.061,.262,'paint')],'grid',40)
    # The instrument travels with the actual grid temperature. A 90 C
    # thermal trip starts the red zone, seven tenths of the way around.
    for i in range(21):
        angle = -2.17 + 4.34*i/20
        r = v*cos(angle)+u*sin(angle)
        height = .059 if i%5==0 else .032
        a.box(p+n*.068+r*(.244-height*.5),(.015,height,.008),
              'red' if i>=14 else 'ivory',0,0,frame(r.cross(n),r))
    if not a.low:
        for j,label in enumerate(['20','70','120']):
            angle = -2.17 + 2.17*j
            q = p+n*.078 + (v*cos(angle)+u*sin(angle))*.143
            a.label(q,f,label,.039,'ivory',.129)
    a.label(p+n*.076-v*.169, f, 'TEMP',.045,'mist',.148)
    pin = Part('GaugeA' if s>0 else 'GaugeB',p+n*.084)
    pin.prism(O,[(-.024,-.076),(.024,-.076),(.011,.199),(-.011,.199)],
              .014,'amber',f)
    pin.band(O,n,.043,.047,'alloy',16)
    pin.band(n*.025,n,.012,.021,'ink',12)
    return pin


def terminal(a, p, s):
    f = face(s)
    u, v, n = f
    lens = a.panel(p, f, .951, 1.317, 'mist', .103)
    pin = dial(a, lens+v*.218, s)
    rail = lens-v*.351
    a.box(rail,(.775,.386,.049),'ink',.053,.007,f)
    # Glove-sized isolation switch and a keyed pair of service couplers.
    for t, pigment in enumerate(['orange','ivory','red']):
        q = rail+n*.025+u*((t-1)*.227)
        large = t==2
        a.band(q+n*.033,n,.075,.104 if large else .086,'seal',16)
        a.band(q+n*.073,n,.061,.086 if large else .059,pigment,18)
        if not a.low and not large:
            a.band(q+n*.109,n,.031,.046,'grid',14)
            a.box(q+n*.121,(.016,.061,.014),'silver',.003,0,f)
    if not a.low:
        a.label(rail+n*.034-v*.144, f, 'BUS    KEY   STOP',.041,'ivory',.137)
    return pin


def screen(a, lens, p, f):
    """Three replaceable signal panes carry the game's running/fault colours."""
    u, _, n = f
    a.box(p,(.753,.182,.063),'seal',.036,.005,f)
    for j in [-1,0,1]:
        lens.box(p+n*.033+u*(j*.216),(.186,.079,.036),'ivory',.015,0,f)


def breather(a, p, f):
    """Copper-backed dust louvres and the split service cover."""
    u, _, n = f
    a.box(p,(1.156,1.426,.072),'ink',.092,.009,f)
    a.box(p+n*.04,(.991,1.258,.054),'black',.064,.006,f)
    a.bezel(p+n*.077,1.083,1.328,.051,.061,.087,'alloy',f)
    for j in range(9):
        lip = p+n*.08+Z*((j-4)*.127)
        a.box(lip,(.96,.079,.068),'copper',.015,.004,f)
        if not a.low:
            a.box(lip+n*.027+Z*.03,(.966,.039,.114),'grid',.008,.003,
                  frame(u,Z*.954-n*.299))
    for s in BOTH:
        a.box(p+n*.114+u*(s*.308),(.04,1.202,.069),'armor',.005,.005,f)
    a.studs(p+n*.104,f,.984,1.206,.026)


def cheek(a, end, t):
    """Chamfered, tapered bearing cheeks lift the bridge above the deck."""
    u, _, n = face(end)
    x = u*t
    p = x*1.7 + n*1.486
    a.box(p+Z*2.067,(1.115,1.455,2.793),'ink',.151,.022)
    outer = [(-.596,.901),(-.411,.731),(.386,.731),(.627,1.011),
             (.627,2.736),(.384,2.994),(-.46,2.994),(-.59,2.674)]
    a.prism(p+n*.626,[(i*t,j) for i,j in outer],.297,'ivory',face(end),.032)
    a.box(p+Z*3.106,(1.249,1.522,.497),'orange',.143,.031)
    a.box(p+Z*3.372,(1.243,1.517,.219),'grid',.138,.017)
    # Outer side strut, offset from both the front cover and the rail.
    side_frame = frame(Z.cross(x),Z)
    cover = p+x*.558+Z*1.874
    a.box(cover,(1.315,2.22,.107),'pearl',.137,.019,side_frame)
    if a.far:
        a.box(cover+x*.117+Z*.135,(1.077,1.342,.166),'paint',.063,0,side_frame)
        a.box(p+n*.796+Z*1.9,(.936,1.171,.095),'grid',.063,0,face(end))
        if t>0:a.band(p+n*.875+Z*2.15,n,.14,.311,'seal',24)
        a.box(x*1.067+n*2.05+Z*1.89,(.121,.165,2.054),'copper')
        a.box(p+n*.787+Z*(1.254 if t<0 else 1.105),(.753,.183,.061),'ink',0,0,face(end))
        return
    breather(a,cover+x*.074+Z*.138,side_frame)
    for h in [.921,3.078]:
        a.box(p+x*.626+Z*h,(1.074,.161,.054),'ink',.028,.008,side_frame)
        a.box(p+x*.659+Z*h,(.781,.083,.022),'alloy',.02,0,side_frame)
    # The bent return line is visible behind the inner edge of each panel.
    for i in range(1 if a.low else 2):
        shift = n*i*.239
        path = [p-x*.383+Z*.837, p-x*.605+Z*.837,
                p-x*.605+Z*2.817,p-x*.513+Z*2.91,p-x*.513+Z*3.186]
        a.pipe([q+shift for q in path],.042 if i else .061,'copper' if not i else 'rubber',.099)
        if not a.low:
            for h in [1.164,2.473]:
                a.band(p-x*.605+Z*h+shift,Z,.104,.078,'silver',12)
    if not a.low:
        a.label(cover+x*.059-Z*.674,side_frame,'RETURN     /     02',.056,'paint',.134)
        a.box(cover+x*.058-Z*.779,(.916,.04,.024),'clay',0,0,side_frame)
        # Small removable tie-rods at the corner shoulders.
        for k in BOTH:
            q = p + u*.438*k + n*.791
            a.box(q+Z*2.687,(.081,.134,.046),'alloy',.012,.004,face(end))
            a.lug(q+Z*2.686+n*.028,n,.029,True)


def tie_rod(a, f, t):
    """Load paths beside the aperture, clear of the translating slide eyes."""
    u, _, n = f
    x = u*t
    p = x*1.037+n*2.035
    a.band(p+Z*1.833,Z,2.163,.056,'silver',16)
    a.band(p+Z*1.361,Z,.834,.085,'ink',16)
    a.band(p+Z*1.294,Z,.569,.088,'copper',16)
    for h in [.871,2.777]:
        a.box(p+x*.059+Z*h,(.276,.155,.216),'grid',.03,.009)
        a.band(p+Z*h+n*.12,n,.092,.071,'alloy',12)
        if not a.low:a.lug(p+Z*h+n*.167,n,.043,True)
    for h in [1.,1.743,2.677]:
        a.band(p+Z*h,Z,.07,.104,'orange',16)
    if not a.low:
        for h in [1.651,1.703,1.807,2.734]:
            a.band(p+Z*h,Z,.028,.092,'machined',16)
        # Hose ferrule and a short flexible high-pressure return.
        a.pipe([p+Z*1.656,p+n*.104+Z*1.656,p+n*.136+Z*1.509,
                p+n*.136+Z*.851,p+x*.295+n*.136+Z*.752],.026,'rubber',.067)
        a.band(p+Z*1.654+n*.073,n,.12,.05,'alloy',12)


def front(a, live, s):
    f = face(s)
    u, v, n = f
    for t in BOTH:
        cheek(a,s,t)
    if a.far:
        return
    for t in BOTH:
        tie_rod(a,f,t)
    left = -u*1.7+n*2.273
    right = u*1.7+n*2.273
    nameplate(a,left+Z*1.981,f)
    pin = terminal(a,right+Z*1.926,s)
    screen(a,live,left+Z*1.254,f)
    screen(a,live,right+Z*1.105,f)
    # An orange hand-rail stops a tether brushing the control face.
    for p in [left, right]:
        q = p+Z*2.76
        a.pipe([q-u*.316-n*.046,q-u*.316+n*.119,
                q+u*.316+n*.119,q+u*.316-n*.046],.031,'orange',.071)
        for t in BOTH:
            a.band(q+u*.316*t,n,.083,.063,'ink',16)
        # The base sits on an insulating shoe bolted to the frame.
        foot = p+Z*.876
        a.box(foot,(.801,.123,.042),'grid',.028,.007,f)
        a.box(foot+n*.022,(.523,.056,.016),'mist',.012,0,f)
        if not a.low:
            for t in BOTH:
                a.lug(foot+n*.026+u*(.329*t),n,.027,True)
    return pin
