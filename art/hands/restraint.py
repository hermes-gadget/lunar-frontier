"""The seated engineer's short torso, pressure knees and four-point restraints."""
from handkit import *
from pilot_grip import SEATED

# Work in pilot eye space. This layer follows the chest of the seated rig.
# The shallow forward profile keeps the yoke, centre screen and mirror visible.
def eye(x,y,z):
    return V((x,y,z))+EYE-SEATED


def strip(b,path,width,ref,normal,web='Slate'):
    guide=loft(b,[(p,width,.0039,web,.31) for p in path],web,12,ref=ref)
    for index in (1,7):
        cord(b,[r[index] for r in guide],.0017,'RoleCloth',5)
    for k in (-1,1):
        stitches(b,[p+ref*(.67*width*k)+n*.004 for p,n in zip(path,normal)],'Dyneema',.00079,.012)


def shoulders(b):
    waist=[(-.769,-.093,.131,.073,'Tape'),(-.721,-.092,.166,.111,'Slate'),
         (-.681,-.087,.177,.127,'Tape'),(-.644,-.081,.183,.125,'Canvas'),
         (-.596,-.077,.165,.118,'Cloud'),(-.568,-.07,.159,.116,'Tape'),
         (-.541,-.064,.158,.114,'Cloud'),(-.512,-.084,.169,.125,'Canvas'),
         (-.463,-.091,.181,.123,'Cloud'),(-.384,-.099,.199,.122,'Cloud'),
         (-.337,-.105,.217,.125,'Tape'),(-.299,-.11,.211,.122,'Canvas'),
         (-.263,-.114,.182,.107,'Slate'),(-.237,-.131,.142,.1,'Rubber')]
    def fold(i,a,p,c,v,n):
        k=.0043*sin(a*7.8+i*1.69)*max(0.,1.-abs(i-6)*.22)
        return p+v.normalized()*k
    body=loft(b,[(eye(0,y,z),rx,ry,m,.792) for z,y,rx,ry,m in waist],'Canvas',36,ref=X,warp=fold)
    for i in (3,6,10,12): seam_loop(b,body,i,.0022,'Tape')
    for s in SIDES:
        # Rounded pressure mantle bridges sleeve, shoulder and neck seal.
        p=eye(s*.16,-.008,-.332)
        oval(b,p,.109,.109,.091,'Canvas',PLAN,18,11,.792)
        oval(b,p+Z*.026,.098,.106,.079,'Cloud',PLAN,18,9,.792)
        sling=[(-.286,-.258,.147),(-.232,-.238,.148),(-.197,-.231,.143),(-.118,-.219,.147),
             (-.061,-.225,.15),(-.013,-.219,.155),(.029,-.224,.152),
             (.068,-.251,.147),(.087,-.29,.144),(.105,-.348,.142),
             (.096,-.385,.151),(.062,-.423,.13),(.037,-.487,.102),
             (.055,-.541,.087),(.092,-.576,.058),(.135,-.583,.03)]
        path=[eye(s*x-.024*max(0.,min(1.,(-.123-y)/.145)),y,z) for y,z,x in sling]
        normals=[]
        for i in range(len(path)):
            delta=path[min(len(path)-1,i+1)]-path[max(0,i-1)]
            normals.append(X.cross(delta).normalized())
        strip(b,path,.031,X,normals)
        # Broad ladder lock, stitched orange adjuster tail and guide.
        p=eye(s*.149,.075,-.264)
        f=frame(X,Y*.57-Z*.82)
        b.box(p,(.078,.051,.015),'Guard',.007,.002,f)
        b.box(p+f[2]*.0076,(.062,.038,.010),'Gasket',.005,.001,f)
        b.box(p+f[2]*.012,(.053,.027,.005),'RoleCloth',.003,.0008,f)
        b.shaft(p-X*.034+f[2]*.017,p+X*.034+f[2]*.017,.0054,'Metal',10)
        for j in (-1,1):
            b.bolt(p+X*(j*.032)+f[2]*.008+f[1]*.015,f[2],.0031,'Nickel')
        p=eye(s*.107,.048,-.465)
        f=frame(X+Y*.062*s,Y*.034-Z)
        b.box(p,(.072,.042,.009),'Oxide',.004,.001,f)
        b.box(p+f[2]*.005,(.054,.034,.005),'Guard',.004,.001,f)
        # Thread the upper harness through the existing titanium guide.
        # Both guides are 24 mm left of the pilot-eye datum in the S6.
        p=eye(-.024+s*.147,-.251,-.244)
        b.box(p,(.077,.047,.009),'Oxide',.006,.0017,FRONT)
        b.box(p+Y*.007,(.054,.036,.009),'Guard',.005,.001,FRONT)
        b.shaft(p-X*.034+Z*.009,p+X*.034+Z*.009,.006,'Metal',10)
        for j in (-1,1):
            b.bolt(p+X*(.032*j)+Y*.012, Y,.0035,'Nickel')
    neck(b)


