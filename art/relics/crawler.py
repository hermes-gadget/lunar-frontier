"""C08 Plover. Low twin tracks, packed vacuum blanket and failed prism head."""
from legacy import *

OFFSET=-.102
AXLE=1.109
R=.405
H=.466
WIDTH=1.211
FRONT_BAY=V((.102,1.36,.966))
def wheel(b,p,s,powered):
    n=X*s
    b.turn(p,n,[(-.218,.308,'storm'),(-.186,.342,'loam'),(-.109,.349,'granite'),
      (-.037,.354,'storm'),(.061,.352,'granite'),(.156,.342,'loam'),(.202,.337,'storm'),
      (.212,.295,'ink'),(.176,.28,'granite'),(.179,.143,'steel'),(.198,.132,'alloy'),
      (.217,.129,'sand'),(.231,.101,'granite'),(.263,.097,'ink')],'storm',22)
    ringbolt(b,p+n*.205,n,.211,8,.021,'silt')
    ringbolt(b,p+n*.264,n,.061,5,.014,'steel')
    for j in range(8):
        t=j*TAU/8+pi/8
        a=Z*cos(t)+Y*sin(t)
        b.beam(p+n*.19+a*.137,p+n*.19+a*.277,.042,.036,'steel' if powered else 'silt',.003,n)
    if powered:
        b.turn(p,n,[(.258,.085,'seal'),(.281,.088,'loam'),(.287,.067,'steel')],'steel',12)
        for j in range(11):
            t=j*TAU/11
            a=Z*cos(t)+Y*sin(t)
            u=a.cross(n)
            b.box(p+a*.338+n*.022,(.084,.08,.077),'silt',0,0,frame(u,a))
    else:
        annulus(b,p+n*.199,n,.294,.023,.031,'sand',24)
    b.shaft(p-n*.445,p-n*.204,.181,'steel',12)
    b.shaft(p-n*.382,p-n*.298,.216,'seal',12)

def bogie(b,p,s):
    n=X*s
    b.turn(p,n,[(-.142,.165,'loam'),(-.116,.196,'storm'),(.108,.196,'loam'),(.135,.176,'silt'),
        (.143,.132,'ink'),(.151,.092,'alloy'),(.179,.082,'granite'),(.192,.047,'storm')],'silt',18)
    ringbolt(b,p+X*s*.145,n,.116,6,.014,'steel')
    b.bolt(p+n*.194,n,.023,'alloy')

def links():
    # Fourteen links per straight and eight on each idler. The two parallel
    # barrel tracks are sized so every bottom grouser meets the same plane.
    for t in SIDES:
        for i in range(14):
            y=t*(-AXLE+(i+.5)*(2*AXLE/14))
            yield y,H+t*R,t*Y,t*Z,t<0
        for i in range(8):
            a=pi*(i+.5)/8
            yield t*(AXLE+R*sin(a)),H+t*R*cos(a),t*(Y*cos(a)-Z*sin(a)),t*(Z*cos(a)+Y*sin(a)),False

