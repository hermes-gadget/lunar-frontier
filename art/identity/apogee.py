"""Apogee, original mixed-case display lettering for the lunar field books.

Run with fontTools 4.69.1 and Shapely 2.1.2. All coordinates are in thousandths
of an em. The narrow counters have long flat sides like the milled apertures
on a pressure hatch. The numerals use the same advance for a stable readout.
"""
from pathlib import Path
from string import ascii_lowercase, ascii_uppercase, digits
from fontTools.fontBuilder import FontBuilder
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
from fontTools.pens.ttGlyphPen import TTGlyphPen
from shapely import LineString, Polygon, box, Point
from shapely.ops import unary_union
from shapely.affinity import scale, translate
from shapely.geometry.polygon import orient

from instruments import instruments

OUT = Path(__file__).resolve().parents[2]/"assets/identity/apogee.ttf"
GLYPHS = {}


def arc(start, *nodes):
    pts = [start]
    for node in nodes:
        if len(node) == 2:
            pts.append(node)
            continue
        a, b = pts[-1], node[:2]
        c, d = node[2:4], node[4:]
        for step in range(1, 21):
            t = step / 20
            u = 1 - t
            pts.append(tuple(u**3*a[i] + 3*t*u*u*b[i] + 3*u*t*t*c[i] + t**3*d[i] for i in (0, 1)))
    return pts


def run(*nodes, w=108):
    return LineString(arc(*nodes)).buffer(w*.5, cap_style='flat', join_style='mitre', mitre_limit=2)


def panel(x1, y1, x2, y2, rx, ry):
    # 61% cubic handles give the corners a long shoulder.
    x, y = rx*.39, ry*.39
    return Polygon(arc((x1, y1+ry), (x1,y1+y,x1+x,y1,x1+rx,y1), (x2-rx,y1),
                       (x2-x,y1,x2,y1+y,x2,y1+ry), (x2,y2-ry), (x2,y2-y,x2-x,y2,x2-rx,y2),
                       (x1+rx,y2), (x1+x,y2,x1,y2-y,x1,y2-ry)))


def setglyph(ch, *pieces):
    GLYPHS[ch] = unary_union(pieces).buffer(0)


def flip(geo, w, h):
    return translate(scale(geo, -1, -1, origin=(0, 0)), w, h)


def shoulder(x=0):
    return translate(run((45,339),(45,427,96,490,192,490),(285,490,327,439,327,345),(327,0)),x,0)


def shoulder_bowl():
    return run((51,312),(51,437,108,490,197,490),(287,490,328,439,328,320),
               (328,211),(328,91,284,43,198,43),(103,43,51,98,51,214))


