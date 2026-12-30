"""Draw Meridian, an original face for flight decks and the mission patch.

All coordinates describe pen centrelines in the 700-unit cap height. Fillets
are evaluated along the hand-drawn contours before expanding the strokes.
"""
from pathlib import Path
from math import hypot
from string import ascii_uppercase, digits

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from shapely.geometry import LineString, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

from instruments import instruments

OUT = Path(__file__).resolve().parents[2]/'assets/identity'
OUT.mkdir(parents=True, exist_ok=True)


def rounded(points, radii):
    result = []
    for i, (x, y) in enumerate(points):
        if i == 0 or i == len(points)-1 or not radii.get(i, 0):
            result.append((x, y))
            continue
        r = radii[i]

        def meet(p):
            dx, dy = p[0]-x, p[1]-y
            size = min(.96, r/hypot(dx, dy))
            return x+size*dx, y+size*dy

        a, b = meet(points[i-1]), meet(points[i+1])
        for n in range(15):
            t = n/14
            u = 1-t
            result.append((a[0]*u*u+2*x*t*u+b[0]*t*t, a[1]*u*u+2*y*t*u+b[1]*t*t))
    return result


def glyph(ch, thick):
    pens = []
    half = thick/2
    lo, hi = half, 700-half
    mid = 350

    def stroke(*pts, rounds=None, factor=1.):
        path = rounded(pts, rounds or {})
        pens.append(LineString(path).buffer(half*factor, cap_style='flat',join_style='mitre',mitre_limit=2.4))

    def vert(x, y0=0, y1=700):
        stroke((x, y0), (x, y1))

    def bar(y, x0, x1):
        stroke((x0,y),(x1,y))

    def loop(w, r=161, base=lo-8, top=hi+8):
        stroke((0,mid),(0,top),(w,top),(w,base),(0,base),(0,mid),
               rounds={1:r,2:r,3:r,4:r})

    if ch == 'A':
        stroke((-10,-31),(224,hi),(293,hi),(527,-31))
        bar(221,64,450)
    elif ch == 'B':
        vert(0)
        stroke((0,hi),(440,hi),(440,367),(0,367),rounds={1:133,2:126})
        stroke((0,367),(468,367),(468,lo),(0,lo),rounds={1:144,2:138})
    elif ch == 'C':
        stroke((484,475),(484,hi+7),(0,hi+7),(0,lo-7),(484,lo-7),(484,215),
               rounds={1:162,2:170,3:170,4:157})
    elif ch == 'D':
        vert(0)
        stroke((0,hi),(480,hi),(480,lo),(0,lo),rounds={1:199,2:199})
    elif ch in 'EF':
        vert(0)
        bar(hi,0,473)
        bar(365,0,399)
        if ch == 'E':
            bar(lo,0,473)
    elif ch == 'G':
        stroke((501,499),(501,hi+7),(0,hi+7),(0,lo-7),(501,lo-7),(501,328),(267,328),
               rounds={1:149,2:171,3:170,4:152})
    elif ch == 'H':
        vert(0)
        bar(358,0,474)
        vert(474)
    elif ch == 'I':
        vert(0)
    elif ch == 'J':
        stroke((0,199),(0,lo-9),(407,lo-9),(407,700),rounds={1:135,2:149})
    elif ch == 'K':
        vert(0)
        stroke((5,245),(456,702))
        stroke((164,409),(476,-8))
    elif ch == 'L':
        vert(0)
        bar(lo,0,441)
    elif ch == 'M':
        stroke((0,0),(0,hi),(39,hi),(307,198),(337,198),(602,hi),(641,hi),(641,0))
    elif ch == 'N':
        stroke((0,0),(0,hi),(37,hi),(457,lo),(494,lo),(494,700))
    elif ch in 'OQ':
        loop(510,180)
        if ch=='Q':
            stroke((324,217),(578,-38), factor=.87)
    elif ch in 'PR':
        vert(0)
        stroke((0,hi),(458,hi),(458,296),(0,296),rounds={1:143,2:130})
        if ch=='R':
            stroke((257,302),(480,-18))
    elif ch in 'S5':
        if ch=='S':
            stroke((444,492),(444,hi+7),(0,hi+7),(0,362),(461,345),(461,lo-7),(0,lo-7),(0,205),
               rounds={1:134,2:134,3:121,4:128,5:137,6:133})
        else:
            stroke((448,hi),(22,hi),(16,371),(421,371),(421,lo-7),(0,lo-7),(0,173),
                   rounds={3:130,4:136,5:117})
    elif ch == 'T':
        vert(236,0,hi)
        bar(hi,-44,517)
    elif ch == 'U':
        stroke((0,700),(0,lo-7),(485,lo-7),(485,700),rounds={1:176,2:176})
    elif ch == 'V':
        stroke((-12,731),(225,lo),(292,lo),(529,731))
    elif ch == 'W':
        stroke((0,720),(144,lo),(194,lo),(367,528),(404,528),(584,lo),(632,lo),(776,720))
    elif ch == 'X':
        stroke((-12,-25),(471,725))
        stroke((-12,725),(471,-25))
    elif ch == 'Y':
        stroke((-16,726),(219,349),(258,349),(493,726))
        vert(239,0,353)
    elif ch == 'Z':
        stroke((-35,hi),(451,hi),(451,hi-4),(0,lo+4),(0,lo),(495,lo))
    elif ch == '0':
        loop(426)
        stroke((52,116),(374,584),factor=.56)
    elif ch == '1':
        stroke((0,507),(205,hi),(240,hi),(240,0))
    elif ch == '2':
        stroke((0,466),(0,hi+7),(419,hi+7),(419,418),(0,208),(0,lo),(476,lo),
               rounds={1:139,2:145,3:102,4:84})
    elif ch == '3':
        stroke((0,491),(0,hi+7),(401,hi+7),(401,363),(153,363),rounds={1:139,2:139,3:120})
        stroke((153,363),(420,363),(420,lo-7),(0,lo-7),(0,198),rounds={1:127,2:140,3:136})
    elif ch == '4':
        stroke((347,0),(347,hi),(282,hi),(-5,236),(-5,216),(491,216))
    elif ch == '6':
        stroke((413,529),(413,hi+7),(0,hi+7),(0,lo-7),(427,lo-7),(427,365),(0,365),
               rounds={1:117,2:149,3:149,4:146,5:131})
    elif ch == '7':
        stroke((0,hi),(463,hi),(463,627),(118,-21))
    elif ch == '8':
        loop(416,131,lo-7,358)
        loop(385,131,358,hi+7)
    elif ch == '9':
        stroke((12,170),(12,lo-7),(427,lo-7),(427,hi+7),(0,hi+7),(0,342),(427,342),
               rounds={1:117,2:149,3:149,4:146,5:131})
    elif ch == '.':
        pens.append(box(0,0,thick,thick))
    elif ch == ':':
        for y in (96,437):
            pens.append(box(0,y,thick,y+thick))
    elif ch == '-': bar(313,0,320)
    elif ch == '+':
        bar(334,0,430)
        vert(215,119,549)
    elif ch == '/': stroke((0,-65),(286,754),factor=.73)
    elif ch == '%':
        stroke((56,-35),(521,735),factor=.59)
        for x,y in [(0,514),(361,172)]:
            stroke((x,y),(x,y+108),(x+197,y+108),(x+197,y-108),(x,y-108),(x,y),
                   rounds={1:78,2:78,3:78,4:78},factor=.53)
    else:
        return box(0,0,435,700).difference(box(58,58,377,642))
    contour = unary_union(pens)
    if ch in 'AKRVWXYZ17':
        contour = contour.intersection(box(-300,0,1100,700))
    return contour.simplify(.3)