def drive_train():
    for s in SIDES:
        center=V((WIDTH*s,OFFSET,0))
        name='WestTrack' if s<0 else 'EastTrack'
        b=Module(name,center)
        n=X*s
        for y in (-.971,0,.971):
            CONTACTS.append({'position_m':godot(center+Y*y),'span_m':.553,'node':name})
        hull(center+Z*H,(.548,2.898,.889))
        for j,(y,z,tan,normal,base) in enumerate(links()):
            p=center+Y*y+Z*z
            # A buckled return on the starboard upper span.
            if s>0 and j in (27,28,29,30,31):
                t=(j-29)*pi/3
                p+=Z*(.043*(cos(t)+1.))
                slope=-.043*sin(t)*(pi/3)/(2*AXLE/14)
                tan=(Y+Z*slope).normalized()
                normal=X.cross(tan)
            f=(X,tan,normal)
            b.box(p,(.544,.146,.072),'loam',.016,0,f)
            b.box(p+normal*.036,(.532,.116,.019),'storm' if base else 'silt',.018,0,f)
            for r in SIDES:
                u=p+normal*.054+X*r*.128
                b.beam(u+X*r*.114+tan*.032,u-X*r*.121-tan*.032,
                    .035,.014,'silt' if j%3 else 'storm',0,normal)
            c=p+tan*.076
            b.shaft(c-n*.268,c+n*.286,.021,'granite',6)
            b.shaft(c+n*.259,c+n*.295,.039,'silt' if j%4 else 'alloy',8)
            if j%2==0:
                b.bolt(p+n*.273,n,.019,'titanium')
        for t in SIDES:
            q=center+Y*t*AXLE+Z*H
            wheel(b,q,s,t<0)
            c=q-Y*t*.521+Z*.116
            rail(b,q-X*s*.187,c-X*s*.187,.052,'storm','sand')
        b.box(center+Z*.511,(.211,2.297,.267),'granite',.046,.011)
        for j in range(4):
            q=center+Z*.291+Y*(j-1.5)*.434
            bogie(b,q,s)
            n=X*s
            a=q+n*.147
            c=q+Y*(.172*(1 if j%2 else -1))+Z*.237+n*.129
            b.beam(a,c,.072,.064,'armor',.007,n)
            b.shaft(c-X*.101,c+X*.091,.089,'steel',12)
            b.bolt(c+n*.101,n,.027,'seal',True)
            b.shaft(c+n*.04-Z*.166,c+n*.056+Z*.199,.046,'ink',12)
            for k in range(5):
                d=c+Z*(k-.5)*.029+n*.049
                b.shaft(d,d+Z*.014,.059,'sand' if j==3 else 'steel',12)
        sideplate=center+n*.172+Z*.637
        b.box(sideplate,(1.439,.257,.118),'bluesteel',.046,.007,side(s))
        b.box(sideplate+n*.057,(1.341,.193,.042),'silt',.038,.007,side(s))
        b.tag('drive',sideplate+n*.081-Y*s*.396,.317,.069,side(s))
        b.tag('C08',sideplate+n*.081+Y*s*.309,.242,.105,side(s))
        ringposts(b,sideplate+n*.082,side(s),1.238,.108,.02)

def tub():
    b=Module('Plover')
    q=V((.0,OFFSET,.728))
    b.box(q-Y*.105,(1.895,2.261,.381),'granite',.223,.022)
    b.box(q-Z*.188,(1.672,2.261,.217),'loam',.191,.015)
    b.box(q+Z*.173-Y*.234,(1.961,2.251,.166),'worn',.199,.014)
    hull(q,(1.953,2.341,.722))
    p=q+Z*.484
    b.box(p-Y*.123,(1.974,2.252,.519),'bluesteel',.173,.018)
    b.box(p+Z*.239,(2.063,2.58,.131),'titanium',.181,.015)
    b.box(p+Z*.307,(2.056,2.555,.067),'worn',.15,.008)
    b.box(p+Z*.328,(1.931,2.416,.076),'indigo',.143,.006)
    hull(p+Z*.08,(1.965,2.512,.583))
    for s in SIDES:
        n=X*s
        f=side(s)
        # Dust ward behind each folded outer panel.
        h=q+n*1.235+Z*(.337 if s<0 else .392)
        b.box(h,(.583,2.887,.084),'storm',.093,.011)
        b.box(h+Z*.044,(.561,2.767,.059),'canvas',.073,.006)
        for t in SIDES:
            k=h+Y*1.287*t
            b.box(k-Z*.009,(.594,.109,.096),'silt',.013,.005)
            k+=Y*.113*t+Z*.149
            b.box(k-Y*.137*t-Z*.047,(.289,.283,.228),'granite',.021,.006)
            b.box(k,(.493,.291,.231),'indigo',.045,.008,facing(t))
            b.box(k+Y*.119*t,(.436,.208,.062),'worn',.036,.005,facing(t))
            b.box(k+Y*.152*t,(.374,.132,.061),'granite',.026,.004,facing(t))
            for j in range(3):
                u=k+X*(j-1)*.113+Y*.189*t
                b.shaft(u-Y*t*.017,u+Y*t*.016,.048,'indigo',12)
                b.shaft(u+Y*t*.017,u+Y*t*.024,.035,
                    'whitehot' if (t>0 and s<0 and j==1) else 'optic',12)
        q0=p+n*1.144+Z*.139
        b.box(q0,(1.947,.414,.452),'indigo',.057,.009,f)
        for i in range(3):
            c=q0+Y*s*(i-1)*.638+n*.241
            b.box(c,(.623,.391,.101),'silt' if i<2 else 'canvas',.04,.007,f)
            c+=n*.049
            if i==1:
                b.box(c,(.512,.313,.031),'sand',.028,.004,f)
                b.tag('C08',c+n*.017+Z*.057,.291,.138,f)
                b.tag('C08sub',c+n*.017-Z*.077,.328,.037,f)
                ringposts(b,c+n*.018,f,.437,.229,.014)
            if i==0: vent(b,c+n*.017,f,.544,.309,5)
            if i==2:
                b.tag('wing',c+n*.003,.265,.248,f)
                ringposts(b,c+n*.003,f,.51,.268,.02,True)
        for t in SIDES:
            z=q+n*1.445+Y*t*.933+Z*.683
            b.pipe([z-Z*.284,z-Z*.168+n*.059,z+Z*.11+n*.072,z+Z*.129-n*.377],.031,'silt',.061)
            b.shaft(z-Z*.091+n*.061,z-Z*.019+n*.066,.043,'sand',10)
    return b

