"""Torque boxes, cooling loops, lamp hoods and the overhead surge bin."""
from workshop import *


def illuminator(a, lights, p, f):
    u, _, n = f
    a.box(p,(.643,.271,.17),'seal',.07,.008,f)
    if a.far:
        return
    a.bezel(p+n*.08,.576,.223,.042,.033,.039,'alloy',f)
    for i in [-1,1]:
        lights.box(p+n*.092+u*i*.123,(.211,.119,.026),'lamp',.024,0,f)
    a.box(p+Z*.15+n*.027,(.629,.046,.247),'grid',.012,.008,f)
    if not a.low:
        a.studs(p+n*.101,f,.519,.157,.012)


def grazer(a,s,lights):
    """Inset task lamp on the left cheek grazes the teeth at grade."""
    u, _, n = face(s)
    p = n*2.228-u*1.096+Z*2.116
    cut = frame(u*.81-n*.586,Z)
    a.box(p,(.155,.612,.124),'ink',.039,.008,cut)
    if not a.far:
        a.box(p+cut[2]*.061,(.122,.521,.043),'alloy',.026,.005,cut)
        for i in BOTH:
            lights.box(p+cut[2]*.085+Z*(i*.119),(.074,.204,.023),'lamp',.018,0,cut)


def top(a, s, lights):
    """A rising arch wraps each feed cylinder. End hoses remain exposed."""
    f = face(s)
    u, _, n = f
    p = n*1.539
    grazer(a,s,lights)
    outer = [(-2.302,3.465),(-2.153,3.296),(-.682,3.296),(-.508,3.139),
             (.508,3.139),(.682,3.296),(2.153,3.296),(2.302,3.465),
             (2.302,3.684),(2.02,3.929),(1.048,3.929),(.691,4.222),
             (-.691,4.222),(-1.048,3.929),(-2.02,3.929),(-2.302,3.684)]
    a.prism(p,outer,1.356,'grid',f,.043)
    # The centre motor dome rises through a copper expansion joint.
    a.band(p+Z*4.12,Z,.418,.711,'ink',36)
    a.band(p+Z*4.296,Z,.091,.737,'copper',36)
    a.turn(p,Z,[(4.315,.669),(4.40,.678),(4.463,.58,'alloy'),
                (4.482,.546,'ink')],'ivory',32)
    a.box(p+Z*3.562+n*.677,(2.178,.642,.133),'ivory',.155,.021,f)
    # The two wing fairings have an angled landing at each end.
    for t in BOTH:
        q = p+u*(1.68*t)+Z*3.613+n*.677
        a.box(q,(1.083,.565,.148),'pearl',.113,.023,f)
        if not a.far:
            a.box(q+Z*.016+n*.079,(.866,.317,.044),'paint',.055,.006,f)
            for i in range(5):
                a.box(q+u*(i-2)*.147+Z*.023+n*.111,(.084,.217,.086),
                      'alloy',.019,.006,f)
        illuminator(a,lights,n*2.276+u*(1.47*t)+Z*3.095,f)
        if a.far:
            a.box(p+u*t*1.291+Z*4.265,(1.446,.158,.154),'copper')
            a.box(p+u*t*1.936+Z*4.078,(.174,.171,.36),'armor')
            a.box(p+u*t*1.267+Z*4.091,(.112,.814,.404),'orange')
        if not a.far:
            # Protective loops over the high-flow oil lines and return seals.
            for branch in range(1 if a.low else 2):
                r = u*t
                q = p+n*(.025+.426*branch)
                path = [q+r*1.961+Z*3.874, q+r*1.961+Z*4.122,
                        q+r*1.816+Z*4.264, q+r*.708+Z*4.264,
                        q+r*.493+Z*4.168]
                a.pipe(path,.083 if not branch else .055,
                       'copper' if branch==0 else 'rubber',.115,14)
                a.band(path[0]+Z*.088,Z,.087,.116,'alloy',16)
                if not a.low:
                    for step in [1.18,1.743]:
                        a.band(q+r*step+Z*4.264,r,.092,.098,'titanium',16)
            a.box(p+u*(t*1.267)+Z*4.091,(.112,.814,.404),'orange',.043,.014)
    if a.far:
        return
    a.band(p+Z*4.49,Z,.052,.41,'grid',28)
    a.band(p+Z*4.521,Z,.033,.232,'silver',24)
    if not a.low:
        for at in a.circle(p+Z*4.481, PLAN,.486,12):
            a.lug(at,Z,.029)
    q = p+n*.749+Z*3.577
    a.box(q,(1.908,.474,.049),'paint',.058,.008,f)
    a.label(q+n*.027, f, 'TWIN DRIVE',.157,'ivory',.151,.181)
    for t in BOTH:
        a.label(q+n*.027+u*t*.773,f,'>' if t<0 else '<',.198,'orange',.262)
    a.studs(q+n*.029,f,1.79,.365,.015)
    # Torque reaction mark above the bearing cover.
    if not a.low:
        a.stripe(n*2.221+Z*3.195,f,8,.113,.061,.074,'orange')


