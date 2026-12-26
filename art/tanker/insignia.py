"""Rasterize original two-ship flight markings with DejaVu type."""
import sys,json
from pathlib import Path
from PIL import Image,ImageDraw

HERE=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path.insert(0,str(HERE.parent/'lander'))
from make_surfaces import font,INK,PAPER,ORANGE

def paint():
    N=2048
    atlas=Image.new('RGBA',(N,N))
    labels={}
    def put(key,tile,x,y):
        w,h=tile.size
        assert key not in labels
        assert x+w+4<=N and y+h+4<=N
        assert atlas.crop((x-4,y-4,x+w+4,y+h+4)).getbbox() is None
        atlas.paste(tile,(x,y))
        labels[key]=[x/N,1-(y+h)/N,(x+w)/N,1-y/N]
    def word(s,w,h,c,face=0):
        tile=Image.new('RGBA',(len(s)*154+32,193))
        ImageDraw.Draw(tile).text((2,2),s,font=font(149,face),fill=c,anchor='lt')
        return tile.crop(tile.getbbox()).resize((w,h),Image.Resampling.LANCZOS)
    for i,(name,subtitle) in enumerate([('HARRIER','LUNAR   /   ASCENT   VEHICLE'),('HALCYON','INTERORBITAL   /   TRANSFER')]):
        x=16+1016*i
        for j,c in enumerate([INK,PAPER]):
            put(name+('w' if j else ''),word(name,990,157,c),x,16+179*j)
        put(name+'sub',word(subtitle,980,57,INK,2),x,377)
    for i,c in enumerate((INK,PAPER)):
        tile=Image.new('RGBA',(480,375))
        d=ImageDraw.Draw(tile)
        for pts,col in [
            ([(12,122),(255,8),(505,122),(318,93),(260,131),(201,93)],c),
            ([(52,152),(195,119),(241,156),(241,333),(174,188)],c),
            ([(468,152),(325,119),(279,156),(279,333),(346,188)],ORANGE),
            ([(260,329),(277,378),(243,378)],ORANGE)]:
            d.polygon([(x*.92,y*.92) for x,y in pts],fill=col)
        put('wingw' if i else 'wingb',tile,12+i*505,449)
        put('01w' if i else '01',word('01',476,321,c),1022+508*i,471)
    for i,(k,s) in enumerate([('oxygen','O₂'),('hydrogen','H₂')]):
        for j,c in enumerate([INK,PAPER]):
            put(k+('w' if j else ''),word(s,432,259,c),28+(2*i+j)*508,849)
    signs=[
        ('open','OPEN'),('latch','LATCH'),('cargo','CARGO'),('sealed','SEALED'),('clear','KEEP CLEAR'),
        ('bell','EXHAUST'),('exchange','EXCHANGER'),('heat','HOT'),('flight','FLIGHT'),('lock','LOCK'),
        ('cryo','CRYOGENIC'),('oxidizer','OXYGEN'),('fuel','HYDROGEN'),('transfer','TRANSFER'),('level','LEVEL'),
        ('guide','GUIDANCE'),('track','TRACK'),('lidar','LIDAR'),('rf','ANTENNA'),('nav','NAV'),
        ('docking','DOCKING'),('capture','CAPTURE'),('target','TARGET'),('interlock','INTERLOCK'),('dock1','PORT 01'),
        ('airlock','AIRLOCK'),('deck','HABITAT'),('hub','COMMON'),('signal','SIGNAL'),('solar','SOLAR'),
        ('feed','FEED'),('data','DATA'),('burn','THRUST'),('disconnect','DISCONNECT'),('return','RETURN'),
    ]
    for j,(k,s) in enumerate(signs):
        signal=k in {'clear','cryo','heat','latch','bell','interlock','disconnect'}
        tile=Image.new('RGBA',(379,76),ORANGE if signal else INK)
        w=min(33*len(s),351)
        tile.alpha_composite(word(s,w,46,INK if signal else PAPER,2),((379-w)//2,14))
        put(k,tile,(j%5)*409+12,1124+(j//5)*89)
    for j,(k,line,detail) in enumerate([
          ('warning','MOVING SHUTTER','KEEP APERTURE CLEAR'),
          ('danger','COLD SURFACE','AUTO COUPLING ONLY')]):
        tile=Image.new('RGBA',(983,159),INK)
        d=ImageDraw.Draw(tile)
        d.rectangle((4,4,978,155),outline=PAPER,width=3)
        d.rectangle((20,12,167,147),fill=ORANGE)
        d.polygon([(92,22),(30,134),(155,134)],fill=INK)
        d.text((78,54),'!',font=font(66),fill=ORANGE,anchor='lt')
        d.text((207,19),line,font=font(54),fill=PAPER,anchor='lt')
        d.text((208,92),detail,font=font(40,2),fill=PAPER,anchor='lt')
        put(k,tile,20+1008*j,1758)
    tile=Image.new('RGBA',(990,95),INK)
    d=ImageDraw.Draw(tile)
    for i in range(-1,10):
        x=107*i
        d.polygon([(x,95),(x+54,95),(x+111,0),(x+57,0)],fill=ORANGE)
    put('bands',tile,14,1936)
    tile=Image.new('RGBA',(991,92),INK)
    d=ImageDraw.Draw(tile)
    for i in range(49):
        d.rectangle((13+20*i,7,18+20*i,75 if i%4==0 else 38),fill=PAPER)
    put('stripes',tile,1024,1936)
    atlas.save(HERE/'maps/insignia.png')
    (HERE/'maps/insignia.json').write_text(json.dumps(labels,indent=1)+'\n')

if __name__=='__main__': paint()