def cover():
    b=Module('DustMantle')
    # Four pleats from a failed roll-back. The upper section is pulled
    # across two lift bars and falls around the port edge.
    seams=[]
    top_grid=[]
    for layer in range(4):
        end=1.-.211*layer
        width=2.41-.054*layer
        offset=-.061*layer
        rows,cols=13,39
        buf=b.target()
        points=[]
        uv=[]
        front=[]
        back=[]
        left=[]
        right=[]
        for j in range(rows+1):
            t=j/rows
            for i in range(cols+1):
                u=i/cols
                hem=sin(pi*u)
                x=offset+(u-.5)*width
                y=-1.295+(end+1.295)*t+.043*sin(u*7.94+layer*.77)+.042*sin(u*3.21+t*9.17)
                z=1.638+layer*.097
                z+=.089*hem-.096*(1.-hem)**3
                z+=.034*sin(5.851*u+t*4.134)-.027*sin(u*21.53+t*2.91)
                z+=.011*sin(u*49.-t*7.35+layer*1.32)*(.31+t)
                z+=.029*sin(7.8*t)-.037*(1.-t)**9+.071*(1.-t)**16
                z+=.085*layer*max(0.,u-.41)*t
                if layer==3:
                    z+=.116*max(0.,sin(pi*(t+.042)))*(.151+u)
                p=V((x,y,z))
                points.append(p)
                uv.append((u*2.307,t*1.831))
                if j==rows: front.append(p)
                if j==0: back.append(p)
                if i==0: left.append(p)
                if i==cols: right.append(p)
        start=buf.add(points)
        for j in range(rows):
            for i in range(cols):
                k=j*(cols+1)+i
                corners=(k,k+1,k+cols+2,k+cols+1)
                cloth=['silt','loam','storm','storm'][layer]
                if layer==3 and i in (8,9,31,32): cloth='storm'
                if layer==3 and j in (11,12): cloth='silt'
                buf.face([start+v for v in corners],cloth,True,[uv[v] for v in corners])
        # Closed folded hem. A lower return surface avoids a one-sided
        # sheet appearing to vanish from the rear or below.
        bottom=buf.add([p-Z*.076 for p in points])
        for j in range(rows):
            for i in range(cols):
                k=j*(cols+1)+i
                corners=(k,k+cols+1,k+cols+2,k+1)
                buf.face([bottom+v for v in corners],'loam',True,[uv[v] for v in corners])
        for line in (list(range(cols+1)),[(cols+1)*i+cols for i in range(rows+1)],
                     [rows*(cols+1)+i for i in range(cols,-1,-1)],
                     [(cols+1)*i for i in range(rows,-1,-1)]):
            for i,j in zip(line,line[1:]):
                buf.face([start+j,start+i,bottom+i,bottom+j],'canvas' if layer%2 else 'storm',True)
        for path in (front,back):
            for a,c in zip(path[::2],path[2::2]):
                b.shaft(a,c,.021,'storm' if layer!=2 else 'canvas',6)
        seams.append((front,back,left,right))
        if layer==3: top_grid=points
        for path in (left,right):
            for a,c in zip(path,path[1:]):
                b.shaft(a-Z*.013,c-Z*.013,.019,'canvas' if layer%2 else 'storm',6)
    for i in (9,32):
        x=seams[-1][0][i].x
        entry=V((x,1.05,1.498))
        end=V((x,-1.394,1.29))
        belt=[entry,entry+Z*.213]
        for front,*_ in seams:
            belt.append(front[i]+Z*.047+Y*.044)
        belt.extend([top_grid[j*(cols+1)+i]+Z*.019 for j in range(rows-1,-1,-1)])
        belt.extend([seams[-1][1][i]+Z*.053-Y*.059,end+Z*.297,end])
        for a,c in zip(belt,belt[1:]):
            n=(c-a).normalized().cross(X).normalized()
            b.beam(a,c,.093,.023,'canvas',.002,n)
            b.shaft(a+n*.012,c+n*.012,.005,'storm',6)
        for point in (belt[1],belt[-2]):
            b.box(point,(.141,.096,.13),'sand',.019,.005)
            b.box(point,(.087,.127,.079),'steel',.009,.003)
    # Laid-over lock bars and sewn hem pads around the exposed side.
    for left in (True,False):
        idx=2 if left else 3
        s=-1 if left else 1
        for j in (3,9):
            path=[m[idx][j]+X*s*.027 for m in seams]
            first=path[0]+X*s*.103-Z*.16
            path=[first,*path,path[-1]-X*s*.075+Z*.021]
            for u,v in zip(path,path[1:]):
                b.beam(u,v,.082,.022,'canvas',.003,X)
            b.box(first,(.129,.092,.108),'granite',.021,.005)
            b.bolt(first+X*s*.066,X*s,.023,'steel',True)
    # The receiver support remains under the folded canopy.
    b.box((.0,-.56,1.595),(2.191,1.478,.152),'loam',.127,.015)
    hull((-.081,-.298,1.778),(2.32,1.973,.401))
    return b

