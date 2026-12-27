"""Recoverable survey modules on reused DropCase shells. Units are metres."""
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'lander'))
from tooling import Batch, mat, frame, X, Y, Z, FRONT, INSIDE, PLAN, side, V, groups, materials
from math import sin, cos, tau

BOTH = (-1,1)
O = V((0.,0.,0.))


def setup():
    groups.clear()
    materials.clear()
    mat('ceramic','e9e5d9',.22,.4)
    mat('copper','d48645',.69,.36)
    mat('dark','1c262d',.36,.52)
    mat('steel','95a8af',.66,.34)
    mat('warning','f56818',.17,.37)
    mat('glass','275276',.59,.19)
    mat('blue','a3eeff',.05,.17)
    mat('status','ffbb65',.13,.34)
    for key,strength in [('blue',1.03),('status',.76)]:
        node = materials[key][0].node_tree.nodes.get('Principled BSDF')
        node.inputs['Emission Color'].default_value = materials[key][0].diffuse_color
        node.inputs['Emission Strength'].default_value = strength


class Archive(Batch):
    def __init__(self,name,low):
        super().__init__(name)
        self.low=low

    def target(self,r=0):
        return super().target(0 if self.low else r)

    def turn(self,p,axis,profile,m,n=24,smooth=True,caps=True):
        return super().turn(p,axis,profile,m,max(6,n//2) if self.low else n,smooth,caps)

    def disc(self,p,axis,length,r,m,n=22):
        self.turn(p-axis*length*.5,axis,[(0,r),(length,r)],m,n)


def casing(a):
    # Protective bumper also buries the downhill side on rough ground.
    a.box((0,0,.003),(.54,.405,.137),'dark',.061,.009)
    a.box((0,0,.366),(.481,.32,.031),'dark',.036,.005)
    for s in BOTH:
        out = s*Y
        q = out*.223+Z*.197
        f = INSIDE if s<0 else FRONT
        a.box(q,(.243,.087,.032),'dark',.015,.003,f)
        for i in range(4):
            a.box(q+out*.019+X*(i-1.5)*.047,(.036,.033,.014),'blue' if i==0 else 'status',.006,0,f)
        a.pipe([(x,s*.167,z) for x,z in [(-.185,.355),(-.185,.42),(.185,.42),(.185,.355)]],.012,'copper',.038,10)
        for h in BOTH:
            a.box((h*.185,s*.167,.371),(.047,.057,.052),'dark',.012,.002)
            a.box((s*.264,h*.135,.201),(.045,.338,.034),'steel',.008,.003,side(s))
            a.box((s*.284,h*.135,.286),(.047,.127,.031),'dark',.013,.003,side(s))
            a.box((s*.298,h*.135,.29),(.031,.078,.023),'copper',.004,.002,side(s))
        a.box((s*.28,0,.199),(.155,.152,.026),'dark',.025,.003,side(s))
        a.box((s*.295,0,.207),(.127,.072,.012),'ceramic',.007,0,side(s))
        for i in range(7):
            a.box((s*.303,.012*(i-3),.21),(.004+.002*(i%3),.042,.003),'dark',0,0,side(s))
        if not a.low:
            for h in BOTH:a.bolt(q+out*.018+X*h*.11,out,.007,'steel')


def optical(low):
    a = Archive('Instrument',low)
    casing(a)
    origin = V((.081,0,.373))
    a.turn(origin,Z,[(0,.093),(.031,.096,'steel'),(.045,.078,'warning'),(.078,.074),
                     (.096,.048)],'dark',24)
    a.disc(origin+Z*.288,Z,.453,.027,'ceramic')
    a.disc(origin+Z*.498,Z,.167,.021,'steel')
    for i in range(4):
        collar = origin+Z*(.132+.095*i)
        a.disc(collar,Z,.027,.034,'dark',16)
        a.disc(collar+Z*.014,Z,.006,.035,'copper',16)
    a.shaft(origin-X*.182,origin+Z*.243,.014,'steel',14)
    a.pipe([(-.173,.076,.372),(-.173,.076,.457),(.031,.056,.508),(.038,.031,.856),
            (.062,.026,.988)],.008,'copper',.037,9)
    a.box((-.116,-.021,.409),(.15,.183,.076),'steel',.014,.004)
    for j in range(4):
        a.box((-.117,(j-2)*.032,.454),(.116,.018,.017),'dark',.003)
    head = origin+Z*.62
    a.turn(head,Z,[(-.125,.04),(-.119,.058,'warning'),(-.094,.067,'steel'),(-.073,.074)],'dark')
    a.box(head,(.319,.166,.153),'ceramic',.052,.009,INSIDE)
    a.box(head+Z*.083,(.334,.213,.028),'dark',.053,.004)
    a.box(head+Z*.1,(.286,.193,.013),'steel',.033,.002)
    a.box(head+Z*.109,(.214,.15,.012),'glass',.011)
    for i in range(5):
        a.box(head+X*(i-2)*.036+Z*.116,(.002,.15,.002),'copper')
    for s in BOTH:
        out = s*Y
        f = INSIDE if s<0 else FRONT
        p = head+out*.079
        a.box(p,(.294,.123,.034),'dark',.047,.004,f)
        # One shaded optical aperture and a smaller rangefinder on either face.
        lens=p-X*.067
        a.turn(lens,out,[(0,.06),(.034,.062,'copper'),(.048,.057,'steel'),(.059,.06),
                       (.084,.063),(.089,.058,'copper'),(.089,.052),(.06,.047,'glass'),
                       (.054,.035,'glass')],'dark',32)
        a.disc(lens+out*.057,out,.009,.028,'glass')
        a.disc(lens+out*.063,out,.006,.013,'blue')
        other = p+X*.049-Z*.004
        a.disc(other+out*.021,out,.019,.034,'steel')
        a.disc(other+out*.033,out,.009,.028,'glass')
        a.disc(other+out*.041,out,.011,.014,'blue')
        a.box(p+X*.106+out*.021,(.019,.065,.013),'status',.005,0,f)
        a.box(head+X*s*.151,(.121,.101,.036),'warning',.019,.003,side(s))
        a.disc(head+X*s*.176,X,.022,.034,'dark',16)
        if not low:
            for i in range(6):
                t=tau*i/6
                a.bolt(lens+out*.051+(X*cos(t)+Z*sin(t))*.053,out,.004,'steel')
    return a.finish()


def record(low):
    a = Archive('Record',low)
    casing(a)
    a.box((0,0,.403),(.388,.265,.064),'steel',.032,.004)
    a.box((0,0,.442),(.349,.222,.034),'dark',.021,.002)
    for i in range(5):
        p = V((-.129+.047*i,.0,.463))
        a.box(p,(.038,.182,.031),'copper',.008,.002)
        a.box(p+Z*.019,(.029,.129,.014),'ceramic',.003)
        a.box(p+Z*.023-Y*.053,(.031,.029,.012),'warning' if i%2 else 'dark',.003)
    for i in range(4):
        a.disc(V((.119,(i-1.5)*.044,.464)),Z,.022,.016,'blue' if i==0 else 'status',12)
    # Folded dust cover with insulated data bus and printed survey trace.
    o=Y*.117+Z*.464
    a.disc(o,X,.359,.023,'steel')
    for s in BOTH:a.disc(o+X*s*.139,X,.064,.031,'warning')
    cover=frame(X,Y*.369+Z*.93)
    u,v,n=cover
    p=o+v*.121
    a.box(p,(.368,.238,.031),'dark',.029,.005,cover)
    a.box(p+n*.017,(.327,.199,.021),'steel',.023,.002,cover)
    a.box(p+n*.029,(.301,.164,.013),'glass',.011,0,cover)
    a.box(p-n*.018,(.289,.124,.017),'warning',.018,.002,cover)
    for i in range(18):
        h=.016+.048*(.5+.5*sin(i*1.53))**2
        a.box(p+n*.039+u*(i-8.5)*.014-v*(.032-h*.5),(.009,h,.005),
              'status' if i in [3,8,13] else 'blue',0,0,cover)
    for s in BOTH:
        a.box(p+n*.04+v*s*.054,(.242,.005,.006),'steel',0,0,cover)
        a.box(p-n*.029+u*s*.088,(.026,.104,.009),'dark',0,0,cover)
    return a.finish()


def mount(low):
    # Mast foot and weatherproof pan-head shared by both survey plates.
    a=Archive('Mast',low)
    a.turn(O,Z,[(-.193,.133),(.031,.167,'steel'),(.063,.165,'warning'),
                (.077,.152),(.123,.141,'steel'),(.178,.085),(.223,.079)],'dark',22)
    a.disc(Z*.646,Z,.86,.04,'steel')
    for h in (.241,.448,.891,1.052):
        a.disc(Z*h,Z,.069,.055,'dark')
        a.disc(Z*(h+.012),Z,.027,.058,'warning')
    for i in range(3):
        d = X*cos(i*tau/3+.51)+Y*sin(i*tau/3+.51)
        q = d*.422
        a.shaft(q,Z*.835,.023,'steel',12)
        a.shaft(q,q.lerp(Z*.835,.4),.033,'ceramic',12)
        a.disc(q,Z,.253,.041,'dark',12)
        a.disc(q+Z*.056,Z,.038,.078,'copper',16)
        a.disc(q+Z*.114,Z,.031,.054,'warning',16)
        a.shaft(q.lerp(Z*.835,.278),Z*.282,.014,'steel',12)
    a.box((0,0,1.077),(.239,.166,.101),'dark',.031,.004)
    a.disc(Z*1.076,X,.308,.055,'warning')
    for s in BOTH:
        a.disc(Z*1.076+X*s*.148,X,.03,.044,'steel',16)
        a.bolt(Z*1.076+X*s*.165,X*s,.021,'dark')
    return a.finish()
