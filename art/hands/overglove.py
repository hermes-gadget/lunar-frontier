"""Close-range gauntlet reinforcements, cuff latches and serial plates."""
from handkit import *

def seal(s):
    b=Piece('Gauntlets',name(s,'Forearm'))
    w=head(s,'Hand')
    u=(head(s,'Forearm')-w).normalized()
    f=V((s*.998,0,.039))
    out=(f-u*f.dot(u)).normalized()
    n=out*cos(1.37)+u.cross(out)*s*sin(1.37)
    face=frame(-u.cross(n),-u)
    # Raised pressure-lock tag. Its tangent base is stepped into the cuff,
    # outside the hand flexion zone, with a pair of captive closures.
    p=w+n*.064+u*.055
    b.box(p,(.071,.022,.016),'Guard',.004,.0013,face)
    b.box(p+n*.007,(.063,.019,.006),'Well',.003,.0008,face)
    b.tag('mark8',p+n*.01041,.051,.0115,face)
    for k in SIDES:
        b.bolt(p+n*.0095+face[0]*k*.028,n,.00184,'Nickel')
        a=w+u*.055+(n*cos(.723)+u.cross(n)*k*sin(.723))*.064
        q=(a-w-u*.055).normalized()
        b.box(a,(.022,.025,.008),'Oxide',.003,.0009,frame(-u.cross(q),-u))
        b.bolt(a+q*.004,q,.0047,'Nickel',True)
    for k in (-1,0,1):
        q=n*cos(.071*k)+u.cross(n)*sin(.071*k)
        b.box(w+u*.023+q*.059,(.0024,.011,.0011),'Well',.0003,.00018,frame(u.cross(q),u))
    # Short flexible webbing pull and bar-tack on the camera side of the arm.
    if s<0: return
    q=out*cos(1.221)+u.cross(out)*sin(1.221)
    f=frame(-u.cross(q),-u)
    p=w+u*.133+q*.078
    b.box(p,(.048,.086,.008),'Tape',.0055,.0012,f)
    b.box(p+q*.004,(.041,.081,.006),'RoleCloth',.0046,.0011,f)
    b.box(p+q*.007,(.033,.051,.003),'Slate',.003,.0006,f)
    b.tag('crest1',p+q*.0088-f[1]*.002,.028,.021,f)
    for k in SIDES:
        for t in (-1,0,1):
            c=p+q*.0074+f[1]*(k*.032+.0019*t)
            b.shaft(c-f[0]*.013,c+f[0]*.013,.00052,'Dyneema',5)

def knuckles(s):
    # The hard knuckle caps on the shared suit get an elastomer cradle. Shape
    # the inner edge to the taper of the underlying palm on the outer digits.
    b=Piece('Gauntlets',name(s,'Hand'))
    joint=joints[name(s,'Hand')]
    u=joint.axis
    n=X*s
    f=frame(Y*s,-u)
    center=joint.head.lerp(joint.tail,.809)+n*.023
    for j in range(4):
        p=center+Y*((j-1.5)*.022)-Z*(.003*j)+n*(.0019-.001*abs(j-1.5))
        f0=f[0].lerp(-n*(j-1.5)*s,.22).normalized()
        face=frame(f0,-u)
        oval(b,p-n*.0061,.0128,.0192,.0089,'Rubber',face,14,7,.617)
        oval(b,p-n*.0017,.0118,.0178,.0047,'Tape',f,14,7,.618)
        for i in (-1,1):
            q=p+n*.0055+Z*.004*i
            b.box(q,(.013,.0013,.0015),'Guard',.00043,.00024,side(s))

def pressure_pad():
    w=head(1,'Hand')
    u=(head(1,'Forearm')-w).normalized()
    a=V((.998,0,.039))
    n=(a-u*a.dot(u)).normalized()
    f=frame(-u.cross(n),-u)
    p=w+n*.083+u*.153
    b=Piece('Gauntlets','RightForearm')
    b.box(p-n*.011,(.081,.132,.029),'Tape',.012,.003,f)
    b.box(p,(.073,.119,.035),'Canvas',.008,.003,f)
    for k in SIDES:
        q=p+f[0]*k*.0324+n*.0171
        cord(b,[q+u*.048,q-u*.048],.00168,'Tape')
        for s in SIDES:
            t=q+u*s*.051
            b.bolt(t+n*.0009,n,.0028,'Metal',True)
        q=p+u*k*.049+n*.018
        b.box(q,(.051,.008,.003),'Tape',.001,.00051,f)
        for j in range(5):
            c=q+f[0]*((j-2)*.008)+n*.00173
            b.box(c,(.0033,.005,.0022),'RoleCloth' if j<2 else 'Slate',.00055,.00023,f)

def back():
    s=1
    b=Piece('Gauntlets','RightHand')
    hand=joints['RightHand']
    u=hand.axis
    w=hand.head
    n=X.cross(u).normalized()
    r=u.cross(n).normalized()
    # Abrasion strip running from the thumb saddle to the distal knuckle.
    def loc(t,angle,offset=0.):
        a=.0307-(.007*max(0.,t-.65)/.33)
        h=.054-.008*abs(t-.6)
        return w+u*(t*hand.length)+r*(a+offset)*cos(angle)+n*(h+offset)*sin(angle)
    for i in (0,1):
        path=[loc(.178+.055*j,1.047+.083*i,.0023) for j in range(13)]
        cord(b,path,.00153,'Tape' if i==0 else 'Canvas')
        if i: stitches(b,path,'Dyneema',.00065,.0061)
    # Add light raised seams across the dorsal side of the joint protectors.
    for j,digit in enumerate(DIGITS):
        a=joints[name(1,digit+'1')]
        direction=a.axis.cross(Y)
        if direction.x<0: direction.negate()
        direction.normalize()
        p=a.head.lerp(a.tail,.417)+direction*[.0135,.0136,.0134,.0122,.0173][j]
        f=frame(a.axis,direction.cross(a.axis))
        e=Piece('Gauntlets',name(1,digit+'1'))
        for k in (-1,1):
            q=p+a.axis*(a.length*k*.136)
            e.box(q,(.0023,.012,.0024),'Guard',.00064,.00031,f)
    # Distinct tactile keying on the index finger.
    a=joints['RightIndex2']
    x=a.axis.cross(Y).normalized()
    p=a.head.lerp(a.tail,.48)+x*.0121
    f=frame(a.axis,x.cross(a.axis))
    e=Piece('Gauntlets','RightIndex2')
    e.box(p,(.014,.013,.004),'Tape',.002,.0007,f)
    e.box(p+x*.00194,(.011,.006,.0021),'RolePaint',.0011,.0004,f)

def build():
    for s in SIDES:
        seal(s)
        knuckles(s)
    pressure_pad()
    back()
