"""Author the solar highlands as one reproducible height field.
Run from a checkout with Python 3, numpy and OpenCV. Positive Z is south.
"""
from pathlib import Path
import math
import zlib
import json
import cv2
import numpy as np

cv2.setNumThreads(3)
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/terrain"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(47563087)
EXTENT = 3072
COARSE = 1537
SIZE = 2 * EXTENT + 1
M = dict(Landing_Bench=(0, 0), Kiln_Quarry=(-70, -57), Sun_Saddle=(99, -76),
         Cold_Cut=(-583, -705), Switchback_Pass=(-1180, -485), Glass_Flats=(1300, -1430),
         Far_Spur=(-1850, 1730), Departure_Terrace=(1370, 850))


def noise(n, cells):
    return cv2.resize(rng.standard_normal((cells, cells), dtype=np.float32),
                      (n, n), interpolation=cv2.INTER_CUBIC)


def falloff(d, start=0.0, end=1.0):
    t = np.clip((d - start) / (end - start), 0, 1)
    return (1 - t) ** 2 * (1 + 2 * t)


def crater(grid, cx, cz, radius, depth, rim, irregular, step):
    """Degraded terraces, a raised disturbed lip, lopsided ejecta and a filled floor."""
    x, z = (cx + EXTENT) / step, (cz + EXTENT) / step
    r = radius / step
    margin = math.ceil(r * 2.9)
    sx = slice(max(0, int(x) - margin), min(grid.shape[1], int(x) + margin + 1))
    sz = slice(max(0, int(z) - margin), min(grid.shape[0], int(z) + margin + 1))
    u = (np.arange(sx.start,sx.stop,dtype=np.float32) - x) / r
    v = (np.arange(sz.start,sz.stop,dtype=np.float32)[:,None] - z) / r
    a = np.arctan2(v,u)
    phase = rng.uniform(-np.pi, np.pi)
    warp = irregular * (np.sin(a*3 + phase) + 0.55*np.cos(a*5-3*phase) +
                        0.46*np.sin(a*7+phase*2) + 0.22*np.cos(a*13))
    d = np.hypot(u,v)*(1 + warp)
    k = 1.0 + .21*np.sin(2*a+phase) + 1.3*warp
    cavity = falloff(d, rng.uniform(.02,.36), .995)
    lip = np.exp(-((d-1.0)/.17)**2) * .68
    skirt = falloff(d, .87, 2.45) * (1-falloff(d,.64,1.02)) * .36
    if radius > 100:
        # Interrupted scallops worn into the inside wall by slumps.
        cavity += np.exp(-((d-.72+.04*np.cos(4*a))/.055)**2) * .033 * (1+np.sin(a*8+phase))
    grid[sz,sx] += (lip+skirt)*rim*k - cavity*depth


def brush(field, path, shoulder, blend, step):
    """Cut a broad, imperfect valley through the highlands for the surveyed routes."""
    dist = np.full_like(field, 1.e6)
    base = np.zeros_like(field)
    curve = []
    pts = np.array([path[0]] + path + [path[-1]], dtype=np.float32)
    for k in range(1, len(pts)-2):
        a,b,c,d = pts[k-1:k+3]
        # Round natural ridge crests and leave room to steer around slumps.
        for t in np.linspace(0,1,9,endpoint=False,dtype=np.float32):
            point = b + .5*t*((c-a) + t*((2*a-5*b+4*c-d)+t*(3*(b-c)+d-a)))
            curve.append(tuple(map(float,point)))
    path = curve + [path[-1]]
    for seg in range(len(path)-1):
        x0,z0,h0 = path[seg]
        x1,z1,h1 = path[seg+1]
        pad = shoulder+blend
        sx = slice(max(0,int((min(x0,x1)+EXTENT-pad)/step)), min(len(field),int((max(x0,x1)+EXTENT+pad)/step)+1))
        sz = slice(max(0,int((min(z0,z1)+EXTENT-pad)/step)), min(len(field),int((max(z0,z1)+EXTENT+pad)/step)+1))
        x = np.arange(sx.start,sx.stop,dtype=np.float32)*step-EXTENT
        z = np.arange(sz.start,sz.stop,dtype=np.float32)[:,None]*step-EXTENT
        dx, dz = x1-x0,z1-z0
        t = np.clip(((x-x0)*dx+(z-z0)*dz)/(dx*dx+dz*dz),0,1)
        d = np.hypot(x-x0-t*dx,z-z0-t*dz)
        closer = d < dist[sz,sx]
        base[sz,sx][closer] = (h0+t*(h1-h0))[closer]
        dist[sz,sx][closer] = d[closer]
    # Distort the shoulder without disturbing the central traversable corridor.
    width = blend*(1 + np.clip(noise(len(field),27)*.15 + noise(len(field),49)*.09,-.45,.55))
    blendmap = falloff(dist,shoulder,shoulder+width)
    delta = (base-field)*blendmap
    field += cv2.GaussianBlur(delta, (0,0), 2.2, borderType=cv2.BORDER_REPLICATE)


