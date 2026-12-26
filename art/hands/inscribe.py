"""Paint the S14's glass reticle and engraved field-reader plates."""
from math import pi, cos, sin
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import json

OUT=Path(__file__).resolve().parent/'maps'
INK=(10,23,29)
PAPER=(229,226,212)
AQUA=(109,226,210)
MARK=(255,126,53)
GRID=(34,101,112)
MUTE=(87,151,149)
SANS='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
MONO='/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf'

def field():
    dim=2048
    c=.5*dim
    out=Image.new('RGB',(dim,dim),INK)
    pen=ImageDraw.Draw(out)
    def at(r,a): return (c+r*sin(a),c-r*cos(a))
    def circle(r,col,w): pen.ellipse((c-r,c-r,c+r,c+r),outline=col,width=w)
    def tick(a,r,l,col,w): pen.line((at(r,a),at(r+l,a)),fill=col,width=w)
    # Fixed survey graticule. The sweep arm and its moving return are physical.
    for i in range(12):
        a=i*pi/6
        tick(a,86,660,GRID,5 if i%3 else 9)
    for r in (156,287,415,545,678,758):
        circle(r,GRID,7)
    for r in (258,519,718):
        for i in range(4):
            pen.arc((c-r,c-r,c+r,c+r),i*90+6,i*90+19,MUTE,9)
    for r in (632,791):
        circle(r,MUTE,4)
    for i in range(72):
        a=i*pi/36
        tick(a,786 if i%6 else 772,39 if i%6 else 97,
             AQUA if i%6==0 else MUTE,8 if i%6 else 17)
    for i in range(4):
        a=i*pi/2
        pen.polygon([at(841,a),at(945,a+.083),at(945,a-.083)],MARK if not i else AQUA)
        tick(a,564,132,AQUA,26)
        tick(a,121,47,PAPER,21)
        for k in range(3):
            r=892+22*k
            pen.arc((c-r,c-r,c+r,c+r),90*i+10,90*i+23,MUTE,9)
    # A small instrument serial follows the dead space below the hub.
    txt=ImageFont.truetype(MONO,size=133)
    pen.rounded_rectangle((861,1279,1187,1443),radius=32,fill=INK)
    pen.text((1024,1363),'S14',font=txt,fill=AQUA,anchor='mm')
    return out.resize((768,768),Image.Resampling.LANCZOS)

def atlas():
    plate=Image.new('RGB',(1024,1024),INK)
    regions={}
    def insert(key,img,x,y):
        w,h=img.size
        assert x+w<=1024 and y+h<=1024
        plate.paste(img,(x,y))
        regions[key]=[x/1024,1-(y+h)/1024,(x+w)/1024,1-y/1024]
    def badge(key,text,pos,w,h,paper,fg,mono=True):
        face=Image.new('RGB',(w,h),paper)
        glyph=Image.new('L',(len(text)*128+32,168))
        ImageDraw.Draw(glyph).text((5,4),text,font=ImageFont.truetype(MONO if mono else SANS,size=124),fill=255,anchor='lt')
        glyph=glyph.crop(glyph.getbbox()).resize((round(w*.87),round(h*.64)),Image.Resampling.LANCZOS)
        face.paste(fg,((w-glyph.width)//2,(h-glyph.height)//2,
                       (w-glyph.width)//2+glyph.width,(h-glyph.height)//2+glyph.height),glyph)
        insert(key,face,*pos)
    insert('graticule',field(),12,12)
    badge('identity','ECHO  /  S14',(12,801),531,91,INK,PAPER,False)
    badge('range','SURVEY',(569,801),437,91,PAPER,INK,False)
    badge('pulse','PULSE',(12,915),332,89,MARK,INK)
    badge('unlock','UNLOCK',(368,915),291,88,INK,PAPER)
    badge('spot','FOCUS',(690,915),312,88,INK,AQUA)
    out=Image.new('RGB',(367,147),INK)
    pen=ImageDraw.Draw(out)
    for i in range(6):
        pen.polygon([(0+61*i,136),(29+61*i,136),(63+61*i,11),(34+61*i,11)],MARK)
    insert('hatch',out.transpose(Image.Transpose.ROTATE_90),826,12)
    badge('s14','14',(812,413),189,143,INK,PAPER)
    badge('led','RX',(815,614),183,91,INK,AQUA)
    OUT.mkdir(exist_ok=True,parents=True)
    plate.save(OUT/'echo.png',compress_level=9)
    (OUT/'echo.json').write_text(json.dumps(regions,indent=2)+'\n')

if __name__=='__main__': atlas()
