"""Drum placards, identification codes and sortie marks, rasterized from vectors."""
from pathlib import Path
import sys,json
from PIL import Image,ImageDraw
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/'lander'))
from make_surfaces import font,INK,PAPER,ORANGE

def artwork():
    sheet=Image.new('RGBA',(2048,2048))
    coords={}
    def put(key,tile,x,y):
        sheet.paste(tile,(x,y))
        w,h=tile.size
        assert x+w<=2048 and y+h<=2048
        coords[key]=[x/2048,1-(y+h)/2048,(x+w)/2048,1-y/2048]
    def text(s,w,h,fg,bg=None,weight=0):
        a=Image.new('RGBA',(len(s)*128+64,168))
        ImageDraw.Draw(a).text((4,0),s,font=font(119,weight),fill=fg,anchor='lt')
        a=a.crop(a.getbbox()).resize((w-10,h-10),Image.Resampling.LANCZOS)
        out=Image.new('RGBA',(w,h),bg)
        out.alpha_composite(a,(5,5))
        return out
    for j,(key,label,code) in enumerate([
        ('water','WATER','H₂O'),('oxygen','OXYGEN','O₂'),('hydrogen','HYDROGEN','H₂'),('heat','THERMAL','ΔT')]):
        for i,ink in enumerate([PAPER,INK]):
            x=j*512+10
            y=i*338+8
            k=key+('b' if i else 'w')
            put(k+'id',text(code,449 if j==0 else 345,209,ink),x,y)
            put(k,text(label,486,81,ink,weight=0),x,y+226)
    for j,(key,name,foot) in enumerate([('purifier','DISTILLER','WATER    /    P05'),
        ('electrolyser','ELECTROLYSER','GAS    /    P06'),('thermal','THERMAL  BANK','STORE    /    P07')]):
        put(key,text(name,648,104,INK),16+j*679,709)
        put(key+'w',text(name,648,104,PAPER),16+j*679,825)
        put(key+'sub',text(foot,649,72,INK,weight=2),16+j*679,948)
    labels=[('pwr','POWER'),('data','DATA'),('in','INTAKE'),('out','OUTLET'),('lock','LATCH'),
        ('sample','SAMPLE'),('rotor','ROTOR'),('caution','CAUTION'),('vent','RELIEF'),('danger','ISOLATE'),
        ('clear','KEEP CLEAR'),('warm','HOT LOOP'),('cold','COLD LOOP'),('purge','PURGE'),('dryer','DRYER'),
        ('screen','FILTER'),('flux','HEAT FLUX'),('bar','LEVEL'),('valve','VALVE'),('line','RETURN'),
        ('stack','STACK'),('dc','DC BUS'),('loop','CHILLER'),('release','RELEASE'),('standby','STANDBY')]
    for i,(key,word) in enumerate(labels):
        fg,bg=(INK,ORANGE) if key in ('danger','clear','release','rotor','caution','vent','warm') else (PAPER,INK)
        tile=Image.new('RGBA',(381,87),bg)
        w=min(len(word)*37,346)
        tile.paste(text(word,w,53,fg,bg,2),((381-w)//2,17))
        put(key,tile,i%5*409+11,1044+103*(i//5))
    for i,c in enumerate((INK,PAPER)):
        tile=Image.new('RGBA',(484,382))
        d=ImageDraw.Draw(tile)
        for pts,col in [
          ([(12,122),(255,8),(505,122),(318,93),(260,131),(201,93)],c),
          ([(52,152),(195,119),(241,156),(241,333),(174,188)],c),
          ([(468,152),(325,119),(279,156),(279,333),(346,188)],ORANGE),
          ([(260,329),(277,378),(243,378)],ORANGE)]:
            d.polygon([(u*.954,v*.954) for u,v in pts],fill=col)
        put('wingb' if i==0 else 'wingw',tile,14+i*502,1615)
    for j,(key,line,detail) in enumerate([('warning','MOVING ASSEMBLY','STAY CLEAR DURING TRANSFER'),('isolator','ISOLATE ENERGY','DISCONNECT BEFORE SERVICE')]):
        a=Image.new('RGBA',(990,191),INK)
        d=ImageDraw.Draw(a)
        d.rectangle((4,4,985,186),outline=PAPER,width=3)
        d.rectangle((21,19,185,174),fill=ORANGE)
        d.polygon([(101,37),(37,151),(169,151)],fill=INK)
        d.text((89,77),'!',font=font(70),fill=ORANGE,anchor='lt')
        d.text((218,30),line,font=font(55),fill=PAPER,anchor='lt')
        d.text((218,108),detail,font=font(39,2),fill=PAPER,anchor='lt')
        put(key,a,1037,1601+215*j)
    sheet.save(HERE/'maps/volatile_stencil.png')
    (HERE/'maps/volatile_stencil.json').write_text(json.dumps(coords,indent=1)+'\n')
if __name__=='__main__': artwork()