def tail(b):
    p=V((0,-1.371,1.041))
    b.box(p,(1.259,.603,.216),'granite',.064,.013,INSIDE)
    b.box(p-Y*.112,(1.091,.492,.059),'worn',.031,.005,INSIDE)
    b.tag('C08',p-Y*.144+Z*.027,.352,.169,INSIDE)
    b.tag('C08sub',p-Y*.144-Z*.115,.413,.044,INSIDE)
    for s in SIDES:
        q=p+X*s*.438
        b.box(q-Y*.16,(.164,.461,.103),'bluesteel',.032,.004,INSIDE)
        for j in range(4):
            b.box(q-Y*.215+Z*(j-1.5)*.086,(.12,.04,.041),'steel',.01,.003,INSIDE)
        q=p+X*s*.748-Y*.071-Z*.198
        b.turn(q,-Y,[(0,.12,'granite'),(.097,.127,'steel'),(.131,.121,'sand'),
            (.194,.113,'indigo'),(.205,.098,'night')],'armor',14)
        b.pipe([q-Y*.186,q-Y*.219+Z*.03,q-X*s*.319-Y*.193-Z*.19,p-Z*.417-Y*.041],.036,'indigo',.094)
    u=p-Z*.464
    b.box(u,(.916,.308,.182),'loam',.024,.007)
    for s in SIDES:
        a=u+X*.337*s-Y*.135
        b.box(a,(.139,.159,.132),'silt',.032,.005)
        annulus(b,a-Y*.095,X,.108,.031,.065,'sand',16)

