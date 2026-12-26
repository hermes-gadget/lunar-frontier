"""Generate original skin, eyebrow and eye colour textures for the lab crew.

No photo textures or third-party faces are used. Pigmentation and fine skin
relief are generated directly in the same coordinate space as the lid curves.
"""
from math import sin, cos, pi
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from portrait_data import *

ROOT=Path(__file__).resolve().parent/'maps'

def stamp(x,y,width,height):
    return np.exp(-((x/width)**2+(y/height)**2))

def field(rng,x,y):
    return rng.standard_normal(size=(y,x)).astype(np.float32)

def pigment(name,m,rng):
    i,j=np.indices((TILE,SIDE),dtype='f')
    x=((j+.5)/SIDE-.5)*HALF*2
    z=TOP-(i+.5)/TILE*(TOP-BOTTOM)
    a=np.abs(x)
    s=np.sign(x)
    c=np.zeros((TILE,SIDE,3),'f')+np.array(m['skin'],'f')
    def paint(rgb,mask):
        c[:]+=np.array(rgb,'f')*mask[:,:,None]
    # Brow shelf, lid fold, nose, tear duct, under-eye and cheek colours.
    r=a-m['centre']
    u=np.clip(r/m['aperture'],-1.,1.)
    h=z-m['z']-m['tilt']*u-.226*s
    paint((8,-3,-4),stamp(a,h+15,12,18))
    paint((12,-2,4),stamp(a-40,h+21,28,18))
    paint((-29,-23,-17),stamp(r,h-3,21,11))
    paint((-8,-11,-4),stamp(r+4,h+9,16,6))
    paint((-12,-11,-7),stamp(r+15,h-1,6,11))
    paint((-8,-11,-8),stamp(r-5,h-10,15,4))
    paint((-16,-11,-6),stamp(r-4,h-18,24,5))
    paint((-14,-22,-16),stamp(r,h,18,4.4))
    paint((-14,-21,-16),stamp(r-15,h,3.8,5))
    paint((8,5,4),stamp(r-1,h-16,19,4))
    paint((-39,-23,-19),np.clip((a-53.)/39,0.,1.))
    paint((-23,-16,-14),stamp(a,h-49,80,15))
    paint((-42,-31,-29),stamp(a,h+36,74,11))
    paint((4,-12,-7),stamp(a,h+25,16,6))
    fold=5.+5.32*(1-u*u)**.77-1.43*u
    paint((-31,-26,-18),stamp(r,h-fold,14,.8))
    paint((12,10,9),stamp(r,h-fold+1.17,16,1.37))
    paint((-9,-7,-3),stamp(r,h+6.7+4.6*(1-u*u),13,.61))
    for y in (.15,-.22,-.48):
        paint((-14,-10,-6),stamp(r-20,h-y*(r-12),5,.32))
    for y,w in ((32,.46),(36,.53)):
        paint((-6,-5,-4),stamp(a,h-y-.72*np.sin(.183*x),31,w))
    # Vary hue as well as value to avoid the even colour of painted vinyl.
    def noise(k):
        tile=Image.fromarray(field(rng,k*2,k))
        return np.asarray(tile.resize((SIDE,TILE),Image.Resampling.BILINEAR))
    pore=field(rng,SIDE,TILE)
    grain=noise(174)
    freckles=noise(91)
    paint((2.2,2.2,1.8),pore)
    paint((3.,3.,2.),grain)
    paint((1.,4.,3.),noise(44))
    paint((2.,2.,3.),freckles)
    paint((3.,1.,.5),noise(17))
    paint((2.,4.,3.),noise(8))
    # A few freckles continue over the nose. Some are close to imperceptible.
    spots=Image.new('L',(SIDE,TILE))
    dot=ImageDraw.Draw(spots)
    for k in range({'Inez':753,'Sam':182,'Noor':291}[name]):
        x0=rng.uniform(-65.,65.)
        z0=m['z']+rng.normal(-12.,9.)
        px=(x0/HALF+1)*SIDE*.5
        py=(TOP-z0)*TILE/(TOP-BOTTOM)
        d=rng.uniform(.47,2.85)
        dot.ellipse((px-d,py-.79*d,px+d,py+.79*d),int(rng.uniform(26,168)))
    paint((-41,-30,-19),np.asarray(spots.filter(ImageFilter.GaussianBlur(.91)))/255.)
    # Arch with distinct root, sweep and tail made of individual hair strokes.
    hair=Image.new('RGBA',(SIDE*2,TILE*2))
    pen=ImageDraw.Draw(hair)
    for side in (-1,1):
        for k in range(634):
            q=rng.uniform(.001,.974)
            width=(6.91 if name=='Sam' else 5.46)*(1.-q**2.1)+.367
            v=rng.normal(-.23,.283)*width
            length=min(.094+rng.uniform(-.039,.062),.999-q)
            lift=3.17*(1-q)**2+.41
            def point(t):
                u=q+t*length
                dx=side*(m['centre']-19.5+46.*u)
                dz=brow(m,u,side)+v+lift*t+.39*sin(t*pi)+rng.uniform(-.064,.064)
                return ((1.+dx/HALF)*SIDE,(TOP-dz)/(TOP-BOTTOM)*TILE*2)
            pts=[point(j/4.) for j in range(5)]
            tint=tuple(max(0,min(255,int(v+rng.normal(0,8)))) for v in m['hair'])
            pen.line(pts,fill=(*tint,int(rng.uniform(119,230))),width=1+(k%4==0))
    skin=Image.fromarray(np.clip(c,0,255).astype('uint8')).convert('RGBA')
    pores=.137*pore+.313*grain+.156*freckles
    # Upper and lower lid folds sit in relief, while pore detail is subtle.
    pores-=2.21*stamp(r,h-fold,15,.71)
    pores-=1.02*stamp(r,h+6.7+4.6*(1-u*u),13,.72)
    for y in (.15,-.22,-.48):
        pores-=.91*stamp(r-20,h-y*(r-12),5,.41)
    dy,dx=np.gradient(pores)
    normals=np.stack((-.19*dx,.19*dy,np.ones_like(dx)),axis=-1)
    normals/=np.linalg.norm(normals,axis=-1,keepdims=True)
    relief=Image.fromarray(np.rint((1+normals)*127.5).astype('uint8'))
    top=hair.resize(skin.size,Image.Resampling.LANCZOS)
    blur=top.filter(ImageFilter.GaussianBlur(1.75))
    out=Image.alpha_composite(Image.alpha_composite(skin,blur),top).convert('RGB')
    return out,relief

