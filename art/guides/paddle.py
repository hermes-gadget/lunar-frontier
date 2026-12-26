"""Passive road marker. +X points in toward the other shoulder of the lane."""
from fieldkit import *

ROOT=Path(__file__).resolve().parent
OUTPUT=ROOT.parents[1]/'assets/guides'
STAGE=Path('/tmp/lf-art/guides')
SIDES=(-1,1)
STEM=-.047
LABELS=('StakeNear','StakeField','StakeHorizon')
BODY=[(-.19,.833),(-.149,.769),(.057,.769),(.197,.917),(.197,1.26),
      (.147,1.312),(-.14,1.382),(-.19,1.343)]
BED=[(-.173,.891),(-.114,.829),(.037,.829),(.179,.958),(.179,1.236),
     (.149,1.267),(-.135,1.342),(-.173,1.315)]
HOOD=[(-.215,1.416),(.144,1.35),(.211,1.35),(.211,1.387),(.15,1.424),
      (-.12,1.46),(-.178,1.46),(-.215,1.437)]
BLADE=[(-.134,1.291),(-.022,1.267),(.154,1.128),(.154,1.067),(-.023,.906),
       (-.133,.906),(-.133,.968),(.003,1.094),(-.134,1.211)]
OPTIC='return'
FACE=frame(X,Z)


def pigments():
    mat('ivory','e7e4d6',.128,.481)
    mat('cuff','aebbc1',.52,.43)
    mat('ink','2e3c45',.396,.393)
    mat('grip','12212c',.083,.59)
    mat('black','11191d',.134,.541)
    mat('seal','0b1219',.064,.683)
    mat('orange','fe7724',.222,.35)
    mat('wax','fca034',.181,.354)
    mat('steel','909da2',.711,.31)
    mat('steel_dark','6d797f',.696,.336)
    mat('chrome','e3e9e3',.839,.242)
    mat('shoe','6e6964',.212,.646)
    mat(OPTIC,'fbfbff',.064,.427)
    for key,(m,_) in materials.items():
        m.name='GuideReturn' if key==OPTIC else 'GuideBody_'+key


def post(near,b):
    p=X*STEM
    n=16 if near else 8
    if near:
        b.turn(p,Z,[(-.19,.052,'shoe'),(-.125,.093,'steel_dark'),(-.043,.119,'shoe'),
            (.008,.127,'ink'),(.022,.142,'steel_dark'),(.043,.142,'ink'),
            (.061,.127,'cuff'),(.068,.112,'ink'),(.073,.081,'orange'),
            (.081,.083,'steel'),(.117,.062,'black'),(.129,.062,'steel'),
            (.141,.052,'ink'),(.247,.052,'steel_dark'),(.271,.056,'orange'),
            (.324,.056,'ink'),(.337,.047,'steel'),(.522,.045,'grip'),
            (.538,.048,'ivory'),(.608,.048,'black'),(.626,.049,'orange'),
            (.679,.049,'steel'),(.712,.047,'ink'),(.837,.064,'black')],'ink',n,False)
        # Foot pins and shallow abrasion shoes retain a dark ground contact.
        for i in range(4):
            a=i*pi*.5
            u=X*cos(a)+Y*sin(a)
            b.bolt(p+u*.096+Z*.071,Z,.011,'steel')
        for s in SIDES:
            q=p+X*s*.067+Z*.181
            b.box(q,(.038,.128,.157),'cuff',.011,.004)
            b.shaft(q-X*s*.021,q+X*s*.033,.037,'black',12)
            b.shaft(q+X*s*.028,q+X*s*.042,.032,'orange',10)
            b.bolt(q+X*s*.043,X*s,.021,'chrome',True)
            b.box(p+X*s*.046+Z*.412,(.018,.032,.227),'steel_dark',.006,.003)
        for i in range(3):
            q=p+Z*(.16+i*.028)
            b.shaft(q,q+Z*.012,.058,'grip',12)
    else:
        b.turn(p,Z,[(-.19,.058,'shoe'),(.0,.132,'steel_dark'),(.055,.127,'ink'),
            (.106,.061,'cuff'),(.234,.056,'orange'),(.319,.056,'steel'),
            (.541,.048,'ivory'),(.617,.048,'orange'),(.682,.048,'black'),
            (.844,.063,'ink')],'ink',n,False)
    b.box(p+Z*.758,(.177,.148,.137),'ink',.029,.006 if near else 0.)
    b.box(p+Z*.728,(.179,.151,.037),'orange',.021,.004 if near else 0.)
    for s in SIDES:
        b.shaft(p+Y*s*.073+Z*.761,p+Y*s*.092+Z*.761,.026,'steel',10 if near else 6)


