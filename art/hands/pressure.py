"""Close-up Traverse EVA finger shells, stitched flexible saddles and grip faces."""
from handkit import *


def finger(s, j):
    # The knuckle axes come from the full pressure suit. Keep the contact
    # surface of each fingertip at its established distance from Echo's grip.
    digit=DIGITS[j]
    keys=[name(s,digit+str(i)) for i in (1,2,3)]
    stems=[joints[k] for k in keys]
    root=stems[0]
    radius=(.0131,.01315,.0128,.0117,.0168)[j]

    def mix(p):
        a=easing((p-root.head).dot(root.axis),-.009,.012)
        b=easing((p-stems[1].head).dot(stems[1].axis),-.009,.009)
        c=easing((p-stems[2].head).dot(stems[2].axis),-.007,.007)
        return [(name(s,'Hand'),1-a),(keys[0],a-b),(keys[1],b-c),(keys[2],c)]

    # Pleats follow the fold axis and taper back to the rubber palm. The
    # thumb gets a broader heel than the three middle metacarpals.
    profile=[
        [(-.243,.73,'Cloud'),(-.081,.965,'Canvas'),(.045,1.06,'Cloud'),
         (.142,1.054,'Cloud'),(.24,1.025,'Cloud'),(.481,.979,'Cloud'),
         (.613,.957,'Canvas'),(.705,1.012,'Canvas'),(.773,.926,'Tape'),
         (.833,.996,'Tape'),(.899,1.043,'Canvas'),(.953,1.027,'Rubber')],
        [(.052,.954,'Tape'),(.157,1.023,'Cloud'),(.243,.972,'Cloud'),
         (.346,.987,'Cloud'),(.438,.952,'Canvas'),(.568,.962,'Canvas'),
         (.638,.901,'Tape'),(.731,.949,'Tape'),(.858,.928,'Rubber'),
         (.974,.905,'Gasket')],
        [(.094,.882,'Rubber'),(.153,.894,'Tape'),(.26,.897,'Grip'),
         (.479,.875,'Grip'),(.663,.829,'Grip'),(.802,.775,'Grip'),
         (.889,.674,'Grip'),(.963,.521,'Grip'),(1.025,.288,'Grip'),
         (1.053,.102,'Grip')]]
    rings=[]
    for stem,part in zip(stems,profile):
        for t,r,cloth in part:
            rings.append((stem.head.lerp(stem.tail,t),r*radius,r*radius*.925,cloth))

    def pleat(row,a,p,datum,spoke,axis):
        d=max(0.,cos(a)*s)
        if row<2 or row>=23 or d<.001:
            return p
        sway=(.00077*sin(2*a+.76*j+.52*row)+.00032*sin(5*a-.48*row))*d
        crease=(.00030*sin(4*a+.82*j+.91*row)+.00019*sin(3*a-.63*row))*d
        return p+axis*sway+spoke.normalized()*crease

    def weave(i,k,color):
        # The rubberised inset curves over the index pad. Its seam stays
        # outside the working face so a closed hand can still wrap a handle.
        side=cos(2*pi*(k+.5)/18.)*s
        if i<23 and side<(-.30 if i<15 else -.11):
            return 'Grip' if i<18 else 'Rubber'
        return color

    skin=Piece('Gauntlets',mix)
    shell=loft(skin,rings,'Cloud',18,ref=X,shape=.915,warp=pleat,mask=weave)
    # Fine double-welt between the upper and lower sections. Keep the palmar
    # half flush. The thumb and index have a short contrasting bar tack.
    center=0 if s>0 else 9
    for row,colour in ((8,'Tape'),(21,'Gasket')):
        path=[shell[row][(center+k)%18] for k in range(-5,6)]
        cord(skin,path,.00077,colour,5)
    if j in (0,4):
        for k in (-1,1):
            path=[shell[i][(center+4*k)%18] for i in range(3,19)]
            cord(skin,path,.00063,'Tape',5)
            seam=[p+(p-rings[i][0]).normalized()*.00049 for i,p in enumerate(path,3)]
            stitches(skin,seam,'Dyneema',.00036,.0042)

    # Cushioned dorsal guard. A compound curve beds the cap in the cloth.
    # Across the guard run a pair of dark channels and a raised keyed tab.
    normal=cross_section(root.axis,X*s)[0]
    cross=root.axis.cross(normal)
    along=root.axis
    guard=Piece('Gauntlets',keys[0])
    def crest(t,angle,h):
        r=radius*(1.05-.13*t)
        return root.head+along*(root.length*t)+(normal*cos(angle)+cross*sin(angle))*(r+h)
    rings=[]
    for t,height,width,color in [(.107,.00036,.32,'Tape'),(.159,.00129,.53,'Tape'),
            (.21,.00188,.59,'Canvas'),(.284,.00201,.62,'Cloud'),
            (.54,.00214,.60,'Cloud'),(.603,.00173,.54,'Canvas'),
            (.66,.0011,.39,'Tape'),(.686,.0003,.28,'Tape')]:
        p=root.head+along*(root.length*t)+normal*(radius*(.946-.121*t)-.0006)
        rings.append((p,radius*width,.00184+height,color,.72))
    loft(guard,rings,'Canvas',n=12,ref=cross)
    for t in (.31,.492):
        cord(guard,[crest(t,k*.139,.00152) for k in range(-3,4)],.00057,
             'Tape' if j!=4 else 'RoleCloth',5)
    if j in (0,4):
        pad=Piece('Gauntlets',keys[1])
        seg=stems[1]
        normal=cross_section(seg.axis,X*s)[0]
        f=frame(seg.axis,normal.cross(seg.axis))
        p=seg.head.lerp(seg.tail,.413)+normal*(radius*.955)
        oval(pad,p,.0068,.0071,.00186,'Guard',f,12,6,.69)
        pad.box(p+normal*.00185,(.0081,.0037,.0011),'RoleCloth',.0011,.0002,f)
    # Molded grip bars deliberately follow the pad surface, perpendicular
    # to the grasp. Leave the reader-side load patch uninterrupted.
    if s>0:
        for i in (24,26,27):
            pts=[shell[i][(center+9+k)%18] for k in range(-3,4)]
            cord(skin,pts,.00057,'Rubber',5)


