"""Sundial. Paired split wings open from a steep-pitch transport spine."""
from fieldkit import *
ANGLE=radians(17)
ORIGIN=V((0,-.325,3.118))

def pedestal():
    b=Module('SolarAnchor')
    for sx in (-1,1):
        for sy in (-1,1):
            p=V((2.194*sx,1.402*sy,0))
            cleat(b,p.x,p.y,.274,.312,'orange')
            q=V((.574*sx,.443*sy,.516))
            b.beam(p+Z*.325,q,.213,.185,'armor',.017)
            b.beam(p+Z*.431+X*-.155*sx,q+Z*.104,.127,.084,'ivory',.013)
            strut(b,p+Z*.332,V((.641*sx,.083*sy,.876)),.079)
            b.pipe([p+Z*.361-X*sx*.173,p+Z*.467-X*sx*.283,q+Z*.205,q+Z*.341],.023,'ink',.112)
            b.shaft(p+Z*.255-Y*.142,p+Z*.255+Y*.142,.093,'titanium',12)
            b.bolt(p+Z*.255+Y*sy*.151,Y*sy,.052,'alloy',True)
    b.box((0,0,.466),(1.995,1.613,.471),'ink',.249,.043)
    b.box((0,0,.742),(1.777,1.442,.157),'mist',.17,.026)
    b.box((0,.007,.48),(2.017,1.631,.072),'orange',.252,.015)
    # Counterweight and local conversion electronics, behind the panel.
    b.box((0,-1.042,.784),(1.467,1.203,.815),'armor',.186,.032)
    b.box((0,-1.084,1.215),(1.507,1.258,.134),'ivory',.159,.024)
    vent(b,(0,-1.642,.789),INSIDE,.996,.484,7)
    for s in (-1,1):
        b.box((s*.706,-1.052,.824),(.119,.984,.637),'ink',.056,.012)
        b.box((s*.769,-1.053,.81),(.752,.446,.061),'copper',.075,.012,side(s))
        for t in (-1,1):
            b.box((s*.804,-1.056+t*.26,.817),(.047,.037,.543),'alloy',.009,.003)
            b.bolt((s*.835,-1.056+t*.26,.981),X*s,.022,'ink')
        b.pipe([(s*.426,-1.166,1.224),(s*.426,-1.166,1.373),(s*.307,-.496,1.472),(s*.334,-.354,1.943)],.042,'orange' if s<0 else 'black',.155)
        q=V((s*.234,-.642,2.962))
        b.beam((s*.517,-.469,.71),q,.209,.239,'armor',.022)
        strut(b,(s*.411,-1.414,1.246),q,.097)
    # Servo housing and cooling fins.
    b.turn((0,-.37,.647),Z,[(0,.572),(.212,.568,'titanium'),(.265,.594,'ink'),(.344,.596,'orange'),
        (.386,.572,'armor'),(.511,.536,'alloy'),(.601,.432,'ink'),(1.007,.338,'ink')],'armor',16,False)
    b.prism((0,1.109,.927),arch(1.619,.854,.171,.111),.809,'ivory',FRONT,.029)
    b.box((0,1.528,.932),(1.476,.688,.096),'ink',.083,.013,FRONT)
    b.box((0,1.605,.949),(.592,.487,.085),'mist',.044,.011,FRONT)
    b.tag('solarb',(0,1.653,1.049),.49,.083,FRONT)
    b.tag('solarbsub',(0,1.653,.955),.384,.047,FRONT)
    b.tag('danger',(0,1.653,.811),.471,.091,FRONT)
    for s in (-1,1):
        b.box((s*.664,1.621,.742),(.063,.103,.068),'alloy',.01,.004,FRONT)
        b.bolt((s*.664,1.66,.742),Y,.029,'ink',True)
        b.box((s*.566,1.261,1.338),(.182,.558,.146),'armor',.076,.014)
        b.bolt((s*.564,1.13,1.415),Z,.034,'titanium',True)
    couple('PowerPort',(-.538,1.806,1.05),FRONT,'power')
    couple('DataPort',(.538,1.806,1.05),FRONT,'data')
    telltale('StatusLamp',(0,1.502,1.284),FRONT,.359)
    b.box((0,-.621,3.042),(.583,.538,.683),'ink',.067,.017)
    b.shaft(ORIGIN-X*.354,ORIGIN+X*.354,.312,'armor',22)
    for s in (-1,1):
        b.turn(ORIGIN+X*.278*s,X*s,[(0,.282),(.078,.262,'orange'),(.124,.221,'seal'),(.137,.169,'alloy'),(.159,.096,'titanium')],'ink',20)
        b.bolt(ORIGIN+X*s*.442,X*s,.081,'ink',True)

