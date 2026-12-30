"""Original panel marks shared by the three LF typefaces.

All paths are in the same 1000-unit grid as the letters. The caller supplies
the stroke and operator axis, then applies the face's own tracking and width.
Existing marks always take precedence. The two spaces map to blank glyphs.
"""
from math import cos, pi, sin

from shapely import LineString, Point, Polygon, box
from shapely.affinity import rotate, scale, translate
from shapely.ops import unary_union


def instruments(weight, axis):
    marks = {}
    stem = max(98, weight)
    thin = stem * .82

    def line(*points, w=stem):
        return LineString(points).buffer(w / 2, cap_style='flat', join_style='mitre', mitre_limit=2)

    def bend(*points, w=stem):
        return LineString(points).buffer(w / 2, cap_style='flat', join_style='round', quad_segs=5)

    def dot(x, y, r):
        return Point(x, y).buffer(r, quad_segs=7)

    def twin(glyph, dx):
        return glyph.union(translate(glyph, dx))

    def pair(keys, right):
        marks[keys[0]] = scale(right, -1, 1)
        marks[keys[1]] = right

    # Flat-ended key legends. Keep the notch of each head open at 11 px.
    # Wider two-headed keys leave a short, distinct bridge between the tips.
    arrow = max(stem, 110)

    def tip(x, y, size):
        return line((x-size, y+size), (x, y), (x-size, y-size), w=arrow)

    def shaft(length, both=False):
        head = tip(length, 0, 226 if both else 252)
        if both:
            head = head.union(scale(head, -1, 1, origin=(length/2, 0)))
        return head.union(box(0, -arrow/2, length, arrow/2))

    horizontal = shaft(752)
    pair('←→', translate(horizontal, 0, 334))
    marks['↔'] = translate(shaft(845, True), 0, 334)
    marks['↑'] = translate(rotate(shaft(622), 90), 0, 350)
    marks['↓'] = scale(marks['↑'], 1, -1, origin=(0, 350))
    marks['↕'] = translate(rotate(shaft(636, True), 90), 0, 350)
    # Parallel shafts stay one pen-width apart and meet the inside of each tip.
    def double(length, both=False):
        head = line((length-258, 258), (length, 0), (length-258, -258), w=94)
        if both:
            head = head.union(scale(head, -1, 1, origin=(length/2, 0)))
        rail = box(102 if both else 0, 59, length-102, 151)
        return unary_union([head, rail, translate(rail, 0, -210)])

    pair('⇐⇒', translate(double(752), 0, 334))
    marks['⇔'] = translate(double(845, True), 0, 334)
    marks['⇑'] = translate(rotate(double(632), 90), 0, 350)
    marks['⇓'] = scale(marks['⇑'], 1, -1, origin=(0, 350))
    marks['⇕'] = translate(rotate(double(647, True), 90), 0, 350)
    pair('↵↳', line((0, 706), (0, 237), (660, 237), w=arrow).union(tip(660, 237, 217)))
    pair('◀▶', Polygon([(0, 22), (0, 646), (546, 334)]))
    pair('‹›', line((0, 106), (210, 334), (0, 562)))
    pair('«»', twin(marks['›'], 268))
    pair('<>', line((0, 88), (444, 334), (0, 580)))
    pair('≤≥', line((0, 192), (438, 402), (0, 612)).union(box(0, -30, 494, 66)))

    # Axis and midpoints follow each face's original plus and middle dot.
    for ch, width in [('–', 475), ('—', 828), ('−', 430)]:
        marks[ch] = box(0, axis-stem/2, width, axis+stem/2)
    lower = translate(marks['−'], 0, -115)
    marks['='] = lower.union(translate(lower, 0, 230))
    marks['±'] = unary_union([box(0, 0, 448, 94), box(0, 345, 448, 445), box(174, 171, 274, 619)])
    marks['×'] = line((0, 140), (388, 528)).union(line((388, 140), (0, 528)))
    marks['·'] = dot(0, axis, 77)
    marks['•'] = dot(0, axis, 143)
    marks['°'] = dot(0, 561, 153).difference(dot(0, 561, 75))
    marks['○'] = dot(0, 334, 317).difference(dot(0, 334, 317-stem))
    marks['▏'] = box(0, -112, 104, 739)
    marks['★'] = Polygon([(r*sin(n*pi/5), 328+r*cos(n*pi/5))
                          for n, r in enumerate([398, 181] * 5)])
    marks['⚡'] = Polygon([(181, 736), (431, 736), (256, 429), (483, 429),
                          (114, -83), (192, 235), (0, 235)])
    marks['Δ'] = Polygon([(0, 0), (630, 0), (380, 700), (250, 700)],
                          [[(155, 105), (475, 105), (315, 544)]])
    loop = [(371, 334), (210, 511), (96, 511), (24, 435), (24, 233), (96, 157), (210, 157),
            (532, 511), (646, 511), (718, 435), (718, 233), (646, 157), (532, 157), (371, 334)]
    marks['∞'] = bend(*loop)

    # Small raised and lowered numerals use fewer strokes than full-size figures.
    two = bend((0, 286), (0, 326), (54, 375), (198, 375), (241, 332), (241, 243),
               (0, 84), (0, 0), (296, 0), w=thin)
    three = bend((0, 287), (0, 326), (51, 375), (196, 375), (242, 330), (242, 232),
                 (197, 188), (95, 188), (201, 188), (252, 144), (252, 49),
                 (201, 0), (51, 0), (0, 48), (0, 87), w=thin)
    marks['₂'] = translate(two, 0, -117)
    marks['²'] = translate(two, 0, 304)
    marks['³'] = translate(three, 0, 304)
    marks['½'] = unary_union([line((0, 557), (125, 680), (125, 285), w=thin),
                              line((100, -22), (506, 716), w=thin), translate(two, 482, 30)])

    # Square stops and milled quotation marks.
    dot_size = max(weight, 112)
    stop = box(0, 0, dot_size, dot_size)
    comma = stop.union(Polygon([(20, 16), (dot_size, 16), (45, -139), (-20, -139)]))
    marks[','] = comma
    marks[';'] = comma.union(translate(stop, 0, 438))
    marks['…'] = unary_union([translate(stop, n * 226) for n in range(3)])
    marks['’'] = translate(comma, 0, 588)
    marks['‘'] = rotate(marks['’'], 180)
    marks['“'] = twin(marks['‘'], 207)
    marks['”'] = twin(marks['’'], 207)
    marks["'"] = box(0, 492, stem, 712)
    marks['"'] = twin(marks["'"], 202)
    marks['`'] = line((0, 730), (150, 548))
    marks['!'] = stop.union(Polygon([(20, 214), (dot_size-20, 214),
                                     (dot_size+4, 700), (-4, 700)]))
    marks['?'] = translate(stop, 142).union(bend((0, 469), (0, 565), (86, 652), (292, 652),
                                                 (388, 565), (388, 448), (198, 304), (198, 214)))
    pair('()', bend((0, 766), (95, 601), (139, 421), (139, 220), (95, 36), (0, -109)))
    pair('[]', line((0, 725), (190, 725), (190, -92), (0, -92)))
    pair('{}', bend((0, 725), (95, 725), (156, 664), (156, 418), (253, 317),
                    (156, 216), (156, -31), (95, -92), (0, -92)))
    marks['|'] = box(0, -108, stem, 729)
    marks['_'] = box(0, -128, 515, -33)
    marks['\\'] = line((0, 754), (286, -65), w=thin)
    marks['^'] = line((0, 370), (216, 659), (432, 370))
    marks['~'] = bend((0, 260), (82, 383), (164, 383), (345, 285), (427, 285), (509, 408))
    star = line((0, 258), (0, 734), w=thin)
    marks['*'] = unary_union([rotate(star, a) for a in (0, 60, 120)])
    marks['#'] = unary_union([twin(line((0, 0), (111, 700), w=thin), 233),
                              box(-102, 193, 437, 284), box(-72, 425, 467, 516)])
    marks['$'] = bend((420, 484), (420, 542), (345, 613), (74, 613), (0, 542), (0, 450),
                      (59, 393), (348, 310), (420, 240), (420, 154), (345, 82),
                      (74, 82), (0, 153), (0, 222)).union(box(169, -59, 251, 757))
    marks['&'] = bend((519, 372), (311, 65), (245, 44), (88, 44), (0, 136), (0, 245),
                      (317, 476), (331, 569), (259, 651), (111, 651), (47, 576), (47, 462), (540, 0))
    marks['@'] = bend((563, 34), (186, 34), (6, 213), (6, 471), (186, 650), (507, 650),
                      (661, 492), (661, 302), (582, 227), (478, 227), (478, 507), w=thin).union(
                      dot(351, 356, 166).difference(dot(351, 356, 83)))
    marks['π'] = unary_union([box(0, 431, 509, 532), line((138, 484), (109, 0)),
                              bend((384, 484), (384, 97), (429, 49), (506, 49))])
    section = bend((399, 547), (340, 648), (123, 648), (51, 591), (51, 494),
                   (421, 287), (421, 196), (339, 123), w=thin)
    marks['§'] = section.union(rotate(section, 180, origin=(236, 300)))
    return marks
