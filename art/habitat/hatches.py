"""Paired sample-return hatches, dog clutches, pressure interlocks and markings."""
from math import pi, sin, cos, tau
from fabricate import Basis, X, Y, Z, V, part, wall, rod, hose


def crest(f,x,y,z,size,m='ink'):
    """The three sun-facing wedges pressed into the hull and equipment."""
    for i in range(3):
        sx=x + (i-1)*size*.285
        sy=y-size*.36
        width=.20*size
        h=(.38+.17*i)*size
        f.ink(((sx-width/2,sy),(sx+width/2,sy),
               (sx+width/2,sy+h),(sx-width/2,sy+h-width*.72)), z,m)


def pipe_union(f,x,y,z,r=.08,cap='rubber'):
    f.disc((x,y,z+.004),r*1.38,.026,'iron',20)
    f.rim((x,y,z+.018),r*1.2,r*.9,.03,'bright',24)
    f.disc((x,y,z+.022),r*.88,.033,cap,12)
    f.rim((x,y,z+.036),r*.67,r*.58,.012,'brass',16)
    for j in [-1,1]:
        f.plate((x+j*r*.92,y,z+.041),(.024,r*.59,.029),'linen',.005,.002,1)


def instrument(f, x,y,z, style=0):
    """Pressure display with hard guard and a visible deadman button."""
    f.plate((x,y,z+.023),(.32,.53,.072),'graphite',.042,.01)
    f.plate((x,y,z+.063),(.292,.49,.017),'shadow',.03,.004)
    f.frame((x,y+.05,z+.081),(.26,.285,.029),(.212,.23),'rubber',.02,.012,.006)
    f.plate((x,y+.05,z+.079),(.221,.238,.009),'smoke',.013,.002)
    f.label(('CABIN','LOCK','AIR','WATER','LEVEL')[style],x,y+.215,z+.072,.021,'ink')
    f.label(('101.3','EVA','O2','H2O','SYS')[style],x,y+.101,z+.085,.037,'aqua')
    for i,m in enumerate(['crest']*7+['dim']*3):
        f.plate((x-.083+i*.0185,y+.029,z+.085),(.012,.029,.0015),m,0,0)
    for i in range(3):
        f.line((x-.086,y-.003-i*.015),(x+.046+i*.017,y-.003-i*.015),z+.085,.005,'dim')
    for j in [-1,1]:
        f.disc((x+j*.063,y-.15,z+.084),.046,.025,'iron')
        f.disc((x+j*.063,y-.15,z+.103),.034,.018,'aqua' if j==1 else 'orange')
        f.plate((x+j*.063,y-.15,z+.113),(.024,.005,.003),'ink',0,0)
    f.studs(x,y,z+.071,.254,.446,.008,hero=True)


def pressure_wheel(f, name, x,y,z):
    """Rotating emergency bypass handle, mounted outside the hatch pocket."""
    f.disc((x,y,z+.004),.158,.022,'rubber')
    f.disc((x,y,z+.029),.137,.037,'iron',28)
    f.rim((x,y,z+.05),.121,.094,.01,'bright',30)
    for i in range(8):
        a=tau*i/8
        f.stud(x+.108*cos(a),y+.108*sin(a),z+.056,.01,hero=True)
    f.disc((x,y,z+.079),.051,.079,'brass',16)
    part(name,f.p(x,y,z+.10))
    f.disc((x,y,z+.112),.065,.044,'bay',12)
    f.disc((x,y,z+.14),.031,.019,'titanium',6)
    for i in range(3):
        a=tau*i/3
        g=f.at(x,y,z+.114,a)
        g.plate((.105,0,0),(.127,.034,.032),'orange',.011,.006)
        g.disc((.167,0,.013),.024,.057,'saffron',14)
    f.rim((x,y,z+.112),.177,.146,.036,'orange',36,.011)


def lamps(f,x,y,z,w):
    f.plate((x,y,z+.018),(w+.10,.145,.093),'graphite',.043,.015)
    f.plate((x,y,z+.065),(w,.082,.025),'task',.022,.007)
    for i in (-1,1):
        f.plate((x+i*(w/2-.051),y,z+.078),(.032,.109,.028),'iron',.007,.003,1)