def neck(b):
    # The recessed rear collar is covered by a supple, quilted gaiter.
    # An extreme over-shoulder glance sees the inner folds of the suit.
    # Keep the supporting outer ring below the visible fabric.
    p=eye(0.,-.137,-.266)
    b.turn(p,Z,[(-.026,.108,'Grip'),(-.023,.144,'Gasket'),(-.015,.147,'Guard'),
           (-.002,.146,'RolePaint'),(.002,.143,'Metal'),(.003,.111,'Tape')],'Gasket',42,caps=False)
    data=[
        (-.321,-.245,.062,.014,'Slate'),(-.292,-.241,.088,.028,'Canvas'),
        (-.267,-.237,.103,.031,'Canvas'),(-.249,-.237,.113,.034,'Tape'),
        (-.24,-.234,.113,.036,'Slate'),(-.221,-.233,.113,.041,'Slate'),
        (-.206,-.233,.118,.037,'Grip'),(-.198,-.231,.123,.043,'Slate'),
        (-.173,-.229,.132,.047,'Slate'),(-.146,-.227,.135,.046,'Slate'),
        (-.117,-.229,.133,.045,'Slate'),(-.104,-.227,.124,.04,'Grip'),
        (-.096,-.231,.13,.048,'Slate'),(-.084,-.232,.131,.046,'Tape'),
        (-.07,-.235,.127,.042,'Slate'),(-.055,-.24,.122,.037,'Slate'),
        (-.041,-.242,.112,.024,'Canvas'),(-.021,-.249,.096,.015,'Tape'),
        (-.011,-.254,.073,.008,'Grip')]
    rows=[(eye(-.023*easing(y,-.081,-.277),y,z),w,h,mat_) for y,z,w,h,mat_ in data]
    def pad(i,a,q,c,s,n):
        m=max(0.,-sin(a))
        return q+Z*m*(.0021*sin(2*i+cos(a)*4)+.0013*cos(12*a+i*.6))
    quilt=loft(b,rows,'Slate',36,ref=X,axis=Y,shape=.90,warp=pad)
    for index in [3,14,16]:
        seam_loop(b,quilt,index,.00167,'Tape')
    # Runs of covered double stitching across the facing.
    for j in (22,32):
        for i in (j-1,j):
            seam=[r[i] for r in quilt[2:16]]
            cord(b,seam,.00131,'Slate',5)
            stitches(b,[p+Z*.0013 for p in seam],'Canvas',.00083,.009)


def chest(b):
    p=eye(0,.019,-.391)
    f=frame(X,Y*.24-Z)
    n=f[2]
    b.box(p,(.187,.186,.049),'Grip',.024,.004,f)
    b.box(p+n*.024,(.178,.176,.017),'Canvas',.019,.003,f)
    b.box(p+n*.033,(.166,.167,.013),'Guard',.015,.003,f)
    b.box(p+n*.041,(.139,.149,.009),'Shell',.012,.0015,f)
    # A recessed band of the instrument cluster faces the seated eye.
    q=p+Z*.094
    b.box(q,(.137,.058,.013),'Guard',.008,.0016)
    b.box(q+Z*.006,(.117,.044,.008),'Slate',.006,.0012)
    b.tag('mark8',q+Z*.0105+Y*.006,.069,.015,PLAN)
    for i in range(-3,4):
        b.box(q+Z*.012-Y*.01+X*i*.011,(.008,.005,.003),'Pilot' if i<1 else 'Charcoal',.0004,.0002)
    p+=n*.047
    # Pressure status window and paired oxygen line quick connects.
    q=p-f[1]*.047
    b.box(q,(.109,.038,.016),'Gasket',.007,.001,f)
    b.tag('mark8',q+n*.0084+f[1]*.005,.067,.016,f)
    for k in range(4):
        q=p+X*.018*(k-1.5)-f[1]*.059
        b.box(q+n*.009,(.013,.003,.002),'Pilot' if k<3 else 'Tape',.0006,.0003,f)
    for s in SIDES:
        q=p+X*s*.032
        b.turn(q,n,[(-.004,.028,'Tape'),(.007,.028,'Guard'),(.008,.023,'Oxide'),
              (.018,.022,'Metal'),(.021,.021,'Gasket'),(.02,.015,'Well')],'Guard',20)
        b.box(q+n*.022,(.033,.009,.006),'RolePaint' if s<0 else 'Canvas',.003,.001,f)
    for j in range(3):
        b.box(p+f[1]*(.037+.009*j),(.105,.005,.005),'Oxide',.001,.0006,f)


