"""Seeded albedo and grain relief synthesis. Contains no external imagery."""
from pathlib import Path
import math
import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/terrain"
OUT.mkdir(exist_ok=True,parents=True)
cv2.setNumThreads(2)
rng = np.random.default_rng(58371)


def tile(n, cells, aspect=1):
    samples = rng.standard_normal((cells, cells*aspect),dtype=np.float32)
    idx = np.arange(n,dtype=np.float32)*cells/n
    return cv2.remap(samples,np.tile(np.arange(n*aspect,dtype=np.float32)*cells/n,(n,1)),
                     np.broadcast_to(idx[:,None],(n,n*aspect)),cv2.INTER_CUBIC,borderMode=cv2.BORDER_WRAP)


def save(name, *planes):
    im = np.stack(planes,axis=-1) if len(planes)>1 else planes[0]
    im = np.clip(im,0.,255.).astype(np.uint8)
    Image.fromarray(im).save(OUT/f'{name}.png',compress_level=5)


def regolith():
    n = 2048
    deposits = np.zeros((n,n),np.float32)
    # Agglutinates and tiny glass fragments in a 6.4 metre patch of regolith.
    for i in range(15200):
        radius = int((rng.random()**6)*10+1)
        center = rng.integers(0,n,2)
        angles = np.linspace(0,2*math.pi,7,endpoint=False) + rng.random()*.9
        s = radius*(.73+.51*rng.random(7))
        pts = np.stack((np.cos(angles)*s,np.sin(angles)*s*rng.uniform(.43,1.05)),axis=1).astype(np.int32)+center
        cv2.fillConvexPoly(deposits,pts.astype(np.int32),float(rng.uniform(.22,.94)*np.sqrt(radius)))
    deposits = cv2.GaussianBlur(deposits,(5,5),1.05)
    y,x = np.ogrid[:n,:n]
    heights = np.zeros_like(deposits)
    albedo = heights.copy()
    # Tiny asymmetric impact bowls, lip slumps and ejecta, seamless at tile edges.
    for i in range(2550):
        u,v = rng.integers(0,n,2)
        r = float(1.8+46*rng.random()**5)
        d = np.arange(-int(2*r),int(2*r)+1,dtype=np.float32)
        a,b = d/r,(d/r)[:,None]
        t = np.arctan2(b,a)
        f = np.hypot(a,b)*(1+.055*np.sin(t*3+i)+.039*np.cos(t*5-i))
        k = rng.uniform(.22,1)
        lip = np.exp(-((f-.998)/.24)**2)
        bowl = np.maximum(0,1-f*f)**2
        sel = np.ix_((d.astype(int)+v)%n,(d.astype(int)+u)%n)
        heights[sel] += k*(lip*.11-bowl*.25)*r
        albedo[sel] += k*(lip*12-bowl*14)
    grain = tile(n,800)
    fine = rng.standard_normal((n,n),dtype=np.float32)
    coarse = tile(n,19)
    mid = tile(n,128)
    sg = tile(n,320)
    gravel = np.maximum(.0,tile(n,622)-1.25)**1.45
    heights += 1.55*coarse+mid*.85+sg*.40+grain*.18+.067*fine + deposits*.96+gravel*.39
    h = heights
    sx = (np.roll(h,1,axis=1)-np.roll(h,-1,axis=1))*.75
    sz = (np.roll(h,1,axis=0)-np.roll(h,-1,axis=0))*.75
    invlen = 1/np.sqrt(sx*sx+sz*sz+1)
    ao = np.clip(h-cv2.GaussianBlur(h,(11,11),2),-2,1)
    value = albedo+coarse*5+mid*5+sg*6+grain*7+fine*6+ao*10+deposits*10-gravel*8
    # Channels are data: X slope, Z slope, surface reflectance variation.
    save('fines',sx*invlen*127.5+127.5,sz*invlen*127.5+127.5,132+value)
    h = tile(n,9)*.53+tile(n,34)*.29+tile(n,126)*.14+tile(n,512)*.09
    rms = np.abs(tile(n,20)*.55+tile(n,128)*.22+tile(n,1024)*.06)
    swath = np.clip(1-np.abs(h-.25)*1.8,0,1)
    save('ejecta',120+h*66+rms*26,99+tile(n,5)*39+mid*12,79+swath*100+fine*6)


