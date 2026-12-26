"""PORT 01. Produce the two mechanical registers and original local stencil atlas."""
from pathlib import Path
import json
import sys
from PIL import Image, ImageDraw

ART = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(ART.parent / 'lander'))
from make_surfaces import font, PAPER, INK, ORANGE


def build():
    edge = 1024
    atlas = Image.new('RGBA', (edge, edge))
    uv = {}

    def place(key, label, box, ink=PAPER, base=None, family=0):
        x, y, w, h = box
        tile = Image.new('RGBA', (238 * len(label) + 40, 351))
        draw = ImageDraw.Draw(tile)
        draw.text((13, 17), label, font=font(235, family), fill=ink, anchor='lt')
        tile = tile.crop(tile.getbbox())
        if base:
            back = Image.new('RGBA', (w, h), base)
            a, b = max(6, w // 12), max(8, h // 6)
            back.alpha_composite(tile.resize((w - a * 2, h - b * 2), Image.Resampling.LANCZOS), (a, b))
            tile = back
        else:
            tile = tile.resize((w, h), Image.Resampling.LANCZOS)
        assert x+w+6 <= edge and y+h+6 <= edge and key not in uv
        assert atlas.crop((x-5,y-5,x+w+5,y+h+5)).getbbox() is None
        atlas.paste(tile, (x,y))
        uv[key] = [x/edge, 1-(y+h)/edge, (x+w)/edge, 1-y/edge]

    for i in range(10):
        place('digit'+str(i), str(i), (9 + 101*i, 15, 89, 129), INK)
    for i,(key, word) in enumerate([('oxygen','O₂'), ('hydrogen','H₂')]):
        place(key, word, (12 + i*504, 166, 485, 249), PAPER)
    place('ship', 'HARRIER', (12, 430, 638, 107), INK)
    place('01', '01', (674,430,334,159), PAPER)
    place('lock', 'LOCK', (12, 553, 218, 66), PAPER, INK, 2)
    place('receipt', 'RECEIVED', (245,553,402,66), PAPER, INK, 2)
    place('warn', 'CLEAR', (666,602,341,81), INK, ORANGE, 2)
    place('port', 'PORT  01', (12, 635, 359, 95), PAPER, INK, 2)
    place('limit', '/24', (399,635,233,95), PAPER, None, 2)
    place('arrow', '▼', (676,703,136,92), PAPER)
    place('tip', '▲', (847,703,136,92), ORANGE)
    place('line', 'OXYGEN', (12,749,288,69), INK, PAPER, 2)
    place('line2', 'HYDROGEN', (315,749,337,69), INK, PAPER, 2)
    place('datum', 'TO  HALCYON', (12,841,505,76), PAPER, INK, 2)
    place('bottom', 'RETURN', (12,933,312,79), PAPER, INK, 2)
    place('coupling', 'FLUID  LINK', (340,933,365,79), PAPER, INK, 2)
    place('terminal', '01', (843,844,155,144), INK)
    (ART/'maps').mkdir(exist_ok=True)
    atlas.save(ART/'maps/port.png')
    (ART/'maps/port.json').write_text(json.dumps(uv, indent=2) + '\n')


def lathe():
    """Subtle circumferential machining and short burnished tracks, seamless at both boundaries."""
    import numpy as np
    rng=np.random.default_rng(7401002)
    n=512
    x,y=np.meshgrid(np.arange(n)*np.pi*2/n,np.arange(n)*np.pi*2/n)
    rings=rng.normal(0.,1.,(n,1))
    groove=.56*rings+.21*np.roll(rings,1,0)+.23*np.roll(rings,-1,0)
    broad=.54*np.sin(3*x-2*y)+.27*np.sin(9*x+5*y)+.19*np.sin(21*x-17*y)
    chips=rng.standard_normal((n,n))*.041
    for _ in range(180):
        row,col=rng.integers(0,n,2)
        width=int(rng.integers(7,102))
        band=(col+np.arange(width))%n
        chips[row,band]+=np.hanning(width)*rng.uniform(-1.6,1.6)
    height=.38*groove+.065*np.sin(127*y+.27*np.sin(7*x))+chips
    slope=[(np.roll(height,1,axis=a)-np.roll(height,-1,axis=a))*.12 for a in (1,0)]
    normals=np.stack([*slope,np.ones_like(x)],axis=2)
    normals/=np.linalg.norm(normals,axis=2,keepdims=True)
    normal=np.clip(np.rint((normals*.5+.5)*255),0,255).astype('uint8')
    rough=np.full((n,n,3),255,'uint8')
    rough[:,:,1]=np.clip(np.rint(81+8*broad+6*height+5*groove),56,107).astype('uint8')
    Image.fromarray(normal).save(ART/'maps'/'port_lathe_n.png')
    Image.fromarray(rough).save(ART/'maps'/'port_lathe_orm.png')


if __name__ == '__main__':
    build()
    lathe()
