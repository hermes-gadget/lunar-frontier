"""Iris reflector registration, instrument faces and equipment stencils."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import json

ROOT = Path(__file__).resolve().parent
OUT = ROOT/'maps'
TYPE = ROOT.parents[1]/'assets/identity/transit.ttf'
SANS = Path('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf')
PAPER, INK = '#fff5df', '#14222b'
HOT, LOCK, RED = '#ffb344', '#7af0df', '#ff7128'
N = 1536
sheet = Image.new('RGBA',(N,N))
labels = {}


def place(key, tile, x, y):
    w,h = tile.size
    assert 6 <= x and x+w <= N-6 and 6 <= y and y+h <= N-6
    assert sheet.crop((x-5,y-5,x+w+5,y+h+5)).getbbox() is None
    sheet.paste(tile,(x,y))
    labels[key]=[x/N,1-(y+h)/N,(x+w)/N,1-y/N]


def line(text, w, h, color, transit=False):
    f = ImageFont.truetype(str(TYPE if transit else SANS),160)
    g = Image.new('RGBA',(188*len(text)+42,226))
    ImageDraw.Draw(g).text((3,3),text,fill=color,font=f,anchor='lt')
    return g.crop(g.getbbox()).resize((w,h),Image.Resampling.LANCZOS)


def crest(color):
    # Folded mission mark. Same outline as the field cabinets.
    g = Image.new('RGBA',(362,270))
    d = ImageDraw.Draw(g)
    for pts, ink in [
        ([(12,122),(255,8),(505,122),(318,93),(260,131),(201,93)],color),
        ([(52,152),(195,119),(241,156),(241,333),(174,188)],color),
        ([(468,152),(325,119),(279,156),(279,333),(346,188)],RED),
        ([(260,329),(277,378),(243,378)],RED)]:
        d.polygon([(a*.712,b*.712) for a,b in pts],fill=ink)
    return g


def ruler(key, values, x, y):
    grid = Image.new('RGBA',(808,83))
    d = ImageDraw.Draw(grid)
    for i,num in enumerate(values):
        u = round(44+i*720/(len(values)-1))
        d.line((u,2,u,21),fill=PAPER,width=5)
        if i!=len(values)-1:
            for g in range(1,4):
                v=round(u+g*180/(len(values)-1))
                d.line((v,2,v,11),fill=PAPER,width=3)
        t = line(num,len(num)*24 if '.' not in num else 70,39,PAPER)
        grid.alpha_composite(t,(u-t.width//2,34))
    place(key,grid,x,y)


def labels_sheet():
    for j,color in enumerate((INK,PAPER)):
        suffix = 'w' if j else ''
        y = 16+183*j
        place('code'+suffix,line('C16',411,156,color),16,y)
        place('name'+suffix,line('IRIS',486,155,color,True),459,y)
        place('nominal'+suffix,line('16 kW',512,141,color),1002,y)
    place('system',line('SOLAR   /   DYNAMIC',997,97,INK,True),18,385)
    place('stage',line('FOCUS',412,91,PAPER,True),1095,385)
    place('stamp',line('SOLAR   /   DYNAMIC',994,91,PAPER,True),18,507)
    place('stageb',line('FOCUS',413,92,INK,True),1095,507)
    for i,(key,text) in enumerate([
            ('hot','HOT     kWh'), ('power','OUT     kW'), ('pwr','DC  OUT'),
            ('systemb','CONVERT'), ('hold','PARK'), ('track','TRACK'), ('dark','SHADOW'),
            ('wait','KEEP  CLEAR'), ('heat','HOT  SURFACE'), ('link','DRIVE'),
            ('plate','DYNAMIC  16'), ('stroke','LIFT')]):
        alert=key in ['wait','heat']
        g=Image.new('RGBA',(358,78),HOT if alert else INK)
        word=line(text,min(len(text)*32,334),45,INK if alert else PAPER)
        g.alpha_composite(word,((358-word.width)//2,16))
        place(key,g,16+378*(i%4),628+96*(i//4))
    ruler('reserve',['0','0.2','0.4','0.6','0.8','1.0','1.2','1.4'],17,926)
    ruler('output',['0','2','4','6','8','10','12','14','16'],17,1026)
    place('wing',crest(INK),23,1161)
    place('wingw',crest(PAPER),420,1161)
    # Rim fiducial, read from the operator stand when sighting the collector.
    index=Image.new('RGBA',(630,187),INK)
    d=ImageDraw.Draw(index)
    d.rectangle((5,5,624,181),outline=PAPER,width=5)
    index.alpha_composite(line('C16',169,79,PAPER),(20,26))
    x=213
    for i in (9,8,4,7,15,9,16,17,8,5,12,4,6,11,7,13,16,8,7,8,7,6,13,10,8,4,8,11):
        d.rectangle((x,23,x+i,103),fill=PAPER)
        x+=i+5
    index.alpha_composite(line('IRIS    /    THERMAL SYSTEMS',583,39,HOT,True),(21,125))
    place('id',index,869,925)
    ticks=Image.new('RGBA',(639,174),INK)
    d=ImageDraw.Draw(ticks)
    for i in range(25):
        u=10+i*25
        d.rectangle((u,88 if i%4 else 50,u+6,173),fill=PAPER)
    d.polygon([(291,5),(344,5),(318,61)],fill=RED)
    place('travel',ticks,860,1145)
    place('axis',line('REFLECTOR   /   C16',642,81,PAPER,True),859,1370)
    OUT.mkdir(exist_ok=True)
    sheet.save(OUT/'iris.png')
    (OUT/'iris.json').write_text(json.dumps(labels,indent=1)+'\n')


if __name__ == '__main__':
    labels_sheet()
