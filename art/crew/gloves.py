"""Articulated insulating gauntlets and close fitting clean-room gloves.

The phalangeal weights follow each finger centreline. The same geometry and
material definitions can be selected for first-person sleeves.
"""
from suitkit import *

def digit(layer,s,j,indoor):
    finger=DIGITS[j]
    segments=[joints[name(s,finger+str(i))] for i in (1,2,3)]
    hand=name(s,'Hand')
    base,middle,tip=segments
    def weights(p):
        a=easing((p-base.head).dot(base.axis),-.009,.012)
        b=easing((p-middle.head).dot(middle.axis),-.009,.009)
        c=easing((p-tip.head).dot(tip.axis),-.007,.007)
        return [(hand,1-a),(name(s,finger+'1'),a-b),(name(s,finger+'2'),b-c),(name(s,finger+'3'),c)]
    b=Piece(layer,weights)
    pad='Grip' if not indoor else 'Rubber'
    cloth='Cloud' if not indoor else 'Sage'
    knuckle='Canvas' if not indoor else 'Slate'
    radius=[.0131,.01315,.0128,.0117,.0168][j]*(.91 if indoor else 1.)
    stations=[]
    for i,seg in enumerate(segments):
        for t,r,m in [
             [(-.243,.73,cloth),(.045,1.06,cloth),(.24,1.027,cloth),(.633,.961,knuckle),
               (.787,.935,'Tape'),(.887,1.042,knuckle),(.964,1.03,'Rubber')],
             [(.053,.955,knuckle),(.162,1.02,cloth),(.413,.962,cloth),(.627,.901,'Tape'),
               (.728,.947,'Tape'),(.86,.926,'Rubber'),(.971,.906,'Gasket')],
             [(.094,.88,'Rubber'),(.261,.897,pad),(.661,.831,pad),(.837,.75,pad),
              (.968,.51,pad),(1.023,.291,pad),(1.05,.11,pad)]][i]:
            p=seg.head.lerp(seg.tail,t)
            stations.append((p,r*radius,r*radius*.925,m))
    def mask(k,index,ink):
        if k<15 and (5<=index<=8 if s==1 else index<=1 or index>=10): return pad
        return ink
    band=loft(b,stations,cloth,n=12,ref=X,shape=.921,mask=mask)
    # Raised abrasion cap over the proximal joint, separated from the flex band.
    n=base.axis.cross(Y)
    if n.length<.002: n=X.copy()
    if s*n.x<0: n.negate()
    n.normalize()
    centre=base.head.lerp(base.tail,.409)+n*.944*radius
    f=frame(base.axis,n.cross(base.axis))
    b.box(centre,(base.length*.499,radius*1.19,.0034),knuckle,.003,.0005,f)
    if not indoor:
        for k in (6,13): seam_loop(b,band,k,.00091,'Tape')
        if j in (0,4):
            b.box(centre+n*.002,(base.length*.31,radius*.29,.0019),'RoleCloth',.00074,0,f)

