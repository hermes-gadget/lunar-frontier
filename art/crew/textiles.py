"""Flight coverall jacquard, bonded toggles, mission embroidery and gauges."""
import json
from pathlib import Path
from math import pi, sin, cos
import numpy as np
from PIL import Image, ImageDraw, ImageFont

MAPS=Path(__file__).resolve().parent/'maps'
DARK=(29,38,49,255)
GREY=(151,174,180,255)
PALE=(244,237,213,255)
ORANGE=(255,91,30,255)
AQUA=(116,250,225,255)
CAP=(0,0,0,0)
ROLES={'Inez':('MAINTENANCE','01'),'Sam':('LIFE SUPPORT','02'),'Noor':('FLIGHT','03')}

def woven():
    n=1024
    rng=np.random.default_rng(377)
    y,x=np.indices((n,n),dtype=np.float32)
    def periodic(k):
        # Tile a small noise lattice and interpolate across the wrapped edges.
        grid=rng.normal(size=(k,k)).astype('f')
        yy,xx=y*(k/n),x*(k/n)
        u,v=(xx%1),(yy%1)
        u=u*u*(3-2*u)
        v=v*v*(3-2*v)
        j,i=yy.astype(int),xx.astype(int)
        return (1-v)*((1-u)*grid[j,i]+u*grid[j,(i+1)%k])+v*((1-u)*grid[(j+1)%k,i]+u*grid[(j+1)%k,(i+1)%k])
    sx=x+periodic(16)*.55
    sy=y+periodic(16)*.55
    warp=np.cos(sx*pi/4)
    weft=np.cos(sy*pi/4)
    pick=.5+.46*np.tanh(2.38*(np.cos((sx-2*sy)*pi/16)))
    yarn=warp*pick+weft*(1-pick)
    cord=np.exp(-((sx%64-8)/3.3)**2)+np.exp(-((sy%64-8)/3.3)**2)
    noise=rng.normal(size=(n,n)).astype('f')
    tuft=periodic(64)
    stain=periodic(8)*.55+periodic(4)*.45
    height=.39*yarn+.49*cord+.04*noise+.175*tuft+.68*stain
    dy,dx=(np.roll(height,1,axis=a)-np.roll(height,-1,axis=a) for a in (0,1))
    normal=np.stack((dx*.49,-dy*.49,np.ones_like(dx)),axis=-1)
    normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
    tone=np.clip(232+9*yarn+6*cord+4*noise+6*tuft+7*stain,0,255).astype('uint8')
    rough=np.clip(180-10*cord+4*noise-6*stain,82,245).astype('uint8')
    def store(name,data):
        Image.fromarray(data).save(MAPS/(name+'.png'),compress_level=9)
    store('twill_grain',tone)
    store('twill_n',np.rint((1+normal)*127.5).astype('uint8'))
    store('twill_orm',np.stack((np.full_like(rough,255),rough,np.zeros_like(rough)),axis=-1))

