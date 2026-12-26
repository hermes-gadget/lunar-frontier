"""P07. Insulated thermal bank with a large buffer, paired side vessels and louvers."""
from plantkit import *

def sphere(b,p,r,m,trim):
    p=V(p)
    # Fabric gores terminate at two machined polar caps. Each hoop is a
    # separate raised compression band over the creased foil.
    shell=[]
    for i in range(25):
        a=-1.463+2.926*i/24
        shell.append((r*sin(a),r*cos(a),m))
    b.turn(p,Z,shell,m,40)
    for i in (-1,1):
        axis=Z*i
        b.turn(p+axis*r*.858,axis,[(0,r*.502,'ink'),(r*.063,r*.441,trim),
            (r*.113,r*.32,'alloy'),(r*.154,r*.241,'ink'),(r*.184,r*.218,'titanium')],'armor',24)
        for j in range(8):
            a=j*pi/4
            b.bolt(p+axis*r*1.038+V((cos(a),sin(a),0))*r*.19,axis,.022*r,'alloy')
    for i in range(10):
        a=i*pi*.2
        u=V((cos(a),sin(a),0))
        # Narrow ribs follow the real sphere silhouette.
        path=[p+Z*sin(t*.164)*r*1.008+u*cos(t*.164)*r*1.008 for t in range(-7,8)]
        b.pipe(path,.018*r,'alloy',.021,7)
    for h in (-.55,.55):
        q=p+Z*h*r
        annulus(b,q,Z,.852*r,.046*r,.048*r,'armor',36)
    annulus(b,p,Z,1.027*r,.047*r,.142*r,'ink',36)
    annulus(b,p,Z,1.037*r,.027*r,.061*r,trim,36)
    for i in range(10):
        a=i*pi/5
        u=V((cos(a),sin(a),0))
        q=p+u*1.044*r
        b.box(q,(.117*r,.182*r,.068*r),'armor',.016,.006,frame(Z.cross(u),Z))
        b.bolt(q+u*.041*r,u,.027*r,'alloy',True)

def vessels():
    b=Module('ThermalAccumulators')
    sphere(b,(.855,0,4.177),1.278,'copper','ivory')
    for s in (-1,1):
        sphere(b,(-1.36,s*.88,3.704),.742,'silver','heat')
    # Bundled supply and return loops bridge instruments to their thermal collars.
    for s in (-1,1):
        p=V((-1.36,s*.88,4.527))
        b.pipe([p,p+Z*.234,p+Z*.353+X*.543,p+X*.641+Z*.433-Y*s*.382,p+X*.649+Z*.537-Y*s*.671,
            (.098,s*.221,5.427),(.449,s*.114,5.658),(.881,s*.114,5.658),(.881,s*.114,5.388)],.059,
               'brass' if s>0 else 'alloy',.157,14)
        b.pipe([p,p-X*.326,p-X*.764-Z*.311,p-X*.816-Z*1.184,p-X*.586-Z*1.693,
                (-1.892,s*1.017,2.575)],.072,'armor',.214,12)
        for dz in (-.468,-.943):
            b.shaft(p+Z*(dz-.067)-X*.813,p+Z*(dz+.067)-X*.813,.091,'alloy',14)
        # Raised equatorial service saddle, guard plates and calorimeter access.
        p=V((.855,1.239*s,4.169))
        f=FRONT if s>0 else INSIDE
        b.box(p,(1.169,.618,.304),'ivory',.127,.021,f)
        b.box(p+Y*.149*s,(.984,.449,.099),'ink',.092,.014,f)
        b.tag('heatwid',local(p,f,.216,0,.201),.327,.256,f)
        b.tag('heatw',local(p,f,-.192,.002,.201),.392,.08,f)
        ringposts(b,p+Y*.199*s,f,.864,.331,.017)
        p=V((-1.36,s*1.649,3.701))
        b.turn(p,Y*s,[(-.169,.37,'armor'),(.016,.363,'ink'),(.067,.337,'titanium'),(.101,.256,'ink'),
                    (.128,.198,'heat'),(.157,.142,'black')],'ink',20)
        b.bolt(p+Y*.167*s,Y*s,.093,'titanium',True)
        for i in range(8):
            a=i*pi/4
            b.bolt(p+Y*.077*s+X*.279*cos(a)+Z*.279*sin(a),Y*s,.026,'alloy',True)