def front(b):
    recorder('crawler',FRONT_BAY)
    base=V((.099,1.039,1.554))
    b.box(base,(1.619,.42,.338),'granite',.067,.013)
    b.box(base+Y*.212,(1.427,.289,.159),'bluesteel',.031,.009,FRONT)
    b.tag('PLOVERw',base+Y*.293+Z*.043,.827,.136,FRONT)
    b.tag('survey',base+Y*.293-Z*.073,.617,.043,FRONT)
    b.tag('wingw',base+Y*.293+X*.547,.19,.191,FRONT)
    ringposts(b,base+Y*.293,FRONT,1.333,.178,.015,True)
    for j in range(3):
        b.box(base+Y*.296-X*.549+Z*(j-1)*.058,(.169,.021,.023),
               'sand' if j else 'silt',.008,.003,FRONT)
    for s in SIDES:
        p=FRONT_BAY+X*.536*s-Y*.198
        u=FRONT_BAY+X*.676*s-Y*.301
        b.box(u,(.344,.287,.555),'armor',.039,.009)
        b.box(u+Y*.151,(.299,.132,.442),'worn',.027,.005)
        for j in range(4):
            b.box(u+Y*.212+Z*(j-1.5)*.083,(.246,.054,.043),'ink',.011,.004)
        b.box(p+Y*.039-Z*.217,(.193,.14,.067),'steel',.016,.004)
        b.shaft(p-Z*.307,p+Z*.313,.069,'steel',12)
        b.shaft(p-Z*.158,p+Z*.091,.077,'sand',12)
        b.pipe([p-Z*.188,p-Y*.149-Z*.373,p-Y*.623-Z*.429,
            p-Y*.808-Z*.129],.046,'seal',.077)
    p=base+X*.661+Y*.089+Z*.129
    b.box(p,(.218,.215,.192),'titanium',.017,.007)
    beacon(p+V((.126,.091,.631)),p,b,.096)
    sensor=Module('Prism')
    q=V((-.89,1.16,1.229))
    sensor.box(q,(.299,.393,.467),'silt',.041,.008)
    sensor.turn(q,Z,[(.099,.157,'ink'),(.23,.169,'titanium'),(.265,.163,'sand'),(.296,.139,'seal'),
        (.387,.127,'granite'),(.563,.114,'steel'),(.616,.124,'titanium')],'steel',16)
    head=q+Z*.724
    sensor.box(head,(.472,.492,.369),'worn',.063,.012)
    sensor.box(head+Y*.241,(.415,.281,.15),'granite',.032,.007,FRONT)
    sensor.box(head+Z*.191+Y*.083,(.533,.684,.041),'silt',.043,.007)
    sensor.box(head-Z*.187,(.479,.583,.039),'sand',.031,.006)
    for s in SIDES:
        lens=head+X*s*.104+Y*.273
        sensor.turn(lens,Y,[(0,.096,'seal'),(.057,.093,'steel'),(.077,.086,'indigo'),
           (.113,.087,'night'),(.117,.069,'optic'),(.1,.055,'glass'),(.114,.032,'optic')],'optic',18)
        sensor.turn(head,X*s,[(.221,.118,'granite'),(.259,.117,'alloy'),(.296,.094,'black'),(.311,.069,'sand')],'steel',12)
        sensor.bolt(head+X*s*.312,X*s,.029,'seal',True)
    sensor.tag('port',head+Y*.319-Z*.109,.236,.041,FRONT)
    sensor.pipe([head-Y*.173,head-Y*.387+X*.019,q-Y*.32+Z*.504,q-Y*.19+Z*.231],.028,'black',.129)
    # Broken optical fork angles into the ground ahead of the left wheel.
    joint=q+Y*.113-Z*.114
    tip=V((-.893,1.737,.349))
    sensor.shaft(joint-X*.151,joint+X*.113,.149,'ink',14)
    for s in SIDES:
        a=joint+X*s*.083
        c=tip+X*s*.093
        rail(sensor,a,c,.048,'silt','sand')
        hinge(sensor,c,X*s,.068)
        sensor.bolt(a+X*s*.083,X*s,.033,'alloy',True)
    sensor.box(tip+Z*.158,(.307,.241,.243),'bluesteel',.033,.006)
    sensor.box(tip-Y*.023,(.361,.294,.207),'silt',.049,.009)
    sensor.box(tip+Y*.122,(.322,.173,.089),'ink',.033,.006,FRONT)
    sensor.tag('filter',tip+Y*.169,.207,.044,FRONT)

    sensor.box(tip+Z*.166+Y*.119,(.25,.087,.04),'granite',.008,.003,FRONT)
    sensor.tag('laser',tip+Y*.141+Z*.166,.224,.044,FRONT)
    sensor.turn(tip,-Z,[(.087,.091,'sand'),(.119,.093,'steel'),(.123,.077,'seal'),
       (.191,.073,'steel'),(.228,.078,'loam'),(.253,.072,'night')],'alloy',14)
    for s in SIDES:
        sensor.bolt(tip+Y*.125+X*s*.159,Y,.016,'steel',True)
        sensor.shaft(tip+X*.152*s+Z*.159,tip+X*.181*s+Z*.159,.068,'granite',12)
        sensor.bolt(tip+X*.181*s+Z*.159,X*s,.029,'alloy',True)
    sensor.pipe([joint,tip+V((.177,-.191,.193)),tip+V((.182,-.161,.079)),tip],.021,'black',.119)
    rod(tip,head,.165)
    fix('Survey',sensor,head+Y*.384,Y,'prism_spectra')
    u=V((.071,1.149,.512))
    b.box(u,(1.658,.314,.129),'loam',.049,.011)
    for s in SIDES:
        b.box(u+X*s*.632+Y*.116,(.276,.153,.129),'silt',.024,.006)
        b.tag('no_step',u+X*s*.632+Y*.195,.219,.041,FRONT)
    return b