def leaf(side, sign, depth, label):
    """One leaf, front and rear skins share a through-window and move together."""
    x=side*.472
    z=2.035
    # center of the leaf is also its animation origin
    part(label+('L' if side==-1 else 'R'), (x,sign*depth,z))
    f=wall('y',sign,depth)
    a=-side*sign
    f.frame((x*-sign,z,0),(.928,2.30,.086),(.469,.497),
            'iron',.048,.115,.012,6,(a*.022,.352))
    if side>0:
        f.plate((0,z,0),(.021,2.283,.078),'seal',.009,.004)
    for direction in [-1,1]:
        g=wall('y',direction*sign,direction*depth)
        u=-side*sign*direction
        xc=x*-sign*direction
        g.frame((xc,z,.046),(.873,2.235,.032),(.47,.504),
                'linen',.029,.119,.008,6,(u*.022,.352))
        g.frame((xc+.022*u,z+.352,.066),(.65,.658,.048),(.466,.494),
                'graphite',.167,.113,.012,7)
        g.frame((xc+.022*u,z+.352,.09),(.555,.579,.018),(.45,.477),
                'titanium',.132,.118,.005,6)
        g.frame((xc+.022*u,z+.352,.092),(.461,.488,.02),(.419,.439),
                'rubber',.117,.103,.003,6)
        for i in [-1,1]:
            for j in [-1,1]:
                g.stud(xc+u*.022+i*.265,z+.352+j*.258,.091,.013,hero=True)
        g.plate((xc,z+.872,.067),(.62,.266,.026),'shell',.022,.006)
        g.studs(xc,z+.872,.081,.56,.198,.008)
        module='L01' if label=='LockOuter' else 'H01'
        g.label(module+('-L' if side==-1 else '-R'),xc,z+.891,.081,.054,'ink',gap=.245,weight=.128)
        g.plate((xc,z+.81,.082),(.255,.018,.008),'aqua',.005,.002)
        g.plate((xc,z-.576,.066),(.692,.702,.027),'shadow',.075,.009)
        g.plate((xc,z-.576,.081),(.64,.645,.025),'shell',.057,.009)
        g.studs(xc,z-.576,.095,.545,.546,.012,hero=True)
        for i in range(3):
            g.plate((xc,z-.716+.068*i,.093),(.408,.033,.017),'linen',.015,.004)
        g.plate((xc,z-.133,.071),(.588,.133,.024),'graphite',.02,.005)
        g.line((xc-.129*u,z-.13),(xc+.138*u,z-.13),.084,.012,'white')
        for j in [-1,1]:
            g.line((xc+.153*u,z-.13),(xc+.091*u,z-.13+j*.037),.084,.013,'white')
        for k in [-1,1]:
            g.plate((xc+k*.398,z,.067),(.041,2.126,.014),'bay' if k==-u else 'white',.009,.003)
        g.stripes(xc,z-1.021,.0627,.62,.067,'ink',11)
        for i in (-.872,-.361,.053,.721):
            g.plate((xc+u*.346,z+i,.074),(.058,.147,.037),'titanium',.008,.003)
            g.stud(xc+u*.346,z+i,.095,.013,hero=True)
    # Use a single glazing face. Two independent alpha layers would sort poorly.
    f.ink([(x*-sign+u2+a*.022,z+.352+v2) for u2,v2 in
           [(-.234,-.25),(.234,-.25),(.234,.25),(-.234,.25)]],0,'pane')


