"""Our predecessor survey insignia, thermal canvas and abraded paint."""
import json,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
HERE=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path.insert(0,str(HERE.parent/'lander'))
from make_surfaces import font,INK,PAPER,ORANGE,noise,RNG

OUT=HERE/'maps'
OUT.mkdir(exist_ok=True)
AMBER='#ffc034'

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
        tile=Image.new('RGBA',(len(s)*165+32,217))
        ImageDraw.Draw(tile).text((2,2),s,font=font(153,face),fill=c,anchor='lt')
        return tile.crop(tile.getbbox()).resize((w,h),Image.Resampling.LANCZOS)
    for i,(name,code,sub) in enumerate([('SNIPE','H03','ICE   /   CORING'),
                                      ('PLOVER','C08','VIS   /   SPECTRA'),
                                      ('KITE','R12','RF   /   ARRAY')]):
        x=16+677*i
        for j,c in enumerate((PAPER,INK)):
            put(name+('w' if not j else ''),word(name,635,117,c),x,16+137*j)
            put(code+('w' if not j else ''),word(code,306,149,c),x+335*j,308)
        put(code+'sub',word(sub,632,57,INK,2),x,482)
    for i,c in enumerate((INK,PAPER)):
        tile=Image.new('RGBA',(350,350))
        d=ImageDraw.Draw(tile)
        d.arc((27,51,323,314),26,154,fill=c,width=17)
        d.ellipse((145,31,205,91),fill=AMBER if i else ORANGE)
        for s in (-1,1):
            for dy in (0,64):
                d.polygon([(175+s*x,y+dy) for x,y in [(8,104),(170,25),(125,85),(8,155)]],fill=c)
        d.polygon([(175,208),(199,258),(175,349),(151,258)],fill=AMBER if i else ORANGE)
        put('wingw' if i else 'wing',tile,15+i*367,561)
    put('record',word('RECORDER',972,157,INK),770,572)
    put('arrow',word('↓',187,163,INK),1785,566)
    put('recover',word('RECOVER',911,141,PAPER),770,769)
    put('play',word('▶',141,138,PAPER),1790,775)
    signs=[
        ('sample','SAMPLE'),('lift','LIFT'),('core','CORE'),('return','SAMPLE RETURN'),('drive','DRIVE'),
        ('laser','LASER'),('data','DATA'),('thermal','HOT SURFACE'),('lock','LOCK'),('filter','FILTER'),
        ('rec','REC'),('hatch','SERVICE'),('caution','KEEP CLEAR'),('drill','DRILL'),('soil','REGOLITH'),
        ('uplink','UPLINK'),('line','BASELINE'),('live','LIVE'),('no_step','NO STEP'),('port','OPTICS'),
        ('seal','SEAL'),('radio','RECEIVER'),('wheel','BOGIE'),('signal','SIGNAL'),('eject','EJECT'),
        ('life','RESERVE'),('low','LOW TEMP'),('power','POWER'),('feed','FEED'),('pull','PULL'),
    ]
    for i,(k,s) in enumerate(signs):
        warn=k in {'laser','thermal','drill','caution','no_step','lift','pull','eject','low','live'}
        tile=Image.new('RGBA',(378,75),AMBER if warn else INK)
        w=min(len(s)*35,351)
        tile.alpha_composite(word(s,w,45,INK if warn else PAPER,2),((378-w)//2,15))
        put(k,tile,12+(i%5)*405,948+(i//5)*89)
    for i,(code,lower) in enumerate([('H03','01   |   ICE CORE   /   A'),
                                      ('C08','02   |   FILTER   /   B'),
                                      ('R12','03   |   SENSOR   /   F')]):
        tile=Image.new('RGBA',(642,237),PAPER)
        d=ImageDraw.Draw(tile)
        d.rectangle((7,7,634,229),outline=INK,width=5)
        tile.alpha_composite(word(code,212,102,INK),(34,22))
        x=280
        for w in RNG.integers(2,13,25):
            d.rectangle((x,24,x+w,119),fill=INK)
            x+=w+5
        tile.alpha_composite(word(lower,575,58,INK,2),(32,143))
        put(code+'serial',tile,14+i*672,1497)
    tile=Image.new('RGBA',(1005,196),INK)
    d=ImageDraw.Draw(tile)
    d.rectangle((7,7,997,188),outline=PAPER,width=3)
    d.polygon([(96,17),(14,173),(178,173)],fill=AMBER)
    d.text((80,66),'!',font=font(103),fill=INK,anchor='lt')
    tile.alpha_composite(word('PROBE IN PLACE',755,72,PAPER),(209,30))
    tile.alpha_composite(word('DO NOT RETRACT',716,44,PAPER,2),(209,122))
    put('probe',tile,12,1787)
    put('survey',word('LUNAR   SURVEY',969,116,PAPER,2),1050,1798)
    put('surveyb',word('LUNAR   SURVEY',969,61,INK,2),1050,1937)
    atlas.save(OUT/'marks.png')
    (OUT/'marks.json').write_text(json.dumps(labels,indent=1)+'\n')

def dust():
    # A tileable grey microtexture for different canvas and paint tints.
    n=512
    broad=noise(n,5)*.47+noise(n,13)*.27+noise(n,37)*.156
    patches=np.maximum(0.,broad*.73+noise(n,86)*.073)
    streaks=noise(n,173,7)*.18+noise(n,429,14)*.174
    grains=noise(n,249)*.42+noise(n,512)*.51
    scratches=Image.new('L',(n,n))
    d=ImageDraw.Draw(scratches)
    for _ in range(170):
        x,y=RNG.integers(n,size=2)
        a=RNG.uniform(-1.,1.)
        v=RNG.random()**3*45+3
        for dx in (-n,0,n):
            for dy in (-n,0,n):
                d.line([(x+dx,y+dy),(x+dx+np.sin(a)*v*.38,y+dy+v)],int(RNG.integers(72,195)))
    chips=np.asarray(scratches).astype(float)/255.
    tone=191.-patches*63.+streaks*21+grains*17+chips*47
    height=patches*.49+streaks*.13+grains*.138+chips*.579
    x=(np.roll(height,1,1)-np.roll(height,-1,1))*.5
    y=(np.roll(height,-1,0)-np.roll(height,1,0))*.5
    c=127.5/np.sqrt(1.+x*x+y*y)
    def png(name,*channels):
        data=np.stack(channels,axis=2)
        Image.fromarray(np.uint8(np.clip(np.rint(data),0,255))).save(OUT/('dust_'+name+'.png'))
    png('n',127.5+c*x,127.5+c*y,127.5+c)
    png('grain',tone,tone*.989,tone*.979)
    png('orm',x*0.+255,162.+patches*45.+grains*17.-chips*99.,x*0.+255)
if __name__=='__main__':
    paint()
    dust()
