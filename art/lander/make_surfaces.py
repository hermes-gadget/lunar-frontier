"""Build the Shearwater surfacing kit and instrument plates from maths and vector marks.

Run with CPython, NumPy and Pillow before build.py. No Blender installation needed here.
"""
from pathlib import Path
import json
from math import pi, sin, cos
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent / "maps"
ROOT.mkdir(exist_ok=True)
RNG = np.random.default_rng(7184)
INK, PAPER, ORANGE, MINT = '#111e28', '#f1efdc', '#ff681e', '#78efdc'
FB = Path('/usr/share/fonts/truetype/dejavu')
typefaces = ['DejaVuSans-Bold.ttf', 'DejaVuSansMono.ttf', 'DejaVuSansMono-Bold.ttf']
def font(size, face=0):
    return ImageFont.truetype(str(FB / typefaces[face]), round(size))

def noise(n, r, s=None):
    """Periodic bicubic value noise with a gutter around all four boundaries."""
    s = r if s is None else s
    a = RNG.standard_normal((s, r), dtype=np.float32)
    p = Image.fromarray(np.pad(a, 2, mode='wrap'))
    return np.asarray(p.resize((n, n), Image.Resampling.BICUBIC, box=(2, 2, 2+r, 2+s)))

def rgb(data, name):
    Image.fromarray(np.clip(np.rint(data), 0, 255).astype('uint8')).save(ROOT / f'sw07_{name}.png')

def maps(name, h, color, rough):
    # Tangent +Y points up in Blender/glTF. Array Y increases downward.
    x = (np.roll(h, 1, 1) - np.roll(h, -1, 1))*.5
    y = (np.roll(h, -1, 0) - np.roll(h, 1, 0))*.5
    c = 127.5 / np.sqrt(x*x+y*y+1.)
    rgb(np.stack([127.5+c*x, 127.5+c*y, 127.5+c], axis=2), name+'_n')
    rgb(color, name+'_grain')
    if rough is not None:
        rgb(np.stack([np.ones_like(x)*255, rough, np.ones_like(x)*255], axis=2), name+'_orm')

def metal():
    n = 1024
    patches = noise(n, 5)*.5 + noise(n, 14)*.24 + noise(n, 29)*.15
    grain = noise(n, 200)*.34 + noise(n, 745)*.56
    smear = noise(n, 4, 107)*.7 + noise(n, 5, 512)*.24
    scuff = Image.new('L', (n,n), 0)
    d = ImageDraw.Draw(scuff)
    for i in range(140):
        x,y = RNG.integers(n, size=2)
        a = RNG.random() * pi
        for j in range(RNG.integers(1,5)):
            s = RNG.uniform(-1,1)
            dx,dy = cos(a)*s, sin(a)*s
            k = (RNG.random()**2)*88 + 1
            for u in (x,x-n,x+n):
                for v in (y,y-n,y+n):
                    d.line((u,v,u+dx*k,v+dy*k), int(RNG.random()*115))
            x += RNG.integers(-4,4)
            y += RNG.integers(-4,4)
    marks = np.asarray(scuff, dtype=np.float32)/255
    h = .039*grain + patches*.21 + smear*.023 - marks*.57
    maps('enamel', h, 238+patches*9+grain*5+smear*3-marks*65,
         128+patches*18+grain*5+smear*10+marks*95)
    # A sealed aluminized blanket with shallow creases around a stitched square.
    u,v = np.meshgrid(*(np.arange(n,dtype=np.float32)/n,)*2)
    h = np.zeros_like(u)
    crinkle = np.zeros_like(u)
    for i in (6, 13, 26, 66, 170):
        s = noise(n,i) + .22*noise(n,2*i)
        fold = np.exp(-np.abs(s)*4)
        h += (.5*np.abs(s)+fold*.28)*(40./i)**.72
        crinkle += fold
    stitch = np.minimum(np.abs((u*2+.5)%1-.5),np.abs((v*2+.5)%1-.5))
    seam = np.exp(-stitch**2*4250)
    h = h*(1-seam*.65) - seam*5 + grain*.046
    maps('blanket', h, 244-crinkle*15+patches*11-seam*46, 71+crinkle*15+seam*67)
    # Diamond-knurled tread on the gangway and pressure deck.
    n = 512
    x,y = np.meshgrid(*(np.arange(n,dtype=np.float32),)*2)
    a,b = (x+y+32)%64-32, (x-y+32)%64-32
    grip = np.maximum(np.minimum(1,(20-np.abs(a))*.4),0)*np.maximum(np.minimum(1,(6-np.abs(b))*.4),0)
    grip += np.clip((18-np.abs((b+32)%64-32))*.4,0,1)*np.clip((5-np.abs((a+32)%64-32))*.4,0,1)
    maps('grip', grip*1.95+noise(n,n)*.038, 206+grip*39+noise(n,220)*5, None)
    weave = np.sin(.5*pi*(x+y))*np.sin(pi*.25*y)+np.cos(pi*.5*y)*np.sin(.25*pi*x)
    maps('cloth', weave*.1+noise(n,n)*.046, 231+weave*8+noise(n,n)*7+noise(n,23,6)*6, None)