def build():
    drive_train()
    b=tub()
    cover()
    tail(b)
    front(b)

def proxy():
    b=Module('Profile')
    b.box((0,-.122,1.036),(1.936,2.573,1.071),'bluesteel',.087)
    b.box((0,-.102,1.285),(2.875,2.219,.433),'silt',.142)
    b.box((.099,1.182,1.561),(1.483,.302,.271),'bluesteel',.044)
    b.box((.099,1.329,1.589),(.753,.024,.091),'worn')
    for j in range(4):
        b.box((-.061*j,-.189-.112*j,1.651+.116*j),
            (2.34-.061*j,2.28-.211*j,.139),'storm' if j%2 else 'loam',.082)
    for s in SIDES:
        c=V((s*WIDTH,OFFSET,0))
        b.box(c+Z*.449,(.527,2.682,.898),'loam')
        b.box(c+Z*1.071,(.55,2.86,.144),'silt',.066)
        b.box(c+Z*1.33+X*.223*s,(.046,.591,.37),'sand')
        for t in SIDES:
            q=c+Y*t*AXLE+Z*H
            b.shaft(q-X*.259,q+X*.259,.456,'storm',12)
            b.shaft(q+X*.261*s,q+X*.301*s,.285,'steel',10)
            b.shaft(q+X*.294*s,q+X*.331*s,.144,'indigo',8)
            b.box(c+Y*t*1.414+Z*1.218,(.479,.23,.267),'indigo',.038)
        for j in range(4):
            p=c+Z*.328+Y*(j-1.5)*.42
            b.shaft(p+X*.25*s,p+X*.285*s,.174,'silt',8)
        b.box(c+Z*.693+X*.269*s,(.053,1.372,.174),'ink')
    for x in (-.784,.561):
        b.box((x,-.416,2.065),(.096,1.809,.043),'canvas')
        b.beam((x,.464,2.062),(x,.991,1.594),.091,.047,'canvas',0,X)
    arm=V((-.889,1.211,1.301))
    b.box(arm,(.27,.295,.479),'silt')
    b.shaft(arm,arm+Z*.755,.133,'granite',8)
    b.box(arm+Z*.663,(.494,.517,.391),'worn',.041)
    b.box(arm+Z*.661+Y*.273,(.445,.102,.298),'indigo')
    tip=V((-.893,1.737,.349))
    b.shaft(tip,arm,.096,'silt',8)
    b.box(tip,(.337,.341,.381),'granite',.044)
    return proxy_bay(b)