def bulkhead(label,sign=1,lock=False):
    depth=1.551 if lock else 4.748
    w,h = (4.18,3.53) if lock else (6.15,3.91)
    z0 = 2.33 if lock else 2.42
    corner = .74 if lock else 1.015
    for side in (-1,1):
        leaf(side,sign,depth,label)
    for view in (-1,1):
        exterior = view==1
        part(label+('Apron' if exterior else 'Lining'))
        # Max. door depth ±0.102, inner and outer skin faces ±0.116.
        f=wall('y',sign*view,depth*view+.156)
        f.frame((0,z0,0),(w,h,.078),(1.843,2.311),'shell' if exterior else 'linen',
                corner,.165,.012,8,(0,2.035-z0))
        f.frame((0,2.035,.049),(2.215,2.654,.05),(1.823,2.300),'graphite',.27,.16,.01,7)
        f.frame((0,2.035,.069),(2.09,2.57,.036),(1.806,2.292),'titanium',.232,.16,.005,6)
        f.frame((0,2.035,.082),(1.95,2.407,.025),(1.806,2.292),'rubber',.195,.16,.004,6)
        for side in [-1,1]:
            f.plate((side*1.054,2.019,.075),(.076,1.894,.036),'bay',.028,.006)
            for i in (1.12,1.43,1.74,2.05,2.36,2.67,2.93):
                f.stud(side*.992,i,.087,.014,hero=True)
            for i in (1.382,2.648):
                f.plate((side*1.055,i,.087),(.148,.215,.068),'iron',.021,.007)
                f.plate((side*1.057,i,.124),(.085,.169,.028),'bright',.019,.006)
                for h0 in (-.048,.048):
                    f.stud(side*1.054,i+h0,.139,.013,hero=True)
            # Shallow ribs stop above the jack saddle.
            f.frame((side*1.477,2.054,.041),(.665,2.057,.026),(.602,1.964),
                    'shadow',.13,.099,.006,5)
            f.plate((side*1.477,2.054,.05),(.603,1.97,.025),'frost',.095,.006)
            f.studs(side*1.477,2.054,.064,.473,1.817,.013)
            f.plate((side*1.477,2.813,.068),(.36,.095,.013),'graphite',.022,.002)
            for i in range(4):
                f.plate((side*1.477-.118+.078*i,2.813,.078),(.056,.037,.012),
                        'aqua' if i<3 else 'seal',.007,.003,1)
            if lock or not exterior or sign<0:
                # Handles have separate shoe clamps.
                f.handhold(side*1.235,1.868,.071,.79,.092,.019,vertical=True)
            if side==1:
                instrument(f,1.516,2.19,.063,int(lock))
                for h0 in range(5):
                    f.plate((1.512,1.49+h0*.056,.068),(.279,.021,.015),'slate',.008,.003)
            else:
                crest(f,-1.477,2.45,.068,.264,'bay')
                f.label('L01' if lock else 'H01',-1.48,2.181,.069,.154,'ink',width=.60,gap=.195)
                f.label('MANUAL',-1.49,1.939,.067,.042,'ink')
        if lock:
            title='SURFACE' if not exterior else 'AIRLOCK'
        else:
            title='HEARTH' if exterior else ('EGRESS' if sign>0 else 'LINK 02')
        f.plate((0,3.213,.08),(1.414,.199,.044),'graphite',.04,.008)
        f.label(title,0,3.21,.104,.084,'white',gap=.44)
        f.plate((-.565,3.21,.106),(.128,.036,.009),'aqua',.006,.002)
        f.plate(( .565,3.21,.106),(.128,.036,.009),'aqua',.006,.002)
        lamps(f,0,3.495,.055,1.406)
        if not lock and exterior:
            for s in (-1,1):
                f.plate((s*2.246,2.035,.045),(.689,1.875,.062),'shadow',.106,.011)
                f.plate((s*2.246,2.035,.083),(.607,1.788,.034),'shell',.064,.009)
                f.plate((s*2.246,2.465,.103),(.455,.662,.022),'chute',.065,.005)
                for i in range(9):
                    f.plate((s*2.246,2.2+i*.065,.122),(.401,.038,.042),'iron',.011,.003,1)
                f.plate((s*2.246,1.478,.094),(.462,.328,.029),'graphite',.032,.005)
                for j,mat in enumerate(('blue','bay')):
                    pipe_union(f,s*2.246-.105+j*.21,1.49,.115,.065,mat)
                f.label('UTILITY',s*2.246,1.855,.108,.054,'ink')
                f.handhold(s*2.25,1.735,.102,.3,.06,.013)
                f.studs(s*2.246,2.035,.10,.516,1.663,.013)
        pressure_wheel(f,label+('DialOutside' if exterior else 'DialInside'),-1.495,1.61,.065)
