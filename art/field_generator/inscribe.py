"""Vector marks and calibration scale for the survey-era Helios enclosure."""
from pathlib import Path
from math import cos, sin, radians
import json
from PIL import Image, ImageFont, ImageDraw

ROOT = Path(__file__).resolve().parent
OUT = ROOT / 'maps'
TYPE = ROOT.parents[1] / 'assets/identity/transit.ttf'
PAPER, INK, HOT = '#f0efda', '#111c26', '#ffad37'
N = 1536
atlas = Image.new('RGBA', (N, N))
labels = {}


def paste(key, tile, x, y):
    w, h = tile.size
    assert 6 <= x and x + w <= N - 6 and 6 <= y and y + h <= N - 6
    assert atlas.crop((x-5, y-5, x+w+5, y+h+5)).getbbox() is None
    atlas.paste(tile, (x, y))
    labels[key] = [x/N, 1-(y+h)/N, (x+w)/N, 1-y/N]


def word(title, w, h, color, transit=False):
    name = TYPE if transit else '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
    font = ImageFont.truetype(str(name), 163)
    img = Image.new('RGBA', (len(title)*196+64, 251))
    ImageDraw.Draw(img).text((5, 4), title, font=font, fill=color, anchor='lt')
    return img.crop(img.getbbox()).resize((w, h), Image.Resampling.LANCZOS)


def band(key, title, x, y, alert=False):
    img = Image.new('RGBA', (458, 81), HOT if alert else INK)
    tag = word(title, min(len(title)*35, 418), 45, INK if alert else PAPER, True)
    img.alpha_composite(tag, ((458-tag.width)//2, 18))
    paste(key, img, x, y)


def logo():
    # The split wing used on Snipe, Plover and Kite is the old survey crest.
    img = Image.new('RGBA', (350, 350))
    d = ImageDraw.Draw(img)
    d.arc((27, 51, 323, 314), 26, 154, fill=INK, width=17)
    d.ellipse((145, 31, 205, 91), fill='#ea621d')
    for side in (-1, 1):
        for dy in (0, 64):
            d.polygon([(175+side*x, y+dy) for x, y in [(8, 104), (170, 25), (125, 85), (8, 155)]], fill=INK)
    d.polygon([(175, 208), (199, 258), (175, 349), (151, 258)], fill='#ea621d')
    paste('wing', img, 18, 1133)


def dial():
    # Calibration points are symbols, deliberately without engineering units.
    img = Image.new('RGBA', (598, 598))
    d = ImageDraw.Draw(img)
    d.ellipse((0, 0, 597, 597), fill='#152330')
    for start, end, ink in [(147, 210, PAPER), (213, 310, HOT), (313, 393, '#fb6b23')]:
        d.arc((36, 36, 562, 562), start, end, fill=ink, width=18)
    for i in range(33):
        a = radians(147 + 246*i/32)
        r = 176 if i % 4 == 0 else 213
        d.line((299+r*cos(a), 299+r*sin(a), 299+230*cos(a), 299+230*sin(a)),
               fill=PAPER, width=10 if i % 4 == 0 else 5)
    img.alpha_composite(word('THERMAL', 280, 55, HOT, True), (159, 408))
    img.alpha_composite(word('STATUS', 181, 31, PAPER, True), (208, 486))
    paste('dial', img, 910, 886)


def serial():
    img = Image.new('RGBA', (460, 182), PAPER)
    d = ImageDraw.Draw(img)
    d.rectangle((5, 5, 454, 176), outline=INK, width=4)
    img.alpha_composite(word('R04', 141, 65, INK), (23, 20))
    x = 185
    for w in (4, 2, 5, 2, 7, 4, 9, 8, 3, 9, 7, 12, 9, 4, 13, 14, 6, 11, 4, 4, 9, 10):
        d.rectangle((x, 17, x+w, 88), fill=INK)
        x += w + 4
    img.alpha_composite(word('LR SURVEY  /  RESERVE', 410, 41, INK, True), (25, 113))
    paste('serial', img, 406, 1166)


def create():
    for j, tint in enumerate((INK, PAPER)):
        suffix = '' if j == 0 else 'w'
        paste('code'+suffix, word('R04', 408, 161, tint), 16, 15+j*206)
        paste('name'+suffix, word('HELIOS', 978, 166, tint, True), 476, 15+j*206)
        paste('watts'+suffix, word('350 W', 603, 142, tint), 18+732*j, 421)
    for i, (key, name) in enumerate([('pwr', 'DC OUT'), ('grid', 'OUTPUT'), ('closed', 'SEALED'),
                                    ('heat', 'HOT SURFACE'), ('step', 'NO STEP'), ('stay', 'KEEP CLEAR'),
                                    ('survey', 'SURVEY'), ('bank', 'RESERVE'), ('service', 'SERVICE')]):
        band(key, name, (16, 516, 1016)[i % 3], 588 + 95*(i//3), i in (3, 4, 5))
    paste('heritage', word('LUNAR SURVEY', 829, 101, INK, True), 23, 897)
    paste('field', word('FIELD GENERATOR', 816, 71, PAPER, True), 23, 1038)
    logo()
    dial()
    serial()
    calibration = Image.new('RGBA', (448, 58))
    ticks = ImageDraw.Draw(calibration)
    for i in range(7):
        x = 32 + i*64
        ticks.line((x, 0, x, 16), fill=PAPER, width=4)
        if i % 3 == 0:
            v = str((i+1)*50)
            w = 20*len(v)
            calibration.alpha_composite(word(v, w, 31, PAPER), (x-w//2, 23))
    paste('index', calibration, 412, 1409)
    OUT.mkdir(exist_ok=True)
    atlas.save(OUT / 'helios_plates.png')
    (OUT / 'helios_plates.json').write_text(json.dumps(labels, indent=1)+'\n')


if __name__ == '__main__':
    create()
