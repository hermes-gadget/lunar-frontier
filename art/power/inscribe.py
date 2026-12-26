"""Lettering, tactile switch graphics and a ribbed radiator finish."""

from pathlib import Path
import sys, json
import numpy as np
from PIL import Image, ImageDraw
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/'lander'))
from make_surfaces import font, INK, PAPER, ORANGE, MINT

MAPS=HERE/'maps'

def plates():
    sheet=Image.new('RGBA',(2048,2048))
    coords={}
    def put(key,tile,x,y):
        w,h=tile.size
        assert x+w<=2048 and y+h<=2048
        assert sheet.crop((x-4,y-4,x+w+4,y+h+4)).getbbox() is None
        sheet.paste(tile,(x,y))
        coords[key]=[x/2048,1-(y+h)/2048,(x+w)/2048,1-y/2048]
    def text(s,w,h,fg,face=0):
        out=Image.new('RGBA',(len(s)*144+64,171))
        ImageDraw.Draw(out).text((3,2),s,font=font(125,face),fill=fg,anchor='lt')
        return out.crop(out.getbbox()).resize((w,h),Image.Resampling.LANCZOS)
    for j,(key,part,title,caption) in enumerate([
        ('cell','P08','FUEL CELL','TIDE    /    P08'),('fission','F40','SURFACE POWER','UMBRA    /    40 kW'),
        ('pylon','T12','HV FEEDER','NEEDLE    /    T12')]):
        x=16+j*679
        put(key,text(title,647,106,INK),x,14)
        put(key+'w',text(title,647,106,PAPER),x,138)
        put(key+'sub',text(caption,639,62,INK,2),x,259)
        put(key+'id',text(part,431,172,INK),x,349)
        put(key+'code',text(part,431,172,PAPER),x,544)
        word=['H₂','O₂','H₂O'][j]
        w=187 if j==2 else 146
        put(word,text(word,w,99,PAPER),x+461,367)
        put(word+'b',text(word,w,99,INK),x+461,551)
    labels=[('pwr','POWER'),('data','DATA'),('in','INTAKE'),('out','OUTLET'),('water','WATER'),
        ('start','ONLINE'),('park','STOW'),('feeder','FEEDER'),('open','OPEN'),('closed','CLOSED'),
        ('clear','STAND CLEAR'),('loop','THERMAL'),('return','RETURN'),('bypass','BYPASS'),('high','HIGH VOLT'),
        ('screen','REMOTE'),('wing','RADIATOR'),('bar','LEVEL'),('tower','FEED T12'),('rated','40 kW'),
        ('stack','DC STACK'),('bus','DC BUS'),('inlet','OXYGEN'),('source','HYDROGEN'),('sealed','SEALED'),
        ('radiant','HOT'),('off','STANDBY'),('salvage','LIFT EYE'),('startcell','CELL P08'),('ground','BOND')]
    warn={'open','clear','radiant','high','sealed','salvage'}
    for i,(key,word) in enumerate(labels):
        fg,bg=(INK,ORANGE) if key in warn else (PAPER,INK)
        tile=Image.new('RGBA',(379,86),bg)
        w=min(len(word)*37,349)
        tile.alpha_composite(text(word,w,51,fg,2),((379-w)//2,16))
        put(key,tile,i%5*409+11,744+98*(i//5))
    for i,c in enumerate((INK,PAPER)):
        tile=Image.new('RGBA',(466,364))
        d=ImageDraw.Draw(tile)
        for pts,col in [
            ([(12,122),(255,8),(505,122),(318,93),(260,131),(201,93)],c),
            ([(52,152),(195,119),(241,156),(241,333),(174,188)],c),
            ([(468,152),(325,119),(279,156),(279,333),(346,188)],ORANGE),
            ([(260,329),(277,378),(243,378)],ORANGE)]:
            d.polygon([(x*.914,y*.914) for x,y in pts],fill=col)
        put('wingb' if i==0 else 'wingw',tile,12+i*501,1346)
    for j,(key,line,detail) in enumerate([
      ('warning','MOVING ASSEMBLY','STAY CLEAR DURING TRANSFER'),
      ('isolator','ISOLATE ENERGY','DISCONNECT BEFORE SERVICE'),
      ('package','SEALED UNIT','NO LOCAL SERVICE')]):
        tile=Image.new('RGBA',(992,175),INK)
        d=ImageDraw.Draw(tile)
        d.rectangle((4,4,987,171),outline=PAPER,width=3)
        d.rectangle((24,16,169,159),fill=ORANGE)
        if j==1:
            d.polygon([(93,30),(52,94),(89,94),(72,143),(137,78),(101,78),(127,30)],fill=INK)
        else:
            d.polygon([(95,28),(33,144),(159,144)],fill=INK)
            d.text((82,62),'!',font=font(68),fill=ORANGE,anchor='lt')
        d.text((212,21),line,font=font(58),fill=PAPER,anchor='lt')
        d.text((215,98),detail,font=font(38,2),fill=PAPER,anchor='lt')
        put(key,tile,1038,1348+j*198)
    for j,label in enumerate(('TIDE','UMBRA','NEEDLE')):
        put(label,text(label,298,74,INK,2),15+334*j,1743)
    tile=Image.new('RGBA',(972,132),INK)
    draw=ImageDraw.Draw(tile)
    for i in range(-1,9):
        x=i*122
        draw.polygon([(x,132),(x+66,132),(x+147,0),(x+81,0)],fill=ORANGE)
    put('bands',tile,17,1856)
    sheet.save(MAPS/'power_plates.png')
    (MAPS/'power_plates.json').write_text(json.dumps(coords,indent=1)+'\n')

def foil():
    # Fine-scale directional relief beneath the welded panel ribs.
    n=512
    y,x=np.meshgrid(np.arange(n),np.arange(n),indexing='ij')
    rng=np.random.default_rng(177)
    u,v=x*2*np.pi/n,y*2*np.pi/n
    w=2.41*np.sin(u*6+1.7*np.sin(2*v))+.87*np.cos(v*7-u*11)
    line=np.exp(-((x%64-32)/2.71)**2)
    buff=1.52*np.sin(107*u+.68*np.cos(5*v))+1.79*np.cos(67*u+.27*np.sin(7*v))
    grain=rng.standard_normal((n,n))
    h=.13*buff+.25*w+2.49*line+.09*grain
    v,u=(np.roll(h,1,axis=i)-np.roll(h,-1,axis=i) for i in (0,1))
    nm=np.stack((.175*u,-.141*v,np.ones_like(v)),axis=-1)
    nm/=np.linalg.norm(nm,axis=-1,keepdims=True)
    g=np.clip(234+1.3*w+2.4*buff+4.*grain-24*line,0,255)
    Image.fromarray(g.astype('uint8')).save(MAPS/'membrane_grain.png')
    Image.fromarray(np.rint((1.+nm)*127.5).astype('uint8')).save(MAPS/'membrane_n.png')

if __name__=='__main__':
    MAPS.mkdir(exist_ok=True)
    plates()
    foil()