def lower():
    base = box(0,0,110,532)
    asc = box(0,0,110,734)
    point = box(-1,606,111,726)
    setglyph('a',
        run((59,372),(59,456,123,495,205,495),(286,495,339,456,339,367),(339,0),w=104),
        run((340,321),(288,285,213,294,140,269),(82,249,54,217,54,158),(54,78,96,38,172,38),
            (275,38,332,93,335,174),w=95))
    setglyph('b',asc,shoulder_bowl())
    setglyph('c',run((338,344),(338,438,290,490,195,490),(93,490,54,431,54,313),(54,214),
                     (54,97,94,42,195,42),(297,42,338,102,338,191)))
    setglyph('d',flip(GLYPHS['b'],382,532),translate(asc,272,0))
    GLYPHS['d']=GLYPHS['d'].intersection(box(-100,-20,500,750))
    setglyph('e',run((344,167),(338,87,285,41,201,41),(102,41,54,96,54,210),(54,314),
                     (54,436,104,493,200,493),(298,493,344,435,344,319),(344,255),(62,255),w=102))
    # A straight inner sill removes the cusp where the crossbar meets the bowl.
    setglyph('e',GLYPHS['e'].difference(box(94,209,297,355)),box(47,212,395,304))
    setglyph('f',run((112,0),(112,560),(112,654,146,683,233,683),(268,683)),box(0,436,252,532))
    # g shares d's left shoulder and a descending stroke on the right.
    setglyph('g',flip(shoulder_bowl(),382,532),
        run((328,532),(328,-19),(328,-119,283,-163,186,-163),(103,-163,54,-129,49,-53),w=105))
    setglyph('h',asc,shoulder())
    setglyph('i',base,point)
    setglyph('j',point,run((55,532),(55,-69),(55,-143,19,-164,-54,-164),(-77,-164)))
    setglyph('k',asc,run((67,180),(320,532),w=119).intersection(box(0,0,420,532)),
             run((205,344),(383,-30),w=120).intersection(box(0,0,500,532)))
    setglyph('l',asc)
    setglyph('m',base,shoulder(),shoulder(272))
    setglyph('n',base,shoulder())
    setglyph('o',panel(0,-11,400,543,200,212).difference(panel(110,89,290,443,90,115)))
    setglyph('p',box(0,-205,110,532),shoulder_bowl())
    setglyph('q',flip(GLYPHS['b'],382,532))
    setglyph('r',base,run((57,309),(57,427,123,483,226,483),(248,483),w=114))
    setglyph('s',run((316,377),(313,454,270,495,182,495),(105,495,52,457,52,392),
                 (52,243,325,322,325,149),(325,78,276,37,184,37),(95,37,49,86,49,160),w=99))
    setglyph('t',run((107,670),(107,144),(107,74,129,51,201,51),(239,51)),box(0,436,233,532))
    setglyph('u',flip(GLYPHS['n'],382,532))
    setglyph('v',Polygon([(0,532),(118,532),(209,122),(302,532),(419,532),(274,0),(143,0)]))
    setglyph('w',Polygon([(0,532),(110,532),(169,138),(251,532),(363,532),(445,138),
                   (504,532),(613,532),(510,0),(383,0),(307,368),(230,0),(104,0)]))
    setglyph('x',Polygon([(0,0),(126,0),(209,186),(298,0),(425,0),(278,274),
                          (412,532),(291,532),(211,360),(127,532),(5,532),(143,272)]))
    setglyph('y',Polygon([(0,532),(117,532),(215,135),(305,532),(417,532),(269,-33),(162,-33)]),
             run((218,-13),(185,-146,160,-163,71,-163),(31,-163),w=103))
    setglyph('z',Polygon([(7,532),(363,532),(363,443),(127,94),(368,94),(368,0),
                          (0,0),(0,88),(238,438),(7,438)]))


def caps():
    upright = box(0,0,122,716)
    def heavy(*nodes):
        return run(*nodes,w=116)
    setglyph("A",Polygon([(0,0),(127,0),(247,574),(367,0),(496,0),(324,716),(172,716)]),
             box(110,147,386,248))
    setglyph("B",upright,heavy((85,658),(235,658),(336,658,375,616,375,522),
             (375,432,334,374,235,374),(93,374)),heavy((103,374),(245,374),
             (352,374,389,319,389,218),(389,100,343,58,235,58),(95,58)))
    setglyph("C",heavy((398,469),(398,613,350,669,230,669),(110,669,58,609,58,458),(58,259),
             (58,109,110,47,230,47),(352,47,398,108,398,252)))
    setglyph("D",upright,heavy((83,658),(229,658),(351,658,406,589,406,465),(406,251),
             (406,122,354,58,229,58),(86,58)))
    setglyph("E",upright,box(63,0,385,111),box(63,314,346,425),box(63,605,385,716))
    setglyph("F",upright,box(63,293,340,405),box(63,605,380,716))
    setglyph("G",heavy((403,490),(403,615,347,669,230,669),(111,669,58,604,58,467),(58,246),
             (58,104,110,47,225,47),(352,47,403,105,403,237),(403,316),(236,316)),box(346,0,461,331))
    setglyph("H",upright,translate(upright,331,0),box(77,313,385,423))
    setglyph("I",upright)
    setglyph("J",heavy((338,716),(338,203),(338,92,298,47,198,47),(99,47,58,92,58,202),(58,238)))
    setglyph("K",upright,run((61,210),(379,738),w=133).intersection(box(0,0,500,716)),
             run((229,410),(415,-33),w=135).intersection(box(0,0,530,716)))
    setglyph("L",upright,box(60,0,372,113))
    setglyph("M",Polygon([(0,0),(114,0),(110,512),(238,0),(343,0),(470,512),(466,0),(580,0),
                          (580,716),(411,716),(292,213),(170,716),(0,716)]))
    setglyph("N",Polygon([(0,0),(117,0),(114,480),(331,0),(450,0),(450,716),(333,716),
                          (336,246),(124,716),(0,716)]))
    setglyph("O",panel(0,-11,472,727,236,249).difference(panel(121,100,351,616,115,145)))
    setglyph("P",upright,heavy((75,658),(219,658),(339,658,388,596,388,488),
             (388,361,341,306,219,306),(70,306)))
    setglyph("Q",GLYPHS["O"],run((267,220),(454,-45),w=88))
    setglyph("R",GLYPHS["P"],run((230,316),(383,-31),w=137).intersection(box(0,0,500,400)))
    setglyph("S",heavy((373,500),(373,616,319,670,215,670),(116,670,61,625,61,530),
             (61,336,386,423,386,201),(386,97,339,46,222,46),(110,46,58,100,58,218)))
    setglyph("T",box(157,0,279,629),box(0,603,436,716))
    setglyph("U",heavy((58,716),(58,236),(58,93,109,47,225,47),(340,47,391,93,391,236),(391,716)))
    setglyph("V",Polygon([(0,716),(128,716),(245,147),(367,716),(494,716),(318,0),(171,0)]))
    setglyph("W",Polygon([(0,716),(123,716),(190,173),(283,716),(409,716),(503,173),
                          (570,716),(691,716),(568,0),(430,0),(346,492),(258,0),(121,0)]))
    setglyph("X",Polygon([(0,0),(136,0),(236,246),(340,0),(477,0),(302,366),
                          (457,716),(325,716),(236,476),(143,716),(10,716),(169,366)]))
    setglyph("Y",Polygon([(0,716),(136,716),(242,384),(351,716),(485,716),
                          (303,256),(303,0),(181,0),(181,256)]))
    setglyph("Z",Polygon([(10,716),(411,716),(411,610),(145,110),(419,110),
                          (419,0),(0,0),(0,100),(267,606),(10,606)]))


