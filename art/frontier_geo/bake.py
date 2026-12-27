"""Author the Rook polar massif. Rebuild with python3 art/frontier_geo/bake.py."""
import json
import math
import sys
import zlib
from pathlib import Path

import cv2
import numpy as np
import skyline

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "art/terrain"))
import region as sculpt

OUT = ROOT / "assets/frontier_geo"
OUT.mkdir(exist_ok=True)
cv2.setNumThreads(2)
sculpt.rng = rng = np.random.default_rng(211986)
sculpt.EXTENT = 8000
n = 4001
step = 4
x = np.arange(n, dtype="f")*step-8000
z = x[:, None]
noise, fall = sculpt.noise, sculpt.falloff

# Keep the surveyed entrances, sites and map legend in one coordinate system.
# east, south, nominal level, primary mineral direction, ice offset
districts = [
    [0,0,0,.34,-685,-870],
    [-4020,-3380,151,-.92,1410,920],
    [3892,-3300,-95,1.39,-583,580],
    [3932,3680,41,2.35,1090,-840],
    [-4212,3812,85,3.04,-1150,-439],
]
# Name, x/z, heading, half-length, inner half-width, drop, geology.
caves = [
    ["Lacuna Gallery",452,-770,-.4,91,12,17,"basalt"],
    ["The Crucible",-1060,420,.1,74,10,14,"iron"],
    ["Diver's Bell",-3650,-3880,.87,105,15,19,"skylight"],
    ["Frost Columns",3440,-2812,1.63,129,16,24,"ice"],
    ["The Keel",4240,2840,-.61,78,15,15,"iron"],
    ["Hollow Steps",-4032,3592,1.1,83,9,14,"skylight"],
    ["Knife Edge",2144,1320,-1.03,136,8,26,"basalt"],
    ["Silver Lung",-1876,-1584,.77,108,17,19,"ice"],
    ["The Organ",-2696,6180,-.37,124,18,24,"iron"],
    ["Cold Harbour",5240,-5532,-.44,141,12,25,"ice"],
    ["Rain of Glass",-5776,-1556,.03,83,14,14,"skylight"],
    ["Cairn Hollow",1496,-4384,1.19,98,11,16,"basalt"],
    ["Twin Needles",6484,4588,1.8,128,13,23,"skylight"],
    ["Ember Vein",-6144,4368,-.97,147,14,29,"iron"],
    ["The Orrery",0,-7556,-.24,158,19,30,"skylight"],
    ["Far Meridian",-7680,208,.88,132,15,22,"basalt"],
    ["Northglass",7648,-20,-.61,99,13,17,"ice"],
    ["Tranquil Vault",28,7712,.38,148,19,27,"iron"],
    ["The Long Night",-7156,-7376,-.46,164,17,30,"ice"],
    ["Relay Eight",7512,7536,-1.14,112,12,21,"basalt"],
]

def window(cx, cz, rad):
    i,j = round((cx+8000)/step),round((cz+8000)/step)
    b = math.ceil(rad/step)+2
    a = np.s_[max(0,j-b):j+b+1,max(0,i-b):i+b+1]
    return a, x[a[1]]-cx, z[a[0]]-cz

def ridge(cx,cz,angle,length,width,rise):
    a,u,v=window(cx,cz,2.4*length)
    c,s=math.cos(angle),math.sin(angle)
    p,q=(u*c+v*s)/length,(v*c-u*s)/width
    ripple = cv2.resize(rng.standard_normal((25,25),dtype='f'),p.shape[::-1],interpolation=cv2.INTER_CUBIC)
    worn = cv2.resize(rng.standard_normal((65,65),dtype='f'),p.shape[::-1],interpolation=cv2.INTER_CUBIC)
    q += ripple*.124 + np.sin(p*4.9)*.25
    h[a] += rise*(1+ripple*.102+worn*.041)*np.exp(-(p*p+np.abs(q)**1.39))*fall(np.hypot(u,v)/length,1.78,2.38)

def shelf(cx,cz,target,inner,outer):
    a,u,v=window(cx,cz,outer)
    d=np.hypot(u,v)
    h[a] += (target-h[a])*fall(d,inner,outer)

def impact(cx,cz,r,d,rise):
    sculpt.crater(h,cx,cz,r,d,rise,.038,step)

h = noise(n,8)*36 + noise(n,19)*19 + noise(n,37)*10
h += noise(n,70)*5 + noise(n,140)*2.4 + noise(n,285)*1.08
for _ in range(54):
    ridge(*rng.uniform(-8050,8050,2),rng.uniform(-1.6,1.6),rng.uniform(680,2150),rng.uniform(244,690),rng.uniform(52,189))
for feature in [
    (-1210,-1300,-.47,1460,341,219),(850,-920,.71,920,310,173),
    (-4010,-3490,-.82,2060,488,159),(3750,-2940,-.3,1600,580,76),
    (4130,3570,-.66,1810,292,112),(3360,3280,-.66,1380,400,141),
    (-4400,3500,.38,1540,579,99),(-5410,3520,1.51,915,288,109),
    (-1100,2140,.94,1270,590,184),(570,-403,.99,477,163,95),
    (-429,-428,.45,518,135,68),(40,861,.16,531,155,78)]:
    ridge(*feature)