def palm(layer,s,small):
    w=head(s,'Hand')
    kn=end(s,'Hand')
    axis=(kn-w).normalized()
    n=V((s,0,0))
    width=.927 if small else 1.
    main='Sage' if small else 'Cloud'
    back='Slate' if small else 'Canvas'
    def weights(p):
        t=easing((p-w).dot(axis),-.019,.031)
        return [(name(s,'Forearm'),1-t),(name(s,'Hand'),t)]
    b=Piece(layer,weights)
    rows=[(-.237,.038,.043,'Tape'),(-.09,.04,.045,back),(.024,.038,.044,main),(.213,.034,.048,main),
          (.39,.033,.052,main),(.64,.031,.054,main),(.756,.03,.055,back),
          (.87,.027,.054,back),(.957,.024,.051,back),(1.049,.017,.045,'Tape')]
    def mask(i,j,m):
        if i>=2 and (7<=j<=13 if s==1 else j<4 or j>16): return 'Grip'
        return m
    shell=loft(b,[(w.lerp(kn,t),r*width,h*width,m) for t,r,h,m in rows],main,n=20,ref=X,shape=.811,mask=mask)
    seam_loop(b,shell,3,.00114,'Tape')
    for i in (4,16):
        cord(b,[row[i] for row in shell],.00111,'Tape')
    # Thenar support fills the saddle where the opposable thumb joins the palm.
    p=w.lerp(kn,.49)-n*.019+Y*.031
    oval(b,p,.024,.037,.024,main,side(-s),16,8,.891)
    p=w.lerp(kn,.518)-n*.028
    oval(b,p,.035,.039,.006,'Rubber',side(-s),16,8,.703)
    # Four raised metacarpal channels meet the knuckles.
    c=w.lerp(kn,.809)+n*(.023*width)
    f=frame(Y*s,(-axis).normalized())
    for i in range(4):
        t=(i-1.5)*.022
        p=c+Y*t-Z*(.003*i)+X*s*(.0019-.001*abs(i-1.5))
        oval(b,p,.0105,.017,.0056,'Tape' if small else 'Ceramic',f,12,6,.634)
        if not small:
            for j in (-1,1):
                b.box(p+n*.005+Z*j*.004,(.014,.002,.0017),'Canvas',.00034,.00021,side(s))
    face=side(s)
    p=w.lerp(kn,.436)+n*.031*width
    b.box(p,(.067,.038,.01),'Tape' if small else 'Guard',.006,.0014,face)
    b.box(p+n*.005,(.061,.028,.005),'RoleCloth',.003,.0008,face)
    b.tag('crest1' if s>0 else 'mark6',p+n*.008,.027 if s>0 else .044,.02 if s>0 else .012,face)

def wrist(layer,s,small):
    b=Piece(layer,name(s,'Forearm'))
    w=head(s,'Hand')
    u=(head(s,'Forearm')-w).normalized()
    side_out=V((s*.998,0,.039))
    n=(side_out-u*side_out.dot(u)).normalized()
    f=frame(u.cross(n),u)
    if small:
        b.turn(w,u,[(-.006,.041,'Tape'),(.008,.047,'Slate'),(.021,.048,'Tape'),
              (.033,.051,'RoleCloth'),(.046,.053,'Tape')],'Slate',24)
        ring(b,w+.034*u,u,.052,.006,'Rubber')
    else:
        b.turn(w,u,[(-.011,.045,'Gasket'),(.001,.049,'Guard'),(.008,.057,'Ceramic'),
             (.017,.059,'RolePaint'),(.028,.059,'Metal'),(.034,.059,'Gasket'),(.038,.06,'Guard'),
             (.047,.065,'Shell'),(.066,.066,'Tape'),(.075,.063,'Canvas'),(.083,.061,'Canvas')],'Slate',28)
        for i in range(8):
            t=2*pi*i/8
            axis=n*cos(t)+u.cross(n)*sin(t)
            q=w+axis*.064+u*.055
            b.bolt(q+axis*.003,axis,.0035,'Oxide')
    q=w+n*(.05 if small else .058)+u*.02
    toggle(b,q,f,.04,.025)
    if s>0:
        p=w+n*(.064 if small else .083)+u*.153
        b.box(p,(.069,.116,.039),'Slate' if small else 'Canvas',.008,.0022,f)
        b.box(p+n*.019,(.061,.034,.008),'Tape',.006,.0012,f)
        b.tag('mark0',p+n*.024,.055,.012,f)
        for i in (-1,1):
            b.box(p+n*.021+u*i*.035,(.048,.005,.003),'RoleCloth',.001,.00042,f)
        return
    p=w.lerp(head(s,'Forearm'),.532)+n*(.055 if small else .072)
    b.box(p,(.073,.124,.027),'Guard',.008,.0027,f)
    b.box(p+n*.011,(.076,.117,.026),'Ceramic',.007,.0026,f)
    b.box(p+n*.023,(.069,.108,.013),'Well',.006,.0016,f)
    fasteners(b,p+n*.03,f,.061,.098,.0021)
    b.tag('dial1',local(p,f,0,.011,.0301),.058,.059,f)
    for j in range(3):
        b.box(local(p,f,(j-1)*.018,-.033,.03),(.013,.012,.005),('RolePaint','Guard','Pilot')[j],.0015,.0007,f)

def build():
    for small,layer in [(False,'Gauntlets'),(True,'InnerGloves')]:
        for s in SIDES:
            for j in range(5): digit(layer,s,j,small)
            palm(layer,s,small)
            wrist(layer,s,small)