def lens(name,m,rng):
    y,x=np.indices((LENS,LENS),dtype='f')
    x,y=[(c+.5-LENS*.5)*2*EYE/LENS for c in (x,y)]
    r=np.hypot(x,y)
    a=np.arctan2(y,x)
    n=field(rng,LENS,LENS)
    def lerp(bg,fg,t):
        return bg+(fg-bg)*np.clip(t,0,1)[...,None]
    # Sclera uses low contrast colours. The corneal reflection is in the shader.
    lid=stamp(x,y+.8,13.,5.4)
    sclera=lerp(np.array([148,91,78]),np.array([176,169,157]),lid)
    sclera+=np.stack((n,n,n),axis=-1)*2.
    ridge=np.sin(141*a-7.91*r+1.3*np.cos(12*a+.9*r))*.33
    ridge+=np.cos(103*a-3.*r+.71*np.cos(31*a+r))*.55
    ridge+=np.sin(39*a+.4*r)*.36
    ridge+=n*.21
    iris=lerp(np.array(m['iris']),np.array(m['fibre']),
              .36+.5*ridge+.4*np.cos(12*a+.6*r))
    iris=lerp(iris,np.array([29,22,21]),(.78+.16*np.cos(87*a))*np.exp(-((r-5.57)/.51)**2))
    iris=lerp(iris,np.array([116,72,36]),.31*np.exp(-((r-3.)/.66)**2))
    iris*=1.-.44*stamp(x,y+4,10.,2.9)[:,:,None]
    iris=lerp(iris,np.array([14,12,12]),(2.62-r)/.37)
    color=lerp(sclera,iris,(6.04-r)/.42)
    return Image.fromarray(np.clip(color,0,255).astype('uint8'))

def threads():
    """A small seamless directional highlight texture for the cap fringe."""
    n=256
    x,y=np.meshgrid(np.arange(n)*2*pi/n,np.arange(n)*2*pi/n)
    u=x+.018*sin(1.6)*np.sin(2*y)+.018*np.cos(3*y+8*x)
    ridge=np.sin(u*61.+.11*np.cos(2*y))+.5*np.cos(u*31.+.34*np.sin(4*y))
    fine=np.cos(94*u+.41*np.cos(2*y))+.54*np.sin(39*u+.28*np.cos(2*y))
    tone=190.+32*ridge+13*fine+16*np.sin(11*u+.43*np.sin(y))
    height=ridge+.41*fine
    dy,dx=(np.roll(height,1,axis=k)-np.roll(height,-1,axis=k) for k in (0,1))
    normals=np.stack((.165*dx,-.103*dy,np.ones_like(dx)),axis=-1)
    normals/=np.linalg.norm(normals,axis=-1,keepdims=True)
    Image.fromarray(np.clip(tone,0,255).astype('uint8')).save(ROOT/'thread_grain.png')
    Image.fromarray(np.rint((1.+normals)*127.5).astype('uint8')).save(ROOT/'thread_n.png')

def make():
    rgb=Image.new('RGB',(SIDE,ATLAS),(105,71,46))
    normal=Image.new('RGB',rgb.size,(128,128,255))
    for i,(name,m) in enumerate(CAST.items()):
        rng=np.random.default_rng(4476+i)
        surface,relief=pigment(name,m,rng)
        rgb.paste(surface,(0,TILE*i))
        normal.paste(relief,(0,TILE*i))
        rgb.paste(lens(name,m,rng),(i*LENS,TILE*3))
    ROOT.mkdir(exist_ok=True)
    threads()
    rgb.save(ROOT/'portraits.png',compress_level=9)
    normal.save(ROOT/'portraits_n.png',compress_level=9)

if __name__=='__main__':
    make()
