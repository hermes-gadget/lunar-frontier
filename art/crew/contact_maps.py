"""Tiled high-frequency bind-space relief for textiles and hand skin.
Generator needs only numpy and Pillow. Coordinates in repeats per UV tile.
"""
from pathlib import Path
from PIL import Image
import numpy as np

OUT = Path(__file__).resolve().parents[2]/'assets/crew'


def save(name, height, gain):
    dy,dx = [(np.roll(height,1,k)-np.roll(height,-1,k))*gain for k in (0,1)]
    n = np.stack([dx,-dy,np.ones_like(dx)],axis=-1)
    n /= np.linalg.norm(n,axis=-1,keepdims=True)
    Image.fromarray(np.rint(127.5*(n+1)).astype('uint8')).save(OUT/(name+'.png'))


def weave():
    # 161–186 mm repeat. Individual 0.6 mm yarns interlock under
    # paired reinforcement cords at the existing sixteen seam crossings.
    y,x = np.indices((1536,1536),dtype='f')*np.float32(2*np.pi/1536)
    a = x+.00061*np.cos(21*y+3*x)+.00029*np.sin(37*y-2*x)
    b = y+.00075*np.cos(11*x-6*y)+.00038*np.sin(53*x+7*y)
    shot = np.sin(128*(a+b))
    warp = np.cos(256*a)+.18*np.sin(512*a+112*b)
    weft = np.cos(256*b)+.19*np.sin(512*b-131*a)
    h = .14*((1+shot)*warp+(1-shot)*weft)
    for p,d in ((a,.125),(b,.875)):
        r = (16*p/(2*np.pi)-d+.5)%1.-.5
        h += .74*np.exp(-((np.abs(r)-.017)/.024)**2)-.21*np.exp(-((np.abs(r)-.065)/.016)**2)
    h += .09*np.cos(47*a+5*b)*np.sin(53*b-4*a)
    save('flight_weave_n',h,.52)


def skin():
    rng = np.random.default_rng(739)
    y,x = np.indices((512,512),dtype='f')*np.float32(2*np.pi/512)
    # Irregular papillary ridges and creases run tangential to the digits.
    band = 107*x+5*y+7*np.sin(3*x+5*y)+2.2*np.cos(4*x+8*y)
    h = .18*np.cos(band)+.061*np.sin(2*band+np.cos(13*y))
    h += rng.normal(0,.078,x.shape)
    h -= .31*np.exp(-((np.sin(4*y+.39*np.cos(6*x)))/.071)**2)
    save('palm_n',h,.36)


if __name__=='__main__':
    weave()
    skin()