def macro():
    n = COARSE
    x = np.linspace(-EXTENT,EXTENT,n,dtype=np.float32)
    z = x[:,None]
    # Striated massifs and slopes down to a lower, partially flooded impact basin.
    h = noise(n,7)*31 + noise(n,14)*17 + noise(n,28)*8
    h += (1-np.abs(noise(n,10)))*10 + noise(n,64)*3.4
    def ridge(cx,cz,angle,l,w,amt):
        c,s = np.cos(angle),np.sin(angle)
        u,v = (x-cx)*c+(z-cz)*s,(z-cz)*c-(x-cx)*s
        u += noise(n,17)*l*.063
        v += noise(n,19)*w*.18 + noise(n,48)*w*.045
        shape = np.exp(-((u/l)**2 + (np.abs(v)/w)**1.45)).astype(np.float32)
        return shape * (amt + noise(n,26)*amt*.115 + noise(n,64)*amt*.035)
    for args in [(-1190,-1750,-.79,1380,350,245),(-1860,-80,.78,1770,360,153),
                 (880,-880,.64,910,268,138), (1990,1660,1.4,1700,516,177),
                 (380,1600,-.8,856,248,165), (-1300,1480,-.5,1730,384,186),
                 (-576,336,-1.03,590,150,80), (409,-398,.91,350,156,70),
                 (-430,-370,.71,413,147,44), (101,-1110,-.17,510,190,68),
                 (620,2310,.37,1200,386,202),(1550,-2350,-.55,990,290,162)]:
        h += ridge(*args)
    border = np.maximum(np.abs(x),np.abs(z))
    h += (1-falloff(border,2250,3200))*(214+noise(n,20)*51 + noise(n,46)*22)
    for args in [(-1000,-600,535,115,54,.029),(-581,-800,214,49,21,.039),
                 (1500,-1370,693,127,45,.026),(-1790,1795,442,99,31,.062),
                 (-145,760,412,90,33,.025),(560,-1800,317,88,36,.046),
                 (1120,456,436,60,29,.044),(-800,152,179,41,18,.046),
                 (121,-371,154,40,14,.04), (-269,-125,73,17,6,.054)]:
        crater(h,*args,step=4)
    for _ in range(245):
        cx,cz = rng.uniform(-EXTENT,EXTENT,2)
        r = rng.uniform(6,13)**2
        crater(h,cx,cz,r,r*rng.uniform(.04,.24),r*rng.uniform(.025,.1),.041,4)
    # Keep the sightline to Earth open in the narrow saddle between the northern peaks.
    h -= np.maximum(h-(.064*np.abs(z)+7),0)*falloff(np.abs(x)/(.2*np.abs(z)+48),.4,1.4)*(z<0)
    h *= 1-falloff(np.hypot(x,z),138,489)
    h += 2.9*falloff(np.hypot(x-99,z+76),6,68)
    h -= 1.8*falloff(np.hypot(x+77,z+68),16,64)
    corridors = [
        [(0,0,0), (-120,-180,-5),(-320,-240,-10),(-440,-395,4),(-486,-562,-10),(-583,-705,-37)],
        [(-583,-705,-37),(-716,-694,-43),(-908,-490,-58),(-1100,-372,-43),(-1180,-485,-32)],
        [(-1180,-485,-32),(-1220,-176,15),(-910,84,32),(-539,136,17),(-246,155,3),(0,0,0)],
        [(0,0,0),(225,-142,6),(411,-183,18),(782,-467,29),(1164,-640,7),(1364,-986,-34),(1300,-1430,-93)],
        [(0,0,0),(-374,350,26),(-765,649,43),(-1246,526,87),(-1539,828,97),(-1620,1288,48),(-1850,1730,30)],
        [(0,0,0),(440,120,13),(610,337,12),(807,618,1),(1066,820,24),(1370,850,44)]
    ]
    for i, path in enumerate(corridors):
        brush(h,path,26 if i!=2 else 44,230 if i!=2 else 286,4)
    # Folding at a range of wavelengths retains a natural surface across the easements.
    h += noise(n,47)*2.1+noise(n,88)*1.34+noise(n,183)*.61+noise(n,385)*.25+noise(n,791)*.12
    near = falloff(np.hypot(x,z),100,290)
    h *= 1 - near*.78
    h += 3.9*falloff(np.hypot(x-99,z+76),5,59) - 1.65*falloff(np.hypot(x+78,z+66),9,37)
    return h.astype(np.float32)