def leg(b,s):
    # A seated knee is inboard of the arm and behind the handwheel. Build
    # the concealed boot return too so oblique looks never expose a cutoff.
    foot=-.021+s*.081
    def fold(i,a,p,centre,spoke,axis):
        return p+spoke.normalized()*(.0029*sin(a*4.+i*1.22)+.00165*sin(a*7.85+i*.833))
    thigh=[]
    for y,z,r,h,mat_ in [(-.179,-.675,.082,.078,'Slate'),(-.102,-.661,.094,.093,'Canvas'),
            (.032,-.653,.093,.086,'Cloud'),(.071,-.66,.095,.083,'Cloud'),
            (.101,-.66,.091,.079,'Canvas'),(.146,-.663,.088,.082,'Cloud'),
            (.171,-.666,.089,.076,'Canvas'),(.226,-.671,.086,.082,'Cloud'),
            (.254,-.675,.085,.076,'Tape'),(.267,-.679,.086,.075,'Canvas'),
            (.276,-.69,.084,.071,'Grip'),(.296,-.706,.076,.066,'Tape'),
            (.301,-.736,.069,.062,'Slate')]:
        thigh.append((eye(foot,y,z-.029),r*.857,h*.86,mat_,.775))
    shell=loft(b,thigh,'Canvas',24,ref=X,warp=fold)
    for i in (4,8,10):
        seam_loop(b,shell,i,.00196,'Tape')
    # Split flexible knee shield with recessed runners and a fabric backing.
    f=frame(X,Y*.805-Z*.593)
    p=eye(foot,.251,-.682)
    n=f[2]
    oval(b,p,.074,.09,.028,'Tape',f,20,10,.715)
    oval(b,p+n*.012,.067,.084,.023,'Guard',f,20,11,.69)
    oval(b,p+n*.025,.058,.076,.019,'Ceramic',f,20,10,.67)
    for k in (-1,1):
        for j in (-1,1):
            q=p+X*k*.052+f[1]*j*.052+n*.031
            b.bolt(q,n,.0046,'Oxide',True)
    for j in range(3):
        q=p+f[1]*(.024*(j-1))+n*.044
        b.box(q,(.084,.008,.005),'Tape',.002,.0008,f)
    shin=[]
    for y,z,r,mat_ in [(.278,-.693,.061,'Slate'),(.288,-.729,.062,'Tape'),
              (.29,-.775,.062,'Canvas'),(.293,-.832,.062,'Cloud'),
              (.282,-.881,.06,'Tape'),(.283,-.92,.053,'Grip')]:
        shin.append((eye(foot,y,z),r,r,mat_))
    loft(b,shin,'Canvas',20,ref=X,warp=fold)
    p=eye(foot,.298,-.932)
    oval(b,p,.064,.078,.061,'Guard',PLAN,16,8,.65)
    b.box(p-Z*.048,(.121,.147,.022),'Rubber',.023,.003)


def lap(b):
    for s in SIDES:
        pts=[eye(-.021+s*x,y,z) for x,y,z in [(.176,-.024,-.69),(.163,.03,-.65),
              (.141,.081,-.61),(.113,.113,-.601),(.089,.136,-.596),
              (.054,.152,-.589),(.026,.156,-.591)]]
        strip(b,pts,.029,Y,[Z for _ in pts],'Grip')
        b.box(pts[4]+Z*.005,(.041,.073,.011),'Guard',.006,.0018)
        b.box(pts[4]+Z*.011,(.027,.054,.007),'Canvas',.003,.0011)
    p=eye(-.021,.156,-.584)
    b.turn(p,Z,[(-.034,.051,'Rubber'),(-.022,.066,'Guard'),(.009,.068,'Slate'),
           (.019,.058,'Metal'),(.024,.053,'Well'),(.026,.043,'RolePaint'),
           (.033,.039,'Copper')],'Guard',32)
    b.box(p+Z*.034,(.055,.018,.006),'Guard',.004,.001)
    for s in SIDES: b.bolt(p+Z*.022+X*s*.054,Z,.0035,'Nickel')


def build():
    b=Piece('SeatHarness','Chest')
    shoulders(b)
    for s in SIDES: leg(b,s)
    lap(b)
    chest(b)