def panel(pivot,s,k):
    name='Left' if s<0 else 'Right'
    y=ORIGIN.y
    z=ORIGIN.z
    hinge=V((s*(.539 if k==0 else 1.739),y+(.247 if k==0 else .177),z))
    center=V((s*(1.147 if k==0 else 2.348),y,z))
    m=Module(('Inner' if k==0 else 'Outer')+name,hinge,pivot,
          motion={'axis':'Y','stowed_deg':(90 if k==0 else 180)*s,'deployed_deg':0})
    if k: m.scale=V((.881,1.,1.))  # Fold inboard of the upper hinge bosses.
    m.box(center,(1.161,2.697,.122),'armor',.076,.014,FRONT)
    m.box(center+Y*.061,(1.116,2.639,.031),'black',.052,.007,FRONT)
    # The cell pattern is continuous across each panel. Physical edge lugs,
    # busbars and intermodule gaps catch light at a grazing solar angle.
    m.tag('silicon',center+Y*.078,1.042,2.49,FRONT)
    m.target().colors[-1]='wafer'
    for d in (-1,1):
        x0=center.x+d*.56
        m.box((x0,y+.066,z),(.048,2.501,.071),'alloy',.012,.009,FRONT)
        m.box((center.x,y+.063,z+d*1.293),(1.017,.09,.062),'mist',.026,.007,FRONT)
        m.box((center.x,y+.081,z+d*1.242),(1.044,.011,.009),'brass',.003)
        m.box((center.x,y-.083,z+d*1.197),(1.103,.096,.099),'ivory',.03,.011,INSIDE)
        for st in (-1,1):
            m.box((center.x+.49*st,y+.079,z+d*1.287),(.086,.082,.05),'orange',.012,.005,FRONT)
            m.bolt((center.x+.49*st,y+.111,z+d*1.287),Y,.014,'titanium')
        for i in range(6):
            m.bolt((x0,y+.104,z+(i-2.5)*.466),Y,.013,'ink')
        for t in (-1,1):
            a=center+X*.48*d-Z*.006+Y*(-.099)
            end=center-X*.464*d+Z*t*1.104-Y*.101
            m.beam(a,end,.039,.041,'titanium',.004,Y)
    for j in range(4):
        p=center+Z*(j-1.5)*.584-Y*.062
        m.box(p,(1.048,.541,.048),'ink',.043,.009,INSIDE)
        m.box(p-Y*.023,(.962,.441,.037),'mist' if j==1 else 'armor',.031,.008,INSIDE)
        m.box(p-Y*.066,(1.094,.046,.054),'alloy',.009,.004,INSIDE)
    for d in (-1,1):
        q=hinge+Z*d*1.035
        m.turn(q,Z,[(-.167,.042),(-.148,.064,'orange'),(-.104,.063,'alloy'),(.113,.059,'seal'),
            (.135,.062,'alloy'),(.169,.041,'alloy')],'titanium',14)
        m.box(q+X*s*.091-Y*(.102 if k==0 else .061),(.194,.236 if k==0 else .147,.19),'ink',.017,.009)
    for dz in (-.363,.363):
        q=hinge+Z*dz
        m.shaft(q-Z*.063,q+Z*.063,.044,'alloy',14)
        m.box(q+X*.071*s-Y*(.102 if k==0 else .067),(.158,.225 if k==0 else .151,.091),'titanium',.018,.005)
    if k==1:
        m.box(center+X*s*.568,(.098,2.698,.166),'ivory',.04,.011,FRONT)
        for d in (-1,1):
            m.box(center+X*s*.569+Z*d*1.209,(.122,.257,.183),'orange',.031,.009,FRONT)
            m.bolt(center+X*s*.569+Z*d*1.209+Y*.096,Y,.024,'alloy',True)
        m.tag('solarbsub',center+Z*(-1.292)+Y*.098,.572,.049,FRONT)
    else:
        # The cable basket and junction are confined to the rear skin.
        m.box(center-Y*.169,(.464,.369,.106),'ivory',.037,.011,INSIDE)
        m.tag('pv',center-Y*.224,.284,.071,INSIDE)
        for d in (-1,1):
            m.pipe([center+X*(.178*d)-Y*.188,center+X*(.37*d)-Y*.179,center+X*(.401*d)-Y*.152-Z*.483,
                    center+X*(.407*d)-Y*.101-Z*.497],.016,'orange' if d>0 else 'black')
    return m

def build():
    pedestal()
    p=Module('SolarPitch',ORIGIN,rest=(ANGLE,0,0),motion={'axis':'X','stowed_deg':0,'deployed_deg':17})
    p.box(ORIGIN,(.377,2.743,.349),'ink',.074,.017,FRONT)
    p.box(ORIGIN+Y*.184,(.315,2.581,.137),'ivory',.061,.016,FRONT)
    p.box(ORIGIN+Y*.258,(.251,1.621,.072),'armor',.04,.009,FRONT)
    for j in range(10):
        p.box(ORIGIN+Y*.304+Z*(.269+.044*j),(.172,.022,.032),'seal',.009,.004,FRONT)
    p.tag('solarwid',ORIGIN+Y*.299-Z*.526,.183,.141,FRONT)
    p.tag('wingb',ORIGIN+Y*.258-Z*.982,.221,.159,FRONT)
    for s in (-1,1):
        for h in (-1,1):
            q=ORIGIN+X*s*.327+Z*h*1.041
            p.box(q,(.333,.204,.388),'armor',.041,.013)
            p.box(q+Y*.166,(.25,.162,.284),'ink',.027,.009)
            p.shaft(q+Y*.191,q+X*.217*s+Y*.244,.046,'titanium',12)
        one=panel(p,s,0)
        panel(one,s,1)
    return [6,4]
