"""Rotary carriage and fork, with the aperture suspended on two stub axles."""
from math import pi,tau
from fabricate import TOP,Y,part,wall,rod,bar,flex
from common import moving
from cold import stencil
import blueprint as plan


def mesh(f,w,h):
    """Open diamond tread on a removable inspection guard."""
    f.frame((0,0,0),(w,h,.062),(w-.099,h-.099),'graphite',.057,.031,.005,3)
    a,b=(w-.07)*.5,(h-.07)*.5
    for sign in (-1,1):
        for i in range(-12,13):
            c=i*.109
            u=max(-a,-b-c)
            v=min(a,b-c)
            if v-u>.036:
                rod(f.p(u,(u+c)*sign,.006*sign),f.p(v,(v+c)*sign,.006*sign),
                    .007,'iron',5,0)


def cradle():
    g=TOP.at(0,0,plan.SLEW_Y)
    g.disc((0,0,.062),1.296,.116,'iron',48,.008)
    g.disc((0,0,.126),1.239,.086,'coal',48,.009)
    g.disc((0,0,.167),1.184,.039,'bay',48,.006)
    g.plate((0,0,.269),(5.265,1.026,.302),'graphite',.19,.025,5)
    g.plate((0,0,.396),(5.184,1.073,.112),'slate',.167,.014,5)
    for side in (-1,1):
        q=wall('y',side,.517,0,2.251)
        q.plate((0,0,0),(4.169,.197,.074),'perlite',.037,.008)
        q.plate((0,.047,.038),(.994,.148,.036),'indigo',.025,.005)
        stencil(q,'AZIMUTH',0,.053,.058,.087,'white',.282)
        for k in (-1,1):
            q.stripes(k*1.28,0,.039,1.087,.073,'bay',8)
            q.studs(k*1.277,0,.038,1.398,.089,.016,hero=True)


def trunnion(s):
    g=wall('x',s,0,0,plan.PIVOT_Y)
    # Inboard bearing races are open to the rotating spindle through X ±2.416.
    g.rim((0,0,2.379),.469,.179,.181,'graphite',40,.008)
    g.rim((0,0,2.397),.312,.163,.217,'satin',40,.006)
    g.disc((0,0,2.561),.486,.244,'iron',40,.008)
    g.disc((0,0,2.693),.494,.068,'perlite',40,.008)
    g.disc((0,0,2.722),.412,.042,'coal',40,.003)
    g.rim((0,0,2.749),.396,.278,.032,'graphite',40,.005)
    g.disc((0,0,2.764),.276,.077,'bay',32,.006)
    g.rim((0,0,2.806),.211,.157,.039,'satin',32,.004)
    g.disc((0,0,2.812),.141,.059,'graphite',12,.005)
    g.disc((0,0,2.83),.073,.034,'iron',8,.003)
    for i in range(16):
        q=g.at(0,0,0,(i+.5)*tau/16)
        q.stud(.453,0,2.728,.018,hero=True)
    for i in range(21):
        q=g.at(0,0,0,s*i*pi/40)
        q.line((.301,0),(.378 if i%5==0 else .343,0),2.767,.013,
               'orange' if i in (0,20) else 'white')
    q=g.at(0,-.337,2.765)
    stencil(q,'O11',0,0,.005,.069,'white',.246,.168)


def arm(s):
    # Shaft and the through-bore are kept clear down to radius 0.163 m.
    g=TOP.at(2.475*s)
    g.plate((0,0,2.393),(.503,1.131,.451),'indigo',.115,.021)
    g.plate((0,0,2.581),(.509,1.048,.177),'perlite',.074,.012)
    g.plate((0,0,2.708),(.367,1.017,.146),'iron',.051,.008)
    for k in (-1,1):
        f=wall('y',k,.453,-k*2.505*s,3.382)
        a=g.p(0,k*.424,2.549)
        b=g.p(.028*s,k*.284,4.599)
        bar(a,b,.274,.169,'perlite',.044,.008)
        bar(a+Y*k*.077,b+Y*k*.077,.127,.046,'indigo',.015,.004)
        for z in (-.572,.572):
            q=f.at(0,z,-.064*z)
            q.plate((0,0,.056),(.331,.107,.099),'bay',.015,.003)
            for dx in (-.107,.107):
                q.stud(dx,0,.109,.021,hero=True)
        q=f.at(0,.264,.017)
        q.plate((0,0,0),(.101,.493,.048),'coal',.022,.005)
        part('YokeMarks',(0,0,plan.SLEW_Y))
        q.plate((0,0,.029),(.054,.417,.026),'soft',.02,.002)
        part('Azimuth')
    f=wall('x',s,2.35,0,3.521)
    f.plate((0,0,0),(.649,1.701,.057),'graphite',.072,.006)
    # A gearbox is visible through the upper perforated cover.
    f.disc((0,.376,.087),.282,.126,'iron',24,.009)
    f.disc((0,.376,.154),.161,.091,'bay',20,.007)
    f.disc((0,.376,.178),.102,.057,'coal',16,.003)
    for k in (-1,1):
        f.plate((k*.166,-.326,.099),(.211,.894,.191),'coal',.054,.007)
        f.plate((k*.166,-.321,.203),(.043,.785,.061),'satin',.013,.003)
    mesh(f.at(0,.311,.284),.694,.937)
    f.plate((0,-.431,.251),(.69,.552,.121),'indigo',.067,.005)
    f.plate((0,-.433,.314),(.587,.468,.042),'perlite',.031,.004)
    f.studs(0,-.433,.336,.501,.387,.015,hero=True)
    stencil(f,'EL',0,-.413,.339,.147,'ink',.201,.151)
    f.stripes(0,-.56,.338,.358,.052,'bay',6)
    f.plate((0,-.827,.261),(.579,.156,.11),'coal',.049,.006)
    part('YokeMarks',(0,0,plan.SLEW_Y))
    f.plate((0,-.826,.321),(.448,.059,.028),'soft',.017,.002)
    part('Azimuth')
    for side in (-1,1):
        p=f.at(.342*side)
        flex([p.p(0,-.811,.123),p.p(.077*side,-.716,.261),
              p.p(.079*side,-.186,.305),p.p(.035*side,.509,.309),
              p.p(.011*side,.709,.18),p.p(-.101*side,.928,.096)],
             .03,'copper' if side>0 else 'rubber',10,2)
    trunnion(s)


def build():
    moving('Azimuth',(0.,0.,plan.SLEW_Y),'Yaw about local Godot +Y through a complete turn.')
    cradle()
    for s in (-1,1):
        arm(s)