def saddle(s):
    """Shaped metacarpal reinforcement down the thumb saddle."""
    joint=joints[name(s,'Hand')]
    b=Piece('Gauntlets',name(s,'Hand'))
    r,v=cross_section(joint.axis,X*s)
    v*=-s
    def pt(t,a,d):
        # Soft rectangular gauge follows the cuff-to-knuckle expansion.
        w=.034-.004*t-.009*max(0.,(t-.72)/.29)
        h=.045+.009*sin(t*2.28)
        def f(c): return copysign(abs(c)**.811,c)
        return joint.head.lerp(joint.tail,t)+r*f(cos(a))*(w+d)+v*f(sin(a))*(h+d)
    # Woven gusset strips stop just short of the independent index finger.
    # Slim parallel stitching resolves in close inspection, without a light.
    for k in (-1,1):
        for off in (0,.081):
            path=[pt(.225+.042*j,k*(.791+off+.068*sin(.52*j)),.0008) for j in range(15)]
            cord(b,path,.00108,'Canvas' if off else 'Tape',5)
            if not off:
                seam=[pt(.225+.042*j,k*(.791+.068*sin(.52*j)),.00155) for j in range(15)]
                stitches(b,seam,'Dyneema',.00066,.0053)
    for k in range(4):
        t=.282+.086*k
        path=[pt(t+.031*sin(i*.67),.982+i*.061,.0010) for i in range(6)]
        cord(b,path,.00079,'Tape' if k==0 else 'Canvas',5)
