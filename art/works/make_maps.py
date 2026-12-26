"""Deterministic utility-unit stencils and photovoltaic wafer layout."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np
import json
import sys
HERE=Path(__file__).resolve().parent
MAPS=HERE/'maps'
sys.path.insert(0,str(HERE.parent/'lander'))
from make_surfaces import font, noise, INK, PAPER, ORANGE, MINT

def signs():
    w=h=2048
    sheet=Image.new('RGBA',(w,h))
    items={}
    def put(key,img,x,y):
        sheet.paste(img,(x,y))
        u,v=img.size
        assert x+u<=w and y+v<=h
        items[key]=[x/w,1-(y+v)/h,(x+u)/w,1-y/h]
    def line(txt,u,v,fg=INK,face=0,bg=None):
        out=Image.new('RGBA',(u,v),bg)
        a=Image.new('RGBA',(len(txt)*95+22,140))
        ImageDraw.Draw(a).text((0,0),txt,fill=fg,font=font(94,face),anchor='lt')
        a=a.crop(a.getbbox()).resize((u-8,v-8),Image.Resampling.LANCZOS)
        out.alpha_composite(a,(4,4))
        return out
    for i,(key,name,desc) in enumerate([('solar','SUNDIAL','SOLAR    /    PV'),('battery','RESERVE','CELL    /    DC'),
            ('mast','RELAY','COMMS    /    RF'),('depot','HARBOR','FREIGHT    /    IN-OUT')]):
        x=i*512+8
        for j,c in enumerate([INK,PAPER]):
            y=j*469+6
            k=key+('b' if not j else 'w')
            t=Image.new('RGBA',(344,261))
            d=ImageDraw.Draw(t)
            def shape(coords):
                d.polygon([(a*.657,b*.657) for a,b in coords],fill=c)
            shape([(16,70),(76,10),(190,10),(244,65),(244,330),(185,390),(76,390),(16,330)])
            d.polygon([(56,70),(73,53),(102,53),(114,65),(114,200),(101,213),(75,213),(56,196)],fill=(0,0,0,0))
            if i==0:
                shape([(309,59),(359,10),(433,10),(433,390),(356,390),(356,101),(309,122)])
            elif i==1:
                shape([(280,74),(343,10),(451,10),(508,67),(508,168),(351,295),(351,323),(508,323),(508,390),(277,390),(277,268),(435,136),(435,92),(419,76),(367,76),(351,92),(351,135),(280,135)])
            elif i==2:
                shape([(277,10),(456,10),(504,62),(504,167),(468,200),(504,234),(504,341),(454,390),(278,390),(278,324),(416,324),(433,307),(433,255),(418,234),(335,234),(335,166),(417,166),(433,145),(433,96),(419,77),(277,77)])
            else:
                shape([(335,10),(413,10),(356,189),(356,215),(414,215),(414,134),(486,134),(486,215),(511,215),(511,275),(486,275),(486,390),(414,390),(414,275),(278,275),(278,185)])
            d.rectangle((118,122,180,137),fill=(0,0,0,0))
            put(k+'id',t,x,y)
            put(k,line(name,487,92,c),x,y+276)
            put(k+'sub',line(desc,470,48,c,2),x,y+383)
    labels=[
      ('pv','PV   IN'),('axis','TRACKING'),('pwr','POWER'),('data','DATA'),('ac','INVERTER'),
      ('dc','DC   BUS'),('cell','CELL'),('hot','ISOLATE'),('active','ONLINE'),('latch','RELEASE'),
      ('net','UPLINK'),('link','RF   LINK'),('rx','RECEIVE'),('tx','TRANSMIT'),('level','LEVEL'),
      ('in','INTAKE'),('out','OUTPUT'),('wait','KEEP CLEAR'),('index','TRANSFER'),('cargo','CARGO'),
      ('lift','LIFT'),('caution','CAUTION'),('manual','OVERRIDE'),('lock','LATCH'),('drive','DRIVE'),
      ('port','PORT  A'),('stbd','PORT  B'),('key','RESET'),('tap','TEST'),('earth','GROUND'),
    ]
    for i,(k,txt) in enumerate(labels):
        fg,bg=(INK,ORANGE) if k in ('hot','wait','caution','manual','lift','latch') else (PAPER,INK)
        tile=Image.new('RGBA',(391,88),bg)
        width=min(347,len(txt)*37)
        tile.paste(line(txt,width,50,fg,2,bg),((391-width)//2,19))
        put(k,tile,8+i%5*409,958+i//5*102)
    for j,c in enumerate([INK,PAPER]):
        t=Image.new('RGBA',(445,345))
        d=ImageDraw.Draw(t)
        for points,color in [
            ([(12,122),(255,8),(505,122),(318,93),(260,131),(201,93)],c),
            ([(52,152),(195,119),(241,156),(241,333),(174,188)],c),
            ([(468,152),(325,119),(279,156),(279,333),(346,188)],ORANGE),
            ([(260,329),(277,378),(243,378)],ORANGE)]:
            d.polygon([(a*.855,b*.855) for a,b in points],fill=color)
        put('wing'+('b' if not j else 'w'),t,9+j*466,1612)
    for i in range(2):
        t=Image.new('RGBA',(1015,184),INK)
        d=ImageDraw.Draw(t)
        d.rectangle((4,4,1010,179),outline=PAPER,width=3)
        d.rectangle((16,16,196,168),fill=ORANGE)
        d.polygon([(106,34),(180,151),(34,151)],fill=INK)
        d.text((97,72),'!',font=font(72),anchor='lt',fill=ORANGE)
        d.text((225,24),'ISOLATE BEFORE SERVICE' if i==0 else 'MOVING EQUIPMENT',fill=PAPER,font=font(48),anchor='lt')
        d.text((225,104),'VERIFY ZERO VOLTAGE' if i==0 else 'STAND CLEAR DURING TRANSFER',fill=PAPER,font=font(39,2),anchor='lt')
        put('danger' if not i else 'moving',t,981,1614+i*205)
    sheet.save(MAPS/'field_signs.png')
    (MAPS/'field_signs.json').write_text(json.dumps(items,indent=1)+'\n')

def cells():
    # Five by ten clipped-corner blue wafers, silver collectors and two feeder bars.
    rng=np.random.default_rng(1831)
    n=1024
    q=np.arange(n*2,dtype=np.float32)
    u,v=np.meshgrid(q[:n],q)
    u=(u+.5)*5/n
    v=(v+.5)*5/n
    body=Image.new('RGB',(n,n*2),'#0b121e')
    offset=noise(n,15,30)
    cloud=np.concatenate([offset,noise(n,13,32)],axis=0)
    crystal=np.concatenate([noise(n,145),noise(n,185)],axis=0)
    tint=rng.normal(0,1,(10,5))[np.floor(v).astype('int32'),np.floor(u).astype('int32')]
    grid=np.abs((u*24)%1-.5)
    stripe=np.clip(0.135-grid,0,.13)*102
    tint=tint+cloud*.57+crystal*.38
    raw=np.stack((21+tint*3+stripe,34+tint*5+stripe,62+tint*8+stripe),axis=2)
    x,y=abs((u%1)-.5),abs((v%1)-.5)
    void=(x>.487)|(y>.487)|(x+y>.88)
    raw[void]=[122,138,150]
    raw[(x>.496)|(y>.496)]=[21,26,32]
    raw[(abs(y-.251)<.0043)&(x<.494)]=[151,172,186]
    raw[(abs(y-.244)<.003)]=[80,108,141]
    body=Image.fromarray(np.clip(raw,0,255).astype('uint8'))
    body.save(MAPS/'field_wafers.png')

if __name__=='__main__':
    signs()
    cells()