def atlas():
    buf=Image.new('RGBA',(2048,2048))
    labels={}
    def place(key,tile,x,y):
        w,h=tile.size
        assert x+w<=2048 and y+h<=2048
        buf.paste(tile,(x,y))
        labels[key]=[x/2048,1-(y+h)/2048,(x+w)/2048,1-y/2048]
    def label(draw,text,rect,color,mono=False):
        x,y,w,h=rect
        font='/usr/share/fonts/truetype/dejavu/'+('DejaVuSansMono-Bold.ttf' if mono else 'DejaVuSans-Bold.ttf')
        im=Image.new('L',(len(text)*112+14,164))
        ImageDraw.Draw(im).text((0,0),text,font=ImageFont.truetype(font,104),fill=255,anchor='lt')
        ink=im.crop(im.getbbox()).resize((w,h),Image.Resampling.LANCZOS)
        draw.bitmap((x,y),ink,fill=color)
    def crest(draw,x,y,scale,col):
        for pts,c in [
          ([(12,122),(255,8),(505,122),(318,93),(260,131),(201,93)],col),
          ([(52,152),(195,119),(241,156),(241,333),(174,188)],col),
          ([(468,152),(325,119),(279,156),(279,333),(346,188)],ORANGE),
          ([(260,329),(277,378),(243,378)],ORANGE)]:
            draw.polygon([(x+u*scale,y+v*scale) for u,v in pts],fill=c)
    for j,(name,(role,code)) in enumerate(ROLES.items()):
        tile=Image.new('RGBA',(648,212),DARK)
        d=ImageDraw.Draw(tile)
        d.rounded_rectangle((8,8,639,203),24,outline=GREY,width=4)
        for x in range(26,617,18):
            for y in (18,192):
                d.line((x,y,x+9,y),PALE,width=2)
        crest(d,31,51,.293,PALE)
        label(d,name.upper(),(203,38,min(276,68*len(name)),76),PALE)
        label(d,role,(202,138,min(355,len(role)*31),32),GREY,True)
        label(d,code,(519,44,90,59),ORANGE,True)
        place(name,tile,12+j*682,9)
    for j,(name,(role,code)) in enumerate(ROLES.items()):
        tile=Image.new('RGBA',(648,155))
        d=ImageDraw.Draw(tile)
        label(d,name.upper(),(15,18,min(len(name)*99,415),116),PALE)
        label(d,code,(487,28,145,96),PALE,True)
        place(name+'Call',tile,12+j*682,254)
        tile=Image.new('RGBA',(588,574))
        d=ImageDraw.Draw(tile)
        d.ellipse((10,3,578,571),fill=DARK,outline=PALE,width=16)
        d.ellipse((32,25,556,549),outline=GREY,width=5)
        for i in range(80):
            t=i*pi/40
            d.line((294+226*sin(t),287+226*cos(t),294+247*sin(t),287+247*cos(t)),GREY,width=4)
        crest(d,92,125,.78,PALE)
        label(d,'LF   '+code,(208,416,165,35),PALE,True)
        place(name+'Crew',tile,31+j*682,437)
    for j,color in enumerate((DARK,PALE)):
        tile=Image.new('RGBA',(521,390))
        crest(ImageDraw.Draw(tile),0,0,1,color)
        place('crest'+str(j),tile,12+j*551,1042)
    for j,(head,level,detail) in enumerate([('O₂','98','RATE'),('T','21','CABIN')]):
        tile=Image.new('RGBA',(414,386),(15,32,38,255))
        d=ImageDraw.Draw(tile)
        d.rounded_rectangle((4,5,407,381),13,outline=GREY,width=4)
        d.arc((68,28,348,310),150,391,fill=GREY,width=16)
        d.arc((68,28,348,310),150,332,fill=AQUA,width=16)
        d.arc((68,28,348,310),336,391,fill=ORANGE,width=16)
        label(d,head,(168,80,81,39),PALE)
        label(d,level,(117,153,183,87),AQUA,True)
        label(d,detail,(141,280,128,31),PALE,True)
        for i in range(10):
            d.rectangle((49+i*32,336,74+i*32,356),fill=AQUA if i<7 else GREY)
        place('dial'+str(j),tile,1122+j*453,1045)
    for j,line in enumerate(('PRESSURE','OXYGEN','LOCK','DRINK','RESERVE','FEED','RADIO',
            'RETURN','EVA  /  07','VENT','RELEASE','LUNAR','CAUTION','WATER','MED','OPS')):
        tile=Image.new('RGBA',(488,96))
        d=ImageDraw.Draw(tile)
        w=min(39*len(line),460)
        label(d,line,((488-w)//2,13,w,70),PALE if j%4<2 else DARK,True)
        place('mark'+str(j),tile,14+(j%4)*507,1453+(j//4)*123)
    tile=Image.new('RGBA',(1206,85))
    d=ImageDraw.Draw(tile)
    for j in range(14):
        x=j*85
        d.polygon([(x,80),(x+40,5),(x+81,5),(x+41,80)],fill=DARK)
    place('stripe',tile,18,1951)
    tile=Image.new('RGBA',(763,88))
    d=ImageDraw.Draw(tile)
    for j in range(33):
        x=j*23
        d.line((x,3,x,54 if j%4 else 81),fill=PALE,width=4)
    place('scale',tile,1250,1948)
    buf.save(MAPS/'crew_labels.png',compress_level=9)
    (MAPS/'crew_labels.json').write_text(json.dumps(labels,indent=2)+'\n')

if __name__=='__main__':
    MAPS.mkdir(exist_ok=True)
    woven()
    atlas()