def numerals():
    setglyph('0',panel(0,-11,421,721,210,231).difference(panel(112,93,309,617,98,129)))
    setglyph('1',Polygon([(0,540),(156,712),(254,712),(254,0),(137,0),(137,540),(61,461)]))
    setglyph('2',run((55,480),(55,614,105,667,210,667),(317,667,360,614,360,513),
             (360,347,60,266,60,71),(60,54),(423,54)))
    setglyph('3',run((56,521),(56,621,102,668,202,668),(311,668,356,624,356,526),
             (356,440,303,372,224,372),(135,372)),run((138,372),(228,372),
             (313,372,368,321,368,211),(368,92,321,43,206,43),(105,43,55,94,55,207)))
    setglyph('4',Polygon([(0,172),(0,269),(159,710),(281,710),(117,273),(451,273),(451,172)]),
             box(268,0,379,459))
    setglyph('5',run((389,656),(85,656),(67,347),(90,347),(123,390,167,407,221,407),
             (318,407,363,363,363,245),(363,194),(363,93,315,43,212,43),(100,43,58,98,58,192)))
    setglyph('6',run((359,537),(359,621,312,667,215,667),(104,667,54,603,54,471),(54,206),
             (54,98,105,43,211,43),(315,43,367,94,367,204),(367,242),
             (367,348,321,401,220,401),(131,401,54,342,54,256)))
    setglyph('7',Polygon([(0,710),(401,710),(401,608),(220,0),(96,0),(284,603),(0,603)]))
    setglyph('8',panel(17,321,411,721,197,196).difference(panel(125,423,303,622,89,98)),
             panel(0,-11,428,427,214,206).difference(panel(113,87,315,334,101,118)))
    setglyph('9',flip(GLYPHS['6'],421,710))


def marks():
    setglyph('-',box(0,225,270,323))
    setglyph('+',box(0,225,395,323),box(149,76,247,472))
    setglyph('×',run((0,108),(312,420),w=88),run((0,420),(312,108),w=88))
    setglyph('.',box(0,0,118,128))
    setglyph(',',GLYPHS['.'],Polygon([(21,15),(117,15),(49,-137),(-12,-137)]))
    setglyph(':',GLYPHS['.'],translate(GLYPHS['.'],0,404))
    setglyph('!',GLYPHS['.'],Polygon([(21,202),(99,202),(121,716),(-3,716)]))
    setglyph('?',GLYPHS['.'],run((53,202),(53,251),(53,397,228,368,228,536),
             (228,625,176,668,81,668),(-24,668,-73,617,-73,525)))
    setglyph('(',run((167,776),(19,517,19,130,167,-126),w=105))
    setglyph(')',flip(GLYPHS['('],232,650))
    setglyph('/',run((297,773),(0,-92),w=90))
    setglyph("'",box(0,505,95,726))
    setglyph('°',Point(132,590).buffer(131).difference(Point(132,590).buffer(62)))
    setglyph('%',run((447,699),(47,0),w=79),
             panel(0,384,227,721,113,122).difference(panel(75,454,152,651,38,47)),
             panel(266,-11,493,326,113,122).difference(panel(341,59,418,256,38,47)))
    setglyph('·',Point(0,285).buffer(70))