for item in [(3780,-3100,1510,212,82),(-610,1160,518,111,31),(2160,2710,1010,149,71),
             (-1270,-5620,1110,188,92),(6240,-560,1201,159,65),(-5340,4820,611,111,47),
             (-311,-157,102,23,8),(177,-423,144,29,11)]:
    impact(*item)
for _ in range(1560):
    cx,cz=rng.uniform(-8000,8000,2)
    r=rng.uniform(6,15)**2
    impact(cx,cz,r,r*rng.uniform(.048,.23),r*rng.uniform(.02,.097))
h += (1-fall(np.maximum(abs(x),abs(z)),7050,8150))*(163+noise(n,33)*37+noise(n,113)*12)
# Natural approaches to the five landing districts. Undisturbed routes have
# graded saddles and shadowed valleys rather than artificial flat roads.
for i,(cx,cz,y,_,ix,iz) in enumerate(districts):
    shelf(cx,cz,y,184,924 if i!=1 else 831)
    ridge(cx+359,cz-281,[.86,1.46,-.4,-1.15,-.5][i],367,124,[51,44,109,97,58][i])
    ridge(cx-444,cz-317,-.38,367,114,[55,45,114,108,94][i])
    if i==2:
        ridge(cx+74,cz+445,.14,661,164,133)
    impact(cx-152,cz-138,54,7,3.3)
    impact(cx+82,cz-104,29,4,2.1)
    # One lower ridge for drivers on their first ice run.
    tx,tz=cx+ix,cz+iz
    end=h[round((tz+8000)/step), round((tx+8000)/step)].item()
    target=float(np.clip(end,y-0.105*math.hypot(ix,iz),y+0.105*math.hypot(ix,iz)))
    for t in np.linspace(0,1,85):
        arc=math.sin(math.pi*t)*.11
        dx,dz=cx+ix*t+iz*arc,cz+iz*t-ix*arc
        a,u,v=window(dx,dz,192)
        h[a]+=(y+(target-y)*t-h[a])*.21*fall(np.hypot(u,v),30,177)
    shelf(tx,tz,target,24,138)
    shelf(cx,cz,y,132,290)
for _ in range(8700):
    cx,cz=rng.uniform(-8000,8000,2)
    if any((cx-a)**2+(cz-b)**2<218**2 for a,b,*_ in districts):
        continue
    r=rng.uniform(9,35)
    impact(cx,cz,r,r*rng.uniform(.025,.173),r*rng.uniform(.03,.093))
for _,cx,cz,_,length,*_ in caves:
    level=h[(cz+8000)//step,(cx+8000)//step]
    shelf(cx,cz,float(level),length+12,length*2.5)
h += noise(n,496)*.44 + noise(n,969)*.197 + noise(n,1844)*.099 + noise(n,3234)*.052
for cx,cz,y,*_ in districts:
    dz = cz-z
    # Keep Earth visible at 7.35 degrees through a saddle between the peaks.
    h -= np.maximum(h-(y+.071*dz),0)*fall(abs(x-cx)/(.15*abs(dz)+54),.44,1.53)*(dz>0)
    impact(cx+19,cz-31,9,.98,.43)
    impact(cx-42,cz-77,20,2.92,1.39)
    impact(cx-45,cz-23,12,1.46,.61)
    shelf(cx,cz,y,13,29)
    shelf(cx+48,cz+28,y+.4,18,44)
    shelf(cx-73,cz+49,y-.65,26,64)
# 1 m secondary relief with aperiodic fine shader detail. Blend four copies
# to close the boundary, preventing a periodic step under traction wheels.
d=noise(1024,180)*.062+noise(1024,417)*.023+noise(1024,811)*.010
sculpt.EXTENT=512
for _ in range(231):
    cx,cz=rng.uniform(-465,465,2)
    radius=rng.uniform(1.7,8.2)
    sculpt.crater(d,cx,cz,radius,radius*rng.uniform(.022,.102),radius*rng.uniform(.017,.045),.067,1)
f=fall(abs(np.arange(1024,dtype="f")-512),430,510)
d*=f*f[:,None]
for cx,cz,*_ in districts:
    p=(np.arange(1024)-cx+512)%1024-512
    q=(np.arange(1024)-cz+512)%1024-512
    d *= 1-fall(np.hypot(p,q[:,None]),9,21)
for label,arr in [("massif",h),("drift",d)]:
    assert np.isfinite(arr).all()
    raw=zlib.compress(arr.astype("<f2").tobytes(),6)
    (OUT/(label+".lfh")).write_bytes(raw)
    print(label,arr.shape,arr.min(),arr.max(),len(raw))
(OUT/"survey.json").write_text(json.dumps(dict(districts=districts,caves=caves),indent=2)+"\n")
skyline.bake()