def platform():
    b=Module('ThermalSupport')
    b.box((0,0,2.78),(4.516,3.438,.343),'ink',.223,.035)
    b.box((0,0,2.928),(4.649,3.48,.116),'alloy',.18,.013)
    # The four compression shoes bear on an insulated annular seat.
    annulus(b,(.855,0,3.357),Z,1.117,.205,.114,'ink',40)
    annulus(b,(.855,0,3.361),Z,1.123,.019,.041,'titanium',40)
    b.turn((.855,0,2.941),Z,[(0,.671,'ink'),(.067,.693,'titanium'),(.11,.73,'armor'),
        (.168,.729,'black'),(.22,.787,'ink')],'armor',36)
    for s in (-1,1):
        f=side(s)
        b.box((2.259*s,0,2.731),(2.966,.381,.126),'ivory',.104,.013,f)
        b.box((2.33*s,0,2.722),(1.354,.262,.076),'black',.041,.009,f)
        b.tag('thermalw',(2.372*s,0,2.723),.886,.146,f)
        for t in (-1,1):
            v=V((2.012*s,t*1.202,1.119))
            b.box(v+Z*.803,(.572,.759,1.729),'armor',.153,.025)
            b.box(v+Z*.873+X*.199*s,(.259,.623,1.528),'ivory',.063,.016)
            b.box(v+Z*.747+X*.32*s,(.387,.814,.11),'black',.073,.009,f)
            for i in range(4):
                b.box(v+Z*(.494+.181*i)+X*.382*s,(.274,.079,.041),'titanium',.016,.006,f)
            b.beam(v+Z*.247+X*.241*s,v+Z*1.462-X*.104*s+Y*t*.284,.092,.106,'orange',.014)
            b.box(v+Z*1.309,(.688,.792,.16),'black',.083,.014)
            b.box(v+Z*1.487,(.652,.721,.093),'heat',.071,.009)
            b.box((2.37*s,.981*t,2.739),(.052,.39,.076),'lamp',.019,.008)
        b.box((0,s*1.749,2.731),(3.602,.317,.144),'ivory',.063,.011,FRONT if s>0 else INSIDE)
        b.tag('thermalsub',(0,s*1.828,2.715),1.109,.11,FRONT if s>0 else INSIDE)
        for i in (-1,1):
            p=V((.855+i*.788,s*.789,3.206))
            b.beam(p+X*.206*i+Y*.209*s-Z*.289,p-X*.033*i+Z*.159,.205,.261,'armor',.028)
            b.box(p+Z*.088,(.311,.311,.183),'titanium',.068,.011)
            b.bolt(p+Z*.186,Z,.041,'alloy',True)
        b.turn((-1.36,s*.882,2.951),Z,[(0,.592,'armor'),(.071,.601,'ink'),(.121,.544,'ivory'),
                  (.182,.534,'black'),(.22,.514,'titanium')],'ink',24)
        # Exposed fins and individually hinged thermal shutters.
        b.box((0,s*1.272,1.879),(3.287,.748,1.332),'ink',.087,.014)
        for i in range(26):
            x=(i-12.5)*.118
            b.box((x,s*1.639,1.953),(.053,.078,1.021),'brass',.016,.008)
        for i in (-1,1):
            q=V((1.398*i,1.71*s,1.936))
            b.box(q,(.362,.206,1.238),'armor',.061,.011)
            if s>0:
                if i<0:
                    instrument(b,q+Y*.116,FRONT,'heat','heatwid')
                else:
                    handwheel(b,q+Y*.099,FRONT,.157)
                    b.tag('warm',q+Y*.106+Z*.348,.277,.065,FRONT)
                    b.tag('cold',q+Y*.106-Z*.342,.277,.065,FRONT)
            else:
                b.tag('valve',q-Y*.109+Z*.377,.277,.066,INSIDE)
                vent(b,q-Y*.107,INSIDE,.292,.59,6)
        for j in range(5):
            q=V((0,1.789*s,1.468+j*.224))
            name=('Front' if s>0 else 'Rear')+'Vane'+str(j+1)
            leaf=Module(name,q,rest=(radians(-43*s),0,0),motion={'axis':'X','closed_deg':0,'open_deg':-59*s})
            leaf.box(q,(2.197,.175,.084),'mist' if j%2 else 'alloy',.022,.009,FRONT if s>0 else INSIDE)
            leaf.box(q+Z*.072+Y*s*.046,(2.136,.019,.027),'heat',.009,.004)
            for t in (-1,1):
                leaf.shaft(q+X*t*1.039,q+X*t*1.271,.046,'titanium',12)
                b.shaft(q+X*t*1.142,q+X*t*1.191,.071,'black',14)
    for j in range(3):
        b.box(((j-1)*1.326,0,2.594),(.518,1.179,.044),'armor',.041,.008)
        b.box(((j-1)*1.326,0,2.568),(.091,.883,.028),'lamp',.012,.005)

def build():
    transfer('thermal')
    platform()
    vessels()