def main():
    lower()
    caps()
    numerals()
    marks()
    font = FontBuilder(1000, isTTF=True)
    chars = ascii_uppercase + ascii_lowercase + digits + '-+×.,:!?()/\'°%·'
    extra = {ch:mark for ch,mark in instruments(108, 274).items() if ch not in chars}
    GLYPHS.update(extra)
    chars += ''.join(extra)
    def name(c):
        return f'u{ord(c):04X}'
    lookup = {ord(c):name(c) for c in chars}
    lookup[32] = 'space'
    order = ['.notdef','space']+[name(c) for c in chars]
    lookup[0x00A0] = 'space'
    lookup[0x2009] = 'thinspace'
    order.append('thinspace')
    font.setupGlyphOrder(order)
    font.setupCharacterMap(lookup)
    outlines = {k:TTGlyphPen(None).glyph() for k in ['.notdef','space']}
    metrics = {k:(227,0) for k in outlines}
    outlines['thinspace'] = TTGlyphPen(None).glyph()
    metrics['thinspace'] = (166,0)
    for c in chars:
        geo = scale(GLYPHS[c],1.03,1,origin=(0,0)).simplify(.65, preserve_topology=True)
        x0,_,x1,_ = geo.bounds
        width = round(x1-x0)
        side = 43
        if c in 'ilIhmdnpu':side=49
        if c in 'rsyzftJLOoDQScega':side=38
        if c in 'AXYZTVWvxwyzKk':side=21
        if c in '.,':side=40
        left = -22 if c=='j' else side
        advance = width+left+side
        if c in digits:
            advance=510
            left=round((advance-width)*.5)
        pen = TTGlyphPen(None)
        for shape in [geo] if isinstance(geo,Polygon) else geo.geoms:
            shape = orient(shape,sign=-1.)
            for ring in [shape.exterior,*shape.interiors]:
                pts=[(round(x-x0)+left,round(y)) for x,y in list(ring.coords)[:-1]]
                if len(set(pts))<3:continue
                pen.moveTo(pts[0])
                for point in pts[1:]:pen.lineTo(point)
                pen.closePath()
        metrics[name(c)]=(advance,left)
        outlines[name(c)]=pen.glyph()
    font.setupGlyf(outlines)
    font.setupHorizontalMetrics(metrics)
    font.setupHorizontalHeader(ascent=806,descent=-234)
    font.setupNameTable({'familyName':'LF Apogee','styleName':'Regular','fullName':'LF Apogee',
        'psName':'LF-Apogee','version':'Version 1.00','uniqueFontIdentifier':'LF_Apogee_1.0'})
    font.setupOS2(sTypoAscender=806,sTypoDescender=-234,usWinAscent=806,usWinDescent=234,
                  sxHeight=532,sCapHeight=716,usWeightClass=670,usWidthClass=4)
    font.setupPost()
    pairs = {('ATVWY','AVWYT'):-42,('TRYVW','aoecdgqsuz'):-30,('P','aeoA'):-29,
             ('L','TQVYW'):-42,('FA','A'):-26,('kr','eo'):-10,('TOY','.,'):-45,
             ('VYA','COG'):-19,('W','A'):-25,('ry','.,'):-33,('f','i'):-7}
    kern = {(a,b):v for (one,two),v in pairs.items() for a in one for b in two if a!=b}
    addOpenTypeFeaturesFromString(font.font,"feature kern {\n" + "".join(
        f"pos {name(a)} {name(b)} {v};\n" for (a,b),v in kern.items())+"} kern;")
    font.font.recalcTimestamp=False
    font.font['head'].created=font.font['head'].modified=3786912000
    font.save(OUT)


if __name__ == '__main__':
    main()
