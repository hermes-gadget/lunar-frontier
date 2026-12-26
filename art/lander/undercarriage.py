"""Four articulated outriggers, bearing shoes and throttleable descent bells."""
from tooling import *

def bell(b,p,size=1):
    def axial(data,default,n=32,caps=True):
        b.turn(p,Z,[(z*size,r*size,mat) for z,r,mat in data],default,n,True,caps)
    # Uninterrupted throat to skirt with a real return into the dark interior.
    axial([(0,.776,'alloy'),(.052,.769,'titanium'),(.194,.707,'armor'),
        (.384,.61,'armor'),(.50,.551,'titanium'),(.65,.462,'titanium'),
        (.838,.346,'ink'),(.918,.321,'titanium'),(1.001,.335,'brass'),
        (1.092,.419,'titanium'),(1.292,.432,'armor'),(1.363,.445,'ink'),
        (1.36,.282,'seal'),(.934,.26,'seal'),(.744,.335,'black'),(.301,.594,'black'),
        (.028,.722,'ink'),(0,.74,'alloy'),(0,.776,'alloy')],'alloy',40,False)
    b.shaft(p+Z*size*.99,p+Z*size*1.09,size*.309,'seal',24)
    for z,r,mat in [(0,.777,'titanium'),(.093,.761,'alloy'),(.203,.706,'brass'),(.41,.602,'titanium'),
                    (.623,.495,'alloy'),(.736,.427,'armor'),(.84,.389,'brass'),(1.14,.463,'chrome'),(1.27,.497,'alloy')]:
        axial([(z-.011,r,mat),(z,r+.013,mat),(z+.023,r+.012,mat),(z+.025,r-.037,mat)],mat,32,False)
    # Longitudinal cooling channels, brackets and articulated fuel feed.
    for j in range(16):
        a=j*pi/8
        u=X*cos(a)+Y*sin(a)
        b.shaft(p+(u*.762+Z*.056)*size,p+(u*.45+Z*.711)*size,.011*size,'titanium',6)
    for j in range(4):
        angle=(j+.5)*pi/2
        u=X*cos(angle)+Y*sin(angle)
        b.pipe([p+u*.396*size+Z*.834*size,p+u*.601*size+Z*.904*size,p+u*.634*size+Z*1.211*size,
                p+u*.565*size+Z*1.531*size],.054*size,'brass' if j%2 else 'alloy',.088,10)
        b.shaft(p+(u*.637+Z*1.111)*size,p+(u*.637+Z*1.181)*size,.086*size,'ink',8)
    # Quilted heat shield clamped between two dark spun rings.
    axial([(1.256,.545,'ink'),(1.328,.71,'copper'),(1.449,.885,'copper'),
        (1.622,.924,'seal'),(1.735,.904,'armor'),(1.841,.86,'ink')],'ink',24)