def crossing(a,s,live):
    f=side(s)
    _, _, n=f
    p=n*1.648
    a.box(p+Z*3.266,(1.133,2.892,1.424),'grid',.101,.021)
    a.box(p+Z*3.664,(1.286,2.203,.818),'ivory',.191,.034)
    a.box(p+n*.584+Z*2.795,(2.163,.388,.208),'orange' if s>0 else 'ink',.078,.013,f)
    a.box(p+n*.659+Z*3.532,(1.969,.792,.083),'pearl',.135,.011,f)
    # Feed into the output gauge. One clean arrow avoids implying an inlet.
    if a.far:
        a.box(p+n*.513+Z*4.321,(.079,1.554,.079),'orange')
        for t in BOTH:
            a.box(p+n*.513+Y*.763*t+Z*4.184,(.079,.078,.31),'orange')
        return
    a.label(p+n*.708+Z*3.59,f,'G12',.364,'paint',.165,.167)
    a.label(p+n*.708+Z*3.29,f,'TWIN  /  12 kW',.071,'paint',.137,.247)
    a.studs(p+n*.706+Z*3.536,f,1.73,.569,.034)
    q=p+n*.692+Z*2.795
    if s>0:
        a.label(q,f,'OUT',.146,'paint',.172,.182)
        for t in BOTH:
            for j in range(3):
                a.label(q+Y*t*(.404+j*.15),f,'>' if t<0 else '<',.18,'paint',.179)
    else:
        a.label(q,f,'GALLERY  BORER',.12,'ivory',.149,.243)
    for t in BOTH:
        live.box(q+n*.017+Y*t*.905,(.107,.202,.038),'ivory',.018,0,f)
    # Top deck airless cooling fins and a protected lifting bail.
    a.box(p+Z*4.061,(.982,1.682,.103),'ink',.071,.011)
    for i in range(10):
        q = p+Z*4.14+Y*((i-4.5)*.143)
        a.box(q,(.876,.084,.116),'armor',.031,.006)
    a.pipe([p+n*.513+Y*.763+Z*4.,p+n*.513+Y*.763+Z*4.321,
            p+n*.513-Y*.763+Z*4.321,p+n*.513-Y*.763+Z*4.],.044,'orange',.094)


def hopper(a,live):
    """Receiver with split seam, roof screen and protected operating beacon."""
    # The live bus insulator goes between the two pressure lines.
    socket = V((-1.5,1.75,3.92))
    a.band(socket+Z*.043,Z,.131,.168,'ink',20)
    a.band(socket+Z*.119,Z,.041,.149,'copper',20)
    a.band(socket+Z*.154,Z,.053,.114,'ivory',20)
    a.box(Z*3.354,(2.437,1.913,1.181),'grid',.12,.021)
    a.box(Z*3.966,(2.47,1.941,.362),'orange',.127,.018)
    a.box(Z*4.141,(2.24,1.688,.188),'seal',.139,.012)
    if a.far:
        a.band(X*.822+Z*4.39,Z,.478,.149,'grid',16)
    if not a.far:
        for i in range(-5,6):
            a.box(X*(i*.179)+Z*4.232,(.094,1.477,.103),'alloy',.017,.007)
        p=X*.822+Z*4.271
        a.band(p+Z*.057,Z,.127,.161,'titanium',24)
        a.band(p+Z*.214,Z,.239,.125,'ink',24)
        live.band(p+Z*.219,Z,.171,.129,'ivory',22)
        a.band(p+Z*.339,Z,.064,.141,'orange',22)
        if not a.low:
            for at in a.circle(p+Z*.226,PLAN,.139,6):
                a.band(at,Z,.231,.009,'alloy',8)
