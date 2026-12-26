"""Original single-stroke engraving face and signage for the S6 instrument stack."""
import geometry as g
from geometry import V,X,Y,Z,poly,frame
from math import sin,cos,pi,tau

# Grid runs left to right from (0,0) to (4,6). Paths are separate laser passes.
GLYPHS = {
    'A': '000516364540 0242',
    'B': '00063645443303 3342413000',
    'C': '4536160501103041',
    'D': '00063645413000',
    'E': '46060040 0333',
    'F': '000646 0333',
    'G': '451605011030414323',
    'H': '0006 4046 0343',
    'I': '0040 2026 0646',
    'J': '164641301001',
    'K': '0006 460240',
    'L': '060040',
    'M': '0006234640',
    'N': '00064046',
    'O': '103041453616050110',
    'P': '00063645443303',
    'Q': '103041453616050110 2240',
    'R': '00063645443303 2340',
    'S': '453616050413334241301001',
    'T': '0646 2620',
    'U': '060110304146',
    'V': '062046',
    'W': '0610233046',
    'X': '0640 0046',
    'Y': '062346 2320',
    'Z': '06460040',
    '0': '103041453616050110 0135',
    '1': '052620 0040',
    '2': '05163645443312010040',
    '3': '063645443342413000 3323',
    '4': '3630 360242',
    '5': '4606033342413000',
    '6': '36160501103041423303',
    '7': '064610',
    '8': '103041423313020110 1304051636454433',
    '9': '404536160504133343',
    '.': '2021',
    ':': '2122 2425',
    '-': '0343',
    '+': '0343 2125',
    '/': '0046',
    '>': '064300',
    '<': '460340',
    '|': '2620',
    '=': '0242 0444',
    '_': '0040',
    '!': '2622 2120',
    '%': '0046 0616150506 3040413130',
    ' ': '',
}


def ink(p,n,w,h,mat,up=None):
    x,y,n=frame(n,up)
    p=V(p)
    a,b=x*(w/2),y*(h/2)
    poly([p-a-b,p+a-b,p+a+b,p-a+b],mat)


def text(p,n,string,h,mat='Graphite',up=None,weight=.113,tracking=1.89,slashed_zero=True):
    x,y,n=frame(n,up)
    p=V(p)
    wscale=.91
    spacing=(4+tracking)*h/6*wscale
    string=string.upper()
    start=p-x*(spacing*(len(string)-1)*.5+2*wscale*h/6)-y*h*.5
    radius=h*weight*.5
    for i,ch in enumerate(string):
        # Reuse the closed zero outline without the slash for large, heavy
        # exterior fleet numbers. The cockpit readouts retain a slashed zero.
        glyph=GLYPHS['O'] if ch=='0' and not slashed_zero else GLYPHS.get(ch,"")
        for path in glyph.split():
            points=[start+x*(spacing*i+int(a)*h*wscale/6)+y*(int(b)*h/6)
                    for a,b in zip(path[::2],path[1::2])]
            for a,b in zip(points,points[1:]):
                direction=(b-a).normalized()
                v=n.cross(direction)*radius
                a=a-direction*radius*.58
                b=b+direction*radius*.58
                # One layer per stroke. These are opaque decals, with no alpha overdraw.
                poly((a-v,b-v,b+v,a+v),mat)


def hazard(p,n,w,h,count,mat='Graphite',up=None):
    x,y,n=frame(n,up)
    for i in range(count):
        a=V(p)+x*w*((i+.22)/count-.5)
        v=(x*w*.20/count)
        d=y*h*.5+x*w*.18/count
        poly((a-v-d,a+v-d,a+v+d,a-v+d),mat)


def code(p,n,w,h,mat='Graphite',up=None):
    x,y,n=frame(n,up)
    digits=(2,1,3,1,1,2,2,1,1,2,1,2,3,2,1,1,3)
    a=V(p)-x*w*.5
    u=w/(sum(digits)+len(digits))
    for i,d in enumerate(digits):
        ink(a+x*d*u*.5,n,u*d,h*(.87 if i%4 else 1),mat,up)
        a+=x*(d+1)*u


def mark(p,n,h,mat,up=None):
    """Twin lifting arcs inset into the main flight badge."""
    x,y,n=frame(n,up)
    p=V(p)
    for s in (-1,1):
        poly([p+x*a*h*s+y*b*h for a,b in
              [(.04,.51),(.48,-.44),(.115,-.23)]],mat,n)
        poly([p+x*a*h*s+y*b*h for a,b in
              [(.087,-.29),(.31,-.43),(.087,-.50)]],mat,n)