def gear(s,t):
    b=Batch('Gear'+('Port' if s<0 else 'Starboard')+('Fore' if t>0 else 'Aft'))
    # Inboard mounting faces of the crush leg straddle each nacelle.
    foot=V((5.653*s,5.397*t,0))
    top=V((4.939,-3.33,2.50)) if s==1 and t==-1 else V((4.005*s,3.058*t,3.278))
    hub=foot+Z*.408
    q=(top-hub).normalized()
    length=(top-hub).length
    ortho=q.cross(Z).normalized()
    out=ortho.cross(q).normalized()
    if out.dot(foot)<0: out=-out
    # Crushable honeycomb footpad, slope bearing and ribbed lifting eye.
    b.turn(foot,Z,[(0,.664,'seal'),(.049,.772,'titanium'),(.112,.772,'armor'),(.137,.749,'ink'),
        (.147,.682,'alloy'),(.128,.632,'armor'),(.132,.538,'armor'),(.233,.293,'titanium'),
        (.267,.275,'ink'),(.297,.261,'black'),(.342,.227,'alloy'),(.386,.213,'titanium'),(.434,.161,'seal')],'ink',20,False)
    for j in range(10):
        a=pi*j/5
        u=V((cos(a),sin(a),0))
        b.beam(foot+u*.271+Z*.215,foot+u*.619+Z*.132,.044,.054,'titanium',.006)
        b.bolt(foot+u*.705+Z*.147,Z,.034,'alloy')
    b.turn(hub,q,[(-.169,.116,'titanium'),(-.106,.197,'titanium'),(-.052,.209,'ink'),(.076,.213,'black'),
                  (.153,.153,'alloy'),(.206,.148,'chrome'),(.79,.148,'chrome')],'alloy',20)
    # Telescoping seals and safety bands.
    b.turn(hub,q,[(.274,.159,'ink'),(.328,.21,'armor'),(.386,.21,'alloy'),(.419,.223,'ink'),(.461,.183,'chrome'),
                (.555,.178,'orange'),(.587,.18,'titanium'),(.617,.224,'ink'),(.704,.221,'ink'),
                (.719,.251,'alloy'),(.766,.254,'armor'),(.864,.249,'ivory'),(1.544,.248,'ink'),
                (1.607,.259,'orange'),(1.694,.261,'orange'),(1.764,.253,'ink'),(1.817,.252,'armor'),
                (1.848,.23,'copper'),(2.326,.237,'titanium'),(2.386,.245,'armor'),(2.47,.241,'ink'),
                (2.508,.18,'chrome'),(length-.409,.181,'titanium'),(length-.38,.247,'armor'),
                (length-.148,.257,'ink'),(length,.231,'titanium')],'ink',20)
    for j in range(6):
        z=1.864+j*.079
        b.turn(hub+q*z,q,[(0,.229),(.023,.251),(.048,.231)],'brass' if j%3 else 'titanium',20,True,False)
    for j in range(4):
        v=out if j%2 else ortho
        if j>1: v=-v
        b.shaft(hub+q*.858+v*.264,hub+q*1.546+v*.264,.021,'titanium',8)
    for d,rad in ((.369,.173),(length-.153,.272)):
        p=hub+q*d
        b.shaft(p-ortho*.377,p+ortho*.377,rad,'armor',16)
        for k in (-1,1):
            b.shaft(p+ortho*k*.362,p+ortho*k*.408,rad*.74,'alloy',12)
            b.bolt(p+ortho*k*.413,ortho*k,rad*.43,'ink',True)
    # Paired scissor links fold outward as the leg compresses.
    for k in (-1,1):
        knuckle=hub+q*.689+ortho*k*.226+out*.426
        for d in (.348,1.046):
            p=hub+q*d+ortho*k*.226
            b.beam(p,knuckle,.105,.063,'orange' if d<.6 else 'armor',.012,ortho)
        b.bolt(knuckle+ortho*k*.043,ortho*k,.068,'alloy',True)
    b.shaft(hub+q*.689-ortho*.3+out*.426,hub+q*.689+ortho*.3+out*.426,.052,'titanium',12)
    # A broad triangulated secondary brace returns the axial force to the keel.
    for i,a in enumerate([(2.139*s,4.039*t,2.074),(3.814*s,1.156*t,2.217)]):
        anchor=V(a)
        p=hub+q*.38+ortho*([-1,1][i]*s*t*.307)
        u=(anchor-p).normalized()
        L=(anchor-p).length
        b.turn(p,u,[(0,.087,'alloy'),(.229,.089,'chrome'),(.677,.089,'titanium'),(.729,.132,'ink'),
          (.822,.134,'alloy'),(.877,.128,'armor'),(L-.654,.128,'mist'),(L-.53,.123,'orange'),
          (L-.419,.13,'ink'),(L-.27,.134,'alloy'),(L,.109,'titanium')],'ink',14)
        b.beam(p+u*.859+Z*.129,anchor-u*.525+Z*.129,.073,.076,'mist',.009)
        b.shaft(anchor-Z*.157,anchor+Z*.233,.226,'armor',12)
        b.shaft(anchor-Z*.199,anchor-Z*.155,.169,'alloy',12)
    # Hydraulic line clamps on the outer surface with a service loop.
    for k in (-1,1):
        shift=ortho*.118*k
        path=[hub+q*1.183+out*.176+shift,hub+q*1.183+out*.367+shift,
              hub+q*1.746+out*.367+shift,hub+q*2.109+out*.32+shift,
              hub+q*2.386+out*.32+shift,hub+q*2.587+out*.44+shift,
              top+out*.251+shift,top+Z*.26+shift]
        b.pipe(path,.029,'seal' if k<0 else 'brass',.115,9)
    # Machined root block and chamfered sacrificial shoulder.
    b.box(top,(.74,.741,.706),'ink',.143,.033)
    b.shaft(top-X*.411,top+X*.411,.35,'titanium',20)
    b.shaft(top+X*s*.388,top+X*s*.463,.253,'alloy',16)
    b.bolt(top+X*s*.477,X*s,.177,'armor',True)
    b.prism(top+Z*.427,[(-.552,-.386),(.336,-.497),(.583,-.247),(.583,.343),(.256,.553),(-.552,.464)],
            .224,'ivory',PLAN,.029)

def undercarriage():
    a=Batch('DescentEngines')
    for s in (-1,1):
        for t in (-1,1):
            bell(a,V((3.074*s,2.67*t,.594)))
            gear(s,t)