def create(face, weight, track, squeeze):
    font = FontBuilder(1000,isTTF=True)
    alphabet = ascii_uppercase+digits+'.:-+/%'
    extra = {ch:mark for ch,mark in instruments(weight, 334).items() if ch not in alphabet}
    alphabet += ''.join(extra)
    lookup = {ord(c):f'u{ord(c):04X}' for c in alphabet}
    lookup.update({ord(c.lower()):lookup[ord(c)] for c in ascii_uppercase})
    lookup[32]='space'
    order = ['.notdef','space']+[lookup[ord(c)] for c in alphabet]
    lookup[0x00A0] = 'space'
    lookup[0x2009] = 'thinspace'
    order.append('thinspace')
    font.setupGlyphOrder(order)
    font.setupCharacterMap(lookup)
    outlines, metrics = {}, {}
    for name in order:
        pen = TTGlyphPen(None)
        metric = (166 if name=='thinspace' else 329,0)
        if name not in ('space', 'thinspace'):
            ch = chr(int(name[1:],16)) if name.startswith('u') else '.notdef'
            geo = extra[ch].simplify(.3) if ch in extra else glyph(ch, weight)
            x0,_,x1,_ = geo.bounds
            w = round((x1-x0)*squeeze)
            mono = 654*squeeze if ch in digits else 0.
            pad = max(track, round((mono-w)/2))
            metric = (w+2*pad, pad)
            for shape in ([geo] if isinstance(geo,Polygon) else geo.geoms):
                shape = orient(shape,sign=-1.)
                for ring in [shape.exterior,*shape.interiors]:
                    pts = [(round((x-x0)*squeeze)+pad,round(y)) for x,y in list(ring.coords)[:-1]]
                    if len(set(pts))<3: continue
                    pen.moveTo(pts[0])
                    for pt in pts[1:]:
                        pen.lineTo(pt)
                    pen.closePath()
        metrics[name] = metric
        outlines[name] = pen.glyph()
    font.setupGlyf(outlines)
    font.setupHorizontalMetrics(metrics)
    font.setupHorizontalHeader(ascent=836,descent=-164)
    font.setupNameTable({'familyName':'LF '+face,'styleName':'Regular','fullName':'LF '+face,
            'psName':'LF-'+face,'version':'Version 1.00','uniqueFontIdentifier':'Frontier_'+face+'_1'})
    font.setupOS2(sTypoAscender=836,sTypoDescender=-164,usWinAscent=836,usWinDescent=164,sCapHeight=700)
    font.setupPost()
    font.setupMaxp()
    font.font.recalcTimestamp = False
    font.font['head'].created = font.font['head'].modified = 3857414320
    font.save(str(OUT/(face.lower()+'.ttf')))


if __name__=='__main__':
    create('Meridian',114,51,1.07)
    create('Transit',91,55,.85)