# Longitude, latitude. The simplified coastal contours are drawn by hand.
LAND = [
[(-17,16),(-9,28),(-5,36),(11,37),(14,32),(22,30),(33,31),(43,11),(51,12),(46,3),(43,-1),(39,-6),(40,-14),(34,-25),(32,-29),(17,-35),(13,-19),(8,-16),(10,5),(0,5),(-9,4),(-14,10)],
[(45,-15),(50,-11),(49,-21),(44,-25),(43,-19)],
[(-8,36),(-9,43),(-1,43),(-5,49),(3,50),(9,55),(14,54),(23,60),(28,60),(23,65),(13,55),(7,58),(8,64),(22,72),(32,70),(39,65),(48,68),(63,72),(78,73),(99,78),(110,73),(138,74),(150,70),(162,70),(179,67),(179,58),(159,62),(163,54),(155,51),(151,58),(141,54),(140,46),(132,43),(129,40),(127,35),(118,38),(123,31),(115,23),(109,22),(106,15),(110,10),(103,9),(100,15),(104,3),(101,2),(96,15),(92,22),(86,22),(81,15),(78,8),(75,11),(70,21),(66,25),(58,26),(51,29),(56,23),(51,17),(43,13),(35,31),(32,36),(25,36),(24,40),(16,45),(17,40),(14,39),(9,44),(3,42),(0,38)],
[(-8,50),(-5,56),(-6,58),(-3,58),(1,52)],[(-10,51),(-9,55),(-6,54),(-6,52)],
[(-56,81),(-42,84),(-17,78),(-21,69),(-42,60),(-52,63),(-57,74),(-68,77)],
[(-168,65),(-158,71),(-139,70),(-125,69),(-103,75),(-92,74),(-76,72),(-73,64),(-80,61),(-88,60),(-92,55),(-79,51),(-76,56),(-65,59),(-52,48),(-65,45),(-73,40),(-76,35),(-81,31),(-80,25),(-84,28),(-89,30),(-95,29),(-98,23),(-94,19),(-87,21),(-90,16),(-78,9),(-80,7),(-94,15),(-101,17),(-108,24),(-117,33),(-123,39),(-125,49),(-133,55),(-142,60),(-164,55)],
[(-80,8),(-71,13),(-61,10),(-52,4),(-48,0),(-35,-6),(-39,-17),(-41,-23),(-51,-28),(-54,-34),(-62,-40),(-66,-49),(-63,-55),(-71,-55),(-76,-47),(-71,-27),(-71,-18),(-79,-9),(-82,-2)],
[(112,-23),(115,-17),(129,-14),(130,-10),(139,-16),(143,-10),(150,-22),(154,-29),(147,-39),(134,-32),(116,-35)],[(130,-3),(140,-2),(150,-9),(145,-10)],[(96,5),(109,-6),(116,-8),(105,-8)],[(109,1),(117,7),(119,-4),(113,-4)],[(131,33),(142,44),(143,36)],
[(-180,-78),(-145,-77),(-118,-72),(-69,-68),(-58,-63),(-62,-72),(-5,-70),(20,-69),(70,-67),(98,-66),(148,-69),(180,-77),(180,-90),(-180,-90)]
]


def earth():
    n = 1024
    edge = np.zeros((n,n*2), np.uint8)
    for continent in LAND:
        pts = [[int((x+180)*n/180),int((90-y)*n/180)] for x,y in continent]
        cv2.fillPoly(edge,[np.array(pts,np.int32)],255)
    y,x = np.mgrid[:n,:n*2].astype(np.float32)
    latitude = 90-y*(180/n)
    def warp(src,a,b):
        return cv2.remap(src,x+a,y+b,cv2.INTER_LINEAR,borderMode=cv2.BORDER_WRAP).astype(np.float32)
    land = warp(edge,tile(n,70,2)*3+tile(n,340,2)*1.65,tile(n,106,2)*2.5+tile(n,413,2)*1.43)/255.
    broad = tile(n,27,2)
    mountains = np.abs(tile(n,53,2))*.39+np.abs(tile(n,140,2))*.27+np.abs(tile(n,300,2))*.19+np.abs(tile(n,570,2))*.15
    sand = np.clip(1.34-np.abs((np.abs(latitude)+broad*3+mountains*2)-27)/13.,0,1)
    sand *= np.clip((x-850)/200, .16, 1)
    snow = np.clip((np.abs(latitude)+4*broad+6*mountains-70)/6.,0,1)
    shallow = cv2.GaussianBlur(land,(0,0),6.5)
    cloud = np.zeros_like(land)
    for i,c in enumerate((9,17,32,72,156,291,628)):
        cloud += tile(n,c,2)*(.76**i)
    # Advect equatorial bands and cyclonic cloud systems with a latitude shear field.
    a,b = (tile(n,17,2)*17 + 32*np.sin(latitude*.21)), tile(n,31,2)*7
    for k in range(66):
        cx,cy = rng.uniform(0,2*n),rng.uniform(0,n)
        radius = rng.uniform(30,145)
        u,v=x-cx,y-cy
        d = np.exp(-(u*u+v*v)/(radius*radius))
        f = d*rng.uniform(.9,2.9)*np.sign(cy-n*.5)
        a += u*(np.cos(f)-1)-v*np.sin(f)
        b += v*(np.cos(f)-1)+u*np.sin(f)
    cloud = warp(cloud,a,b)
    opacity = np.clip(.08+cloud*.36+tile(n,668,2)*.067+.16*np.sin(latitude*.14)**2,0,1)
    opacity = np.clip(opacity*1.23,0,1)**1.28
    channels=[]
    for sea,reef,soil,arid in [(12,11,60,197),(52,112,87,163),(99,130,73,113)]:
        water=sea+reef*shallow+3*broad
        terra=soil*(1-sand)+arid*sand+21*mountains+5*broad
        plane = water*(1-land)+terra*land
        planet=plane*(1-snow*land)+snow*land*226
        channels.append(planet*(1-opacity)+opacity*244)
    save('home',*channels)


if __name__=='__main__':
    regolith()
    earth()