def branding():
    atlas = Image.new('RGBA', (4096,2048), (0,0,0,0))
    coord = {}
    def place(key, tile, x,y):
        w,h = tile.size
        atlas.paste(tile,(x,y))
        coord[key] = [x/4096,1-(y+h)/2048,(x+w)/4096,1-y/2048]
    def letters(size, msg, color, face=0, back=None, track=1):
        w,h = size
        t = Image.new('RGBA', size, back if back else (0,0,0,0))
        layer = Image.new('RGBA',(max(350,len(msg)*114),145))
        d=ImageDraw.Draw(layer)
        f=font(126,face)
        x=0
        for c in msg:
            d.text((x,0),c,fill=color,font=f,anchor='lt')
            x += d.textlength(c,font=f)+track
        box = layer.getbbox()
        if box:
            layer=layer.crop(box).resize((w-8,h-8),Image.Resampling.LANCZOS)
            t.alpha_composite(layer,(4,4))
        return t
    for r, col in enumerate([INK,PAPER]):
        sfx = 'b' if not r else 'w'
        t=Image.new('RGBA',(512,400))
        d=ImageDraw.Draw(t)
        d.polygon([(16,70),(76,10),(190,10),(244,65),(244,330),(185,390),(76,390),(16,330)],fill=col)
        d.polygon([(88,96),(108,76),(152,76),(172,96),(172,305),(152,325),(108,325),(88,305)],fill=(0,0,0,0))
        d.polygon([(272,10),(500,10),(500,83),(366,390),(287,390),(423,78),(272,78)],fill=col)
        d.rectangle((200,181,250,200),fill=(0,0,0,0))
        place('07'+sfx,t,8,r*432+8)
        t=Image.new('RGBA',(520,400))
        d=ImageDraw.Draw(t)
        # Split wing reflected in the negative-space keel.
        d.polygon([(12,122),(255,8),(505,122),(318,93),(260,131),(201,93)],fill=col)
        d.polygon([(52,152),(195,119),(241,156),(241,333),(174,188)],fill=col)
        d.polygon([(468,152),(325,119),(279,156),(279,333),(346,188)],fill=ORANGE)
        d.polygon([(260,329),(277,378),(243,378)],fill=ORANGE)
        place('wing'+sfx,t,542,r*432+8)
        place('ship'+sfx,letters((1710,175),'SHEARWATER',col,0,track=18),1082,r*432+8)
        place('cargo'+sfx,letters((1710,114),'LUNAR   CARGO    /    LD–07',col,2,track=15),1082,r*432+209)
        place('exit'+sfx,letters((1150,165),'E V A    /   0 1',col),2820,r*432+8)
        place('up'+sfx,letters((1150,100),'SURFACE   ▶',col),2820,r*432+207)
    labels = [
        ('pressure','PRESSURE SEAL'),('clear','KEEP CLEAR'),('oxygen','OXYGEN'),('lock','INTERLOCK'),
        ('power','DC  BUS   /  02'),('medical','FIRST AID'),('anchor','TETHER'),('stow','STOWAGE'),
        ('caution','CAUTION'),('fuel','CH₄    /    04'),('aft','FLIGHT DECK'),('grip','HAND HOLD'),
        ('lift','HOIST   /   02'),('vent','RELIEF'),('cryo','LOX    /   01'),('panel','ACCESS  07'),
        ('open','RELEASE'),('nav','NAVIGATION'),('cam','CAMERA'),('tele','TELEMETRY'),
        ('gear','GEAR  LOCK'),('link','UPLINK'),('port','PORT    A'),('star','STBD    B'),
        ('zero','PUSH TO VENT'),('mains','MASTER'),('alt','ALTERNATE'),('aux','AUXILIARY'),
        ('service','SERVICE   04'),('nozzle','HOT  ZONE'),('pack','EVA  KIT'),('rescue','RESCUE'),
        ('suit','SUIT  LOOPS'),('inert','NITROGEN'),('hydro','HYDRAULIC'),('trim','TRIM'),
    ]
    for i,(key,txt) in enumerate(labels):
        x,y=12+580*(i%7),862+122*(i//7)
        fg,bg=(INK,ORANGE) if key in ('caution','clear','oxygen','medical','vent','open','rescue','nozzle') else (PAPER,INK)
        t=Image.new('RGBA',(548,104),bg)
        t.paste(letters((min(488,round(len(txt)*43)),58),txt,fg,2,bg,9),((548-min(488,round(len(txt)*43)))//2,23))
        place(key,t,x,y)
    for i in range(4):
        t=Image.new('RGBA',(994,399),INK if i<2 else '#e8e5d4')
        d=ImageDraw.Draw(t)
        color=PAPER if i<2 else INK
        d.rectangle((8,9,985,391),outline=color,width=5)
        d.rectangle((24,25,968,95),fill=ORANGE)
        d.text((39,33),['EMERGENCY EGRESS','CRYOGENIC SYSTEM','PALLET  /  LINE 05','SUIT CONNECTION'][i],fill=INK,font=font(43))
        for j,msg in enumerate([
            ('01   VERIFY CABIN VENT','02   DISENGAGE DOGS','03   MOVE LEAVES APART'),
            ('01   CLOSE ISOLATOR','02   VENT TO VACUUM','03   DETACH SUPPLY LINE'),
            ('ATTACH BOTH SLINGS','LIFT WITHIN MARKS','NO FORK ACCESS'),
            ('01   HAND TIGHT ONLY','02   CHECK FACE SEAL','03   CONNECT RETURN')
        ][i]):
            d.text((39,113+53*j),msg,fill=color,font=font(39,2))
        d.line((34,289,958,289),fill=color,width=4)
        d.text((39,313),f'LD07–0{i+1}   /   06.49    INSPECT BEFORE EACH USE',fill=color,font=font(31,1))
        for j in range(52):
            if RNG.integers(2):
                d.rectangle((808+j*3,124,810+j*3,258),fill=color)
        place(['warn','frozen','rig','seal'][i],t,10+i*1024,1626)
    atlas.save(ROOT/'sw07_stencil.png')
    (ROOT/'stencil.json').write_text(json.dumps(coord,indent=1)+'\n')

def displays():
    a=Image.new('RGB',(1536,1024),'#09161d')
    for i,title in enumerate(['LANDING SITE','DESCENT LOG','LOAD BALANCE','COMMS LINK','LIFE SUPPORT','EGRESS']):
        t=Image.new('RGB',(512,512),'#09171e')
        d=ImageDraw.Draw(t)
        def text(x,y,s,n=19,c=PAPER,b=1):
            d.text((x,y),s,font=font(n,b),fill=c,anchor='lt')
        line='#1f4049'
        d.rectangle((22,17,29,45),fill=ORANGE)
        text(46,20,title,28,PAPER,2)
        text(446,23,f'0{i+1}',22,MINT)
        d.line((22,66,490,66),line,2)
        d.line((22,458,490,458),line,2)
        text(22,472,'LD–07    /    SHEARWATER',16,'#92b6bb')
        for j in range(3): d.rectangle((426+j*21,475,439+j*21,485),fill=MINT if j<2 else line)
        if i==0:
            for r in range(4,37):
                path=[]
                for j in range(200):
                    p=j*pi/99
                    k=r*(1+.12*sin(4*p+.7)+.1*sin(7*p+r*.05)+.04*sin(14*p+r*.17))
                    path.append((int(190+10*k*cos(p)),int(216+6.6*k*sin(p))))
                d.line(path,fill=('#387579' if r%4==0 else '#21444c'),width=(2 if r%4==0 else 1))
            d.rectangle((0,0,15,512),fill='#09171e')
            d.rectangle((497,65,512,455),fill='#09171e')
            d.polygon([(314,245),(328,281),(315,274),(299,281)],fill=ORANGE)
            d.ellipse((272,222,356,306),outline=PAPER,width=2)
            d.line([(248,264),(285,264)],PAPER,3)
            d.line([(343,264),(378,264)],PAPER,3)
            d.rectangle((25,388,265,442),fill=INK)
            text(34,399,'S   /   01',25,MINT,2)
            text(451,97,'N',24)
            d.line((458,140,458,178),PAPER,2)
        elif i==1:
            text(22,92,'0.00',61,PAPER,2)
            text(190,121,'m/s',24)
            text(354,120,'LANDED',25,MINT,2)
            for j in range(7):
                d.line((26,194+j*32,484,194+j*32),line,2)
                d.line((26+j*75,193,26+j*75,387),line,1)
            d.line([(26+u,382-int(160*(1-min(1,u/375))**2)) for u in range(455)],MINT,4)
            d.line([(26+u,382-int(100*(1-min(1,u/450))**1.7)) for u in range(455)],ORANGE,3)
            text(27,413,'−60          −30            0  s',18)
        elif i in (2,3):
            for j,n in enumerate([.73,.88,.79,.87]):
                cy=117+84*j
                text(26,cy-14,['FL','FR','RL','RR'][j] if i==2 else ['A1','A2','B1','B2'][j],25)
                for k in range(29):
                    col=MINT if k/29<n else line
                    h=12+(12+10*sin(k*.8+j*2) if i==3 else 0)
                    d.rectangle((84+11*k,cy-h,91+11*k,cy+h),fill=col)
                text(419,cy-8,str(int(n*100))+'%',21)
        elif i==4:
            for j,(label,pct) in enumerate([('O₂',.88),('N₂',.61),('H₂O',.78)]):
                x=100+156*j
                d.ellipse((x-62,139,x+62,263),outline=line,width=9)
                d.arc((x-62,139,x+62,263),-89,int(pct*360-90),fill=MINT,width=9)
                text(x-26,188,str(int(pct*100)),36)
                text(x-26,303,label,30)
            text(44,388,'STORED   /   FLIGHT RESERVE',22,MINT,2)
        else:
            d.ellipse((138,98,374,334),outline='#265558',width=15)
            d.arc((138,98,374,334),202,311,fill=MINT,width=15)
            d.line([(198,213),(243,256),(310,171)],MINT,13)
            text(115,368,'VENT CHECK',45,PAPER,2)
        a.paste(t,(i%3*512,i//3*512))
    a.save(ROOT/'sw07_mfd.png')

if __name__=='__main__':
    metal()
    branding()
    displays()