def trim(b):
    # Pin pierces both clamshells near the ground. The upper pressure
    # shoe fixes the canted visor at either end, leaving a real air gap.
    q=V((-.072,0.,.841))
    b.shaft(q-Y*.104,q+Y*.104,.041,'grip',14)
    b.shaft(q-Y*.116,q+Y*.116,.031,'wax',14)
    for s in SIDES:
        b.bolt(q+Y*.116*s,Y*s,.017,'ink',True)
        b.box((.067,s*.073,.852),(.069,.031,.017),'steel',.005,.002,FACE)
        for x,z in [(-.148,1.301),(.142,1.231),(-.147,.879),(.146,.966)]:
            b.bolt((x,.081*s,z),Y*s,.0087,'steel',True)
        # Clear metal catches the rim light even on an oblique approach.
        b.box((-.17,.056*s,1.082),(.011,.02,.34),'steel',.004,.002)
    f=frame(-Y,Z)
    p=V((-.199,0.,1.098))
    b.box(p,(.092,.251,.021),'ink',.019,.006,f)
    for k in range(3):
        b.box(p-X*.013+Z*(k-1)*.063,(.071,.022,.016),'steel',.006,.003,f)
    for t in SIDES:
        b.box((.196,.044*t,1.091),(.021,.014,.181),'steel',.004,.002)
    # A single amber rail on the outside edge distinguishes the two
    # mirrored orientations in a close side glance.
    b.pipe([(-.16,0.,.781),(-.213,0.,.781),(-.213,0.,.982),(-.18,0.,.982)],.007,'orange',.024,9)


def optic(b,near):
    # The black well and silver return are both cut to the same inward V.
    # The tip is broad enough to keep its direction at inspection distance.
    for s in SIDES:
        p=Y*.069*s
        b.prism(p,BED,.019,'black',FACE,.004 if near else 0.)
        if near:
            lip=[((x-.008)*1.073+.008,(z-1.098)*1.067+1.098) for x,z in BLADE]
            b.prism(p+Y*.011*s,lip,.011,'steel_dark',FACE,.0016)
        b.prism(p+Y*.017*s,BLADE,.005,OPTIC,FACE)


def paddle(near,b):
    b.prism((0.,0.,0.),BODY,.137,'ivory',FACE,.006 if near else 0.)
    for x,z,h,col in [(-.153,1.376,.117,'ink'),(.128,1.32,.148,'steel')]:
        b.box((x,0.,z),(.043,.097,h),col,.009,.004 if near else 0.)
    b.prism((0.,0.,0.),HOOD,.194,'ivory',FACE,.006 if near else 0.)
    b.box((.176,0.,1.367),(.071,.205,.033),'orange',.008,.003 if near else 0.)
    b.box((-.17,0.,1.423),(.076,.206,.029),'grip',.011,.002 if near else 0.)
    optic(b,near)
    if near:
        trim(b)


def horizon(b):
    b.box((STEM,0.,.381),(.104,.093,.969),'steel_dark')
    b.box((STEM,0.,.623),(.112,.101,.151),'orange')
    b.prism((0.,0.,0.),[(-.184,.76),(.046,.76),(.198,.917),(.198,1.37),
              (-.183,1.456)],.157,'black',FACE)
    b.prism((0.,0.,0.),[(-.211,1.356),(.21,1.297),(.21,1.396),(-.211,1.457)],.182,'ivory',FACE)
    # Two outward culling planes. Preserve the exact leading apex.
    for s in SIDES:
        face=winding(BLADE)
        if s>0: face=face[::-1]
        buf=b.target()
        base=buf.add([(x,.081*s,z) for x,z in face])
        buf.face(range(base,base+len(face)),OPTIC)


def build():
    parts=[]
    for i,name in enumerate(LABELS):
        b=Module(name)
        if i==2:
            horizon(b)
        else:
            post(i==0,b)
            paddle(i==0,b)
        parts.append(b)
    return parts
