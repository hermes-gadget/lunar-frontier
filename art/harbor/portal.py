"""D01 rooftop cantilever and double-extension travelling rails."""
from math import pi,tau
from fabricate import TOP,part,wall,rod,bar,flex
from common import moving,vent
from cold import stencil
import kinematics as rig


def saddle(side,end):
    """Bridge the existing orange handles. Load goes into the sidewall and sill."""
    p=TOP.at(2.378*side,1.163*end)
    p.plate((0,0,2.896),(.101,.643,.111),'iron',.024,.003)
    p.plate((0,0,3.157),(.085,.579,.458),'graphite',.018,.003)
    p.plate((-.115*side,0,3.164),(.041,.594,.452),'iron',.012,.003)
    p.plate((-.051*side,0,3.277),(.182,.581,.188),'slate',.035,.004)
    f=wall('x',side,2.437,side*end*1.163,3.145)
    f.plate((0,0,0),(.459,.308,.049),'bay',.032,.006)
    f.studs(0,0,.027,.359,.199,.021,hero=True)
    f.stripes(0,0,.028,.237,.071,'ink',5)


def column(side,end):
    q=TOP.at(side*2.338,end*1.332)
    q.plate((0,0,5.063),(.203,.328,3.169),'graphite',.037,.009)
    q.plate((0,0,3.829),(.252,.468,.536),'shell',.049,.008)
    q.plate((0,0,4.073),(.259,.489,.103),'bay',.029,.005)
    q.plate((0,0,6.383),(.254,.513,.396),'indigo',.052,.008)
    f=wall('y',end,1.495,-end*side*2.338,5.095)
    f.plate((0,0,0),(.193,1.924,.067),'shell',.034,.007)
    f.plate((0,-.158,.037),(.089,1.277,.038),'iron',.022,.003)
    f.plate((0,.601,.032),(.136,.432,.054),'rubber',.022,.004)
    for k in (-1,1):
        f.stud(0,k*.887,.041,.017,hero=True)
    f=wall('x',side,2.435,side*end*1.332,5.159)
    f.plate((0,0,0),(.281,1.939,.061),'slate',.043,.006)
    f.plate((0,0,.031),(.203,1.624,.033),'perlite',.031,.004)
    for k in (-1,1):
        g=f.at(0,k*.592,.051,pi/2)
        g.stripes(0,0,0,.238,.119,'bay',5)
    for i in range(8):
        y=(i-3.5)*.094
        f.line((-.057,y),(.057 if i%2==0 else .011,y),.052,.017,'ink')
    part('TransferLive')
    g=wall('y',end,1.557,-end*side*2.338,5.696)
    for i in range(3):
        g.plate((0,(i-1)*.117,0),(.08,.068,.021),'gold',.014,.003)
    part('Crane')


def tower(side):
    for end in (-1,1):
        saddle(side,end)
        column(side,end)
    p=TOP.at(side*2.281)
    p.plate((0,0,3.465),(.362,3.438,.223),'graphite',.067,.011)
    p.plate((0,0,3.591),(.371,3.363,.071),'bay',.045,.005)
    p.plate((0,0,6.795),(.384,3.673,.338),'indigo',.067,.012)
    p.plate((-.103*side,0,6.688),(.565,3.622,.157),'iron',.047,.005)
    p.plate((-.043*side,0,6.944),(.437,3.479,.107),'shell',.051,.007)
    for end in (-1,1):
        # Triangular stays are outside the moving channel.
        bar(p.p(side*.032,end*1.318,3.887),p.p(side*.032,0,5.431),
            .087,.139,'satin',.011,.003)
        bar(p.p(side*.058,end*1.129,6.671),p.p(side*.058,end*1.305,5.942),
            .107,.128,'slate',.013,.004)
        rod(p.p(side*.052,end*.913,6.69),p.p(side*.052,end*1.289,6.062),
            .058,'copper',10,.005)
    p.plate((.051*side,0,5.625),(.159,.213,1.974),'graphite',.033,.007)
    f=wall('x',side,2.359,0,5.305)
    f.plate((0,0,0),(1.376,.967,.182),'indigo',.089,.014)
    f.plate((0,.024,.082),(1.269,.86,.063),'perlite',.064,.009)
    f.studs(0,.021,.117,1.151,.734,.022,hero=True)
    stencil(f,'D01',0,.11,.119,.249,'ink',.234,.166)
    stencil(f,'TRANSFER',0,-.179,.121,.087,'ink',.238,.127)
    f.line((-.451,-.269),(.451,-.269),.121,.044,'bay')
    for j in (-1,1):
        h=wall('x',side,2.469,j*.864,6.781)
        h.plate((0,0,0),(1.45,.277,.038),'slate',.022,.003)
        h.stripes(0,0,.021,1.194,.092,'lane',9)
    # Isolated inboard rail face and hardened race.
    p.plate((-.247*side,0,6.628),(.297,3.517,.116),'graphite',.041,.005)
    p.plate((-.247*side,0,6.575),(.189,3.449,.039),'satin',.018,.003)