def landing(h):
    # Secondary craters, parallel chains, a readable eastern prospect and a western lip.
    for args in [(60,-101,26,3.5,1.52,.042),(-117,-67,31,5,1.95,.03),
                 (-45,-104,14,2,1.1,.067),(26,-52,12,1.48,.7,.033),
                 (44,-55,4.4,.95,.39,.074),(-31,-40,7,1.38,.60,.032),
                 (-48,-26,9,1.5,.76,.065),(16,-23,2.2,.36,.21,.055),
                 (-26,22,4.1,.47,.39,.05),(7.6,-22.0,1.55,.2,.09,.08),
                 (-9,-26,2.1,.27,.14,.04)]:
        crater(h,*args,step=1)
    sites = [(0,0,14,58),(-70,-57,10,17),(99,-76,10,27),(-583,-705,14,45),
             (-1180,-485,16,43),(1300,-1430,28,100),(-1850,1730,26,58),(1370,850,70,143)]
    for x,z,r,q in sites:
        s,t = z+EXTENT,x+EXTENT
        sub = h[s-q:s+q+1,t-q:t+q+1]
        d = np.arange(-q,q+1,dtype=np.float32)
        if (x,z)==(0,0):
            # A designated flat bed plus a close build area for the first modules.
            a = np.maximum(np.abs(d+2)-17,0)
            b = np.maximum(np.abs(d[:,None]+3)-12,0)
            dist = np.hypot(a,b)
            sub *= 1-falloff(dist,0,24)*.985
            sub *= 1-falloff(np.maximum(np.abs(d)-9,np.abs(d[:,None]+3)-11),0,6)
        else:
            target = float(sub[q,q])
            sub += (target-sub)*falloff(np.hypot(d,d[:,None]),r,q)*.998
    return h


def refine(a):
    """Interpolate four samples per interval with exact slope on a plane.

    Pixel-centred image resizing moved survey sites by up to 1.5 m and
    introduced an artificial repeating grade. The field stores vertices.
    Evaluate the cubic Hermite curve at the actual one-metre stations.
    """
    b = np.empty(((len(a)-1)*4+1, a.shape[1]), dtype=np.float32)
    tangent = np.empty_like(a)
    tangent[1:-1] = .5*(a[2:]-a[:-2])
    tangent[0] = a[1]-a[0]
    tangent[-1] = a[-1]-a[-2]
    b[::4] = a
    for i in (1, 2, 3):
        t = i/4
        q = (1-t)
        b[i::4] = (a[:-1]*(1+2*t)*q*q + a[1:]*(1+2*q)*t*t
                   + tangent[:-1]*(t*q*q) - tangent[1:]*(q*t*t))
    return b


def main():
    ramp = np.arange(16, dtype=np.float32)[:,None]*4
    assert np.allclose(np.diff(refine(ramp), axis=0), 1)
    h = refine(refine(macro().T).T)
    assert h.shape == (SIZE,SIZE)
    for n,amp in ((1850,.068),(3700,.032),(6145,.011)):
        h += noise(SIZE,n)*amp
    for _ in range(6200):
        cx,cz = rng.uniform(-EXTENT,EXTENT,2)
        r = rng.uniform(1.55,5.8)**2
        if np.hypot(cx,cz)<147:
            continue
        crater(h,cx,cz,r,r*rng.uniform(.048,.24),r*rng.uniform(.018,.092),rng.uniform(.025,.074),1)
    landing(h)
    assert np.isfinite(h).all()
    meta = {"samples": SIZE, "spacing":1, "range":[float(h.min()),float(h.max())], "sites":{}}
    for name,(x,z) in M.items():
        y = float(h[EXTENT+z,EXTENT+x])
        meta['sites'][name] = [x,round(y,2),z]
    for i in range(4):
        # Binary16 keeps millimetre relief at the bench. Split into four files
        # to keep the editable archive and runtime repository practical.
        first,last = 1536*i, (1536*(i+1) if i<3 else SIZE)
        src = h[first:last].astype('<f2').tobytes()
        packed = zlib.compress(src,6)
        path = OUT / f"polar_{i}.lfh"
        path.write_bytes(packed)
        print(path.name, len(packed), flush=True)
    print(meta)
    (ROOT/'art/terrain/relief.json').write_text(json.dumps(meta,indent=2)+'\n')


if __name__ == '__main__':
    main()