def rear():
    p=TOP.at(0,-1.333)
    for y in (3.618,6.732):
        p.plate((0,0,y),(4.589,.257,.283),'graphite',.044,.007)
        p.plate((0,-.131,y),(4.093,.029,.164),'perlite',.021,.003)
    for k in (-1,1):
        bar(p.p(k*2.28,0,3.644),p.p(k*.399,0,6.731),.125,.109,'indigo',.018,.004)
        # The fixed tension rods pass behind the tail of both travelling beams.
        for x,z in [(2.119,6.72),(.771,3.654)]:
            p.plate((k*x,-.257,z),(.193,.478,.178),'iron',.022,.003)
            p.plate((k*x,-.455,z),(.206,.088,.182),'bay',.019,.003)
            wall('y',-1,1.832,k*x,z).stud(0,0,0,.038,hero=True)
        rod(p.p(k*2.119,-.451,6.72),p.p(k*.771,-.451,3.654),.037,'satin',10,.002)
        f=wall('y',-1,1.325,k*1.538,4.238)
        f.plate((0,0,0),(.721,.956,.377),'iron',.064,.009)
        f.plate((0,0,.169),(.643,.914,.168),'perlite',.047,.008)
        vent(f,0,.053,.251,.506,.528,5)
        f.stripes(0,-.309,.257,.383,.057,'bay',5)
        flex([p.p(k*1.553,.082,4.564),p.p(k*1.772,.091,4.749),
              p.p(k*1.955,.097,4.718),p.p(k*2.151,.124,4.551),
              p.p(k*2.33,.136,4.521)],.042,'copper',10,3)


def stages():
    for i,(label,y,mt) in enumerate((('ReachA',6.416,'shell'),('ReachB',6.161,'iron'))):
        moving(label,(0,0,y),'Extend %.1f of the trolley stroke on local -Z.'%(.5 if i==0 else 1.))
        for side in (-1,1):
            p=TOP.at(2.036*side)
            p.plate((0,0,y),(.288,3.406,.22),mt,.048,.007,3)
            p.plate((0,0,y+.117),(.177,3.294,.037),'satin',.016,.002)
            f=wall('x',side,2.171,0,y)
            f.plate((0,0,0),(3.157,.146,.035),'indigo',.021,.003)
            f.line((-1.447,0),(1.447,0),.022,.044,'bay' if i else 'satin')
            for j in range(9):
                f.stud((j-4)*.371,0,.024,.014,hero=True)
            g=wall('y',1,1.708,-2.036*side,y)
            g.plate((0,0,0),(.231,.166,.061),'graphite',.028,.004)
            g.plate((0,0,.032),(.182,.113,.026),'bay',.018,.003)
            g.stripes(0,0,.048,.137,.057,'ink',3)


def beam():
    moving('Beam',(0,-rig.PARK_Z,5.996),'Outer crossbeam rides the second stage.')
    g=TOP.at(0,-rig.PARK_Z)
    g.plate((0,0,5.996),(4.309,.514,.21),'indigo',.057,.007)
    g.plate((0,0,5.924),(4.271,.528,.089),'iron',.039,.006)
    for side in (-1,1):
        q=g.at(side*2.039)
        q.plate((0,0,6.038),(.292,.557,.141),'bay',.032,.004)
        q.plate((.119*side,0,5.918),(.052,.398,.173),'rubber',.021,.003)
        bar(g.p(-1.966,.227*side,5.881),g.p(1.966,.227*side,5.881),
            .069,.057,'satin',.014,.002)
        f=wall('y',side,-rig.PARK_Z*side+.257,0,6.028)
        f.plate((0,0,0),(3.847,.146,.035),'graphite',.017,.004)
        for k in (-1,1):
            f.stripes(k*1.086,0,.02,1.129,.067,'lane',10)
        stencil(f,'D01',0,0,.023,.073,'white',.204,.155)


def build():
    part('Crane')
    for side in (-1,1):
        tower(side)
    rear()
    stages()
    beam()
