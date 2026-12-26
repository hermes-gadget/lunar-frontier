"""Original, static lunar hypsometry and regolith for Lunar Frontier's approach shots.

Run with Python 3 + NumPy + OpenCV. Units are metres. North is -Z.
Each nested chart samples the same azimuthal equidistant projection about Rook.
No external maps, recordings or imagery.
"""
from pathlib import Path
import hashlib
import json
import math
import zlib

import cv2
import numpy as np

cv2.setNumThreads(3)
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/orbit"
OUT.mkdir(parents=True, exist_ok=True)
CHARTS = (
    # label, samples across, metres per texel
    ("highlands", 3072, 768),
    ("uplands", 2048, 144),
    ("terrace", 1536, 16),
)
F = np.float32


def ramp(d, start=0., end=1.):
    t = np.clip((d - start)/(end - start), 0., 1.)
    return t*t*(3.-2.*t)


def resample(a, old_step, n, step):
    """Pixel centres are half a cell inward. Never shift an inherited crater at tile edges."""
    t = ((np.arange(n, dtype=F)-(n-1)*.5)*(step/old_step)+(len(a)-1)*.5)
    x = np.broadcast_to(t, (n, n)).copy()
    return cv2.remap(a, x, x.T, cv2.INTER_CUBIC, borderMode=cv2.BORDER_REFLECT)


class Highland:
    def __init__(self, index, previous):
        name, n, self.step = CHARTS[index]
        self.name, self.n = name, n
        self.half = .5 * n*self.step
        self.rng = np.random.default_rng(96241043 + index)
        if previous is None:
            self.h = self.noise(8)*490. + self.noise(19)*300. + self.noise(36)*150.
            self.light = .978 + self.noise(7)*.037 + self.noise(24)*.024
            self.melt = np.zeros_like(self.h)
            # Worn massifs above the drowned floors of two very old impact basins.
            self.basin(-319000, 289000, 174000, .62, -.47)
            self.basin(371000, -172000, 127000, .68, .56)
            self.basin(318000, 480000, 154000, .86, -.22)
            self.basin(-655000, -235000, 267000, .78, -1.)
            self.basin(154000, 116000, 76500, .661, -.38)
            self.basin(-65000, 82800, 38900, .729, .25)
        else:
            h, light, melt, old_step = previous
            self.h = resample(h, old_step, n, self.step)
            self.light = resample(light, old_step, n, self.step)
            self.melt = np.clip(resample(melt, old_step, n, self.step),0.,1.)
        self.rough = np.zeros_like(self.h)
        self.index = index

    def noise(self, cells):
        a = self.rng.standard_normal((cells, cells), dtype=F)
        return cv2.resize(a, (self.n,self.n), interpolation=cv2.INTER_CUBIC)

    def bounds(self, x, z, radius, extent):
        cx = x/self.step+(self.n-1)*.5
        cz = z/self.step+(self.n-1)*.5
        r = radius/self.step
        k = extent*r
        sx = slice(max(0, int(cx-k)), min(self.n, int(cx+k)+2))
        sz = slice(max(0, int(cz-k)), min(self.n, int(cz+k)+2))
        u = (np.arange(sx.start,sx.stop,dtype=F)-cx)/r
        v = (np.arange(sz.start,sz.stop,dtype=F)[:,None]-cz)/r
        return (sz, sx), u, v

    def basin(self, x, z, radius, shade, bearing):
        box, u, v = self.bounds(x, z, radius, 2.2)
        a = np.arctan2(v,u)+bearing
        d = np.hypot(u,v)*(1.+.144*np.sin(2*a)+.047*np.sin(7*a)+.030*np.cos(11*a))
        h = self.h[box]
        fill = 1.-ramp(d + .00016*h,.73,1.08)
        h[:] = h*(1.-.74*fill) - 1225.*(1.-ramp(d,.62,1.32))
        h += (455.+158.*np.sin(13*a)+185.*np.cos(7*a))*np.exp(-((d-1.12)/.155)**2)
        self.light[box] *= 1.-(1.-shade)*fill
        self.melt[box] = np.maximum(self.melt[box],fill)

    def impact(self, x, z, radius, freshness, rays=0.):
        """Old impacts slump and darken. Young, complex craters get bright wall terraces and peaks."""
        large = radius/self.step > 5.
        box, u, v = self.bounds(x,z,radius,2.15 if large else 1.65)
        rng = self.rng
        phase = rng.uniform(-np.pi, np.pi)
        if large:
            a = np.arctan2(v,u)
            warp = (.034*np.sin(3*a+phase) + .024*np.cos(5*a-2.*phase) +
                    .015*np.cos(8*a+phase) + .009*np.sin(15.*a-phase) +
                    .005*np.sin(27.*a+4.*phase))
            d = np.hypot(u,v)*(1.+warp*(1.6-freshness) + .021*np.cos(2*a+phase))
            exposed = 1.+.16*np.cos(6*a+phase)+.10*np.cos(17*a+phase)+2.*warp
        else:
            d = np.hypot(u, v*(1.+.07*math.sin(phase)))
            exposed = 1.
        young = freshness
        # Dimensionless bowl-to-terraced-floor transition. Large craters increase in depth slowly.
        complex_wall = min(1., max(0., (radius - 6400.)/8400.))
        bowl = .03 + .40*complex_wall*young**.5
        strength = .16 + .84*young
        depth = min(radius*.30, 1900. + .019*radius)*strength
        rim = min(radius*.075, 540. + .006*radius)*strength
        floor = 1.-ramp(d, bowl, 1.01)
        lip = np.exp(-((d-.991)/(.118+.12*(1.-young)))**2)
        apron = ramp(d,.68,1.01)*(1.-ramp(d,.90,2.13 if large else 1.64))
        h = self.h[box]
        center = h[h.shape[0]//2, h.shape[1]//2]
        h -= (h-center)*floor*(.35+.48*young)
        h += rim*(.66*lip+.34*apron)*exposed - depth*floor
        if complex_wall > .05 and large:
            # Disturbed interior rim, offset terraces and a cluster of worn peaks.
            fold = (d+warp*.57-.23)*36.
            h += (np.sin(fold)+.32*np.sin(1.96*fold))*np.exp(-((d-.691)/.222)**2)*depth*.047*complex_wall
            peaks = np.zeros_like(h)
            for k in range(5):
                dx, dz = rng.uniform(-.125,.125,2)
                r = rng.uniform(.043,.122)
                peaks = np.maximum(peaks, np.exp(-((u-dx)**2+(v-dz)**2)/(r*r))*rng.uniform(.42,1.))
            h += peaks*depth*complex_wall*.72
        self.rough[box] += young*lip
        self.melt[box] *= 1.-young*.71*(lip+floor)
        self.light[box] += young*(.088*lip+.063*apron)*exposed
        self.light[box] += floor*(.046-.128*complex_wall)*young
        if rays and large:
            self.rays(x,z,radius,phase,rays)

    def rays(self, x,z,radius,phase,intensity):
        # Interrupted long rays of excavated, optically fresh debris, with asymmetric streaks.
        box, u, v = self.bounds(x,z,radius,7.4)
        a = np.arctan2(v,u)+phase
        d = np.hypot(u,v)
        strands = np.cos(13.*a+2.*np.sin(4.*a))+.37*np.sin(29.*a)+.31*np.cos(71.*a)
        rays = np.clip(strands+.33,0.,1.94)**3
        rays *= .16+.8*(.5+.5*np.cos(3.*a-phase))**2
        self.light[box] += intensity*(.055*rays+.19)*ramp(d,.79,1.03)*(1.-ramp(d,1.1,7.3))

    def chain(self, start, end, radius):
        rng = self.rng
        for j in range(19):
            t = rng.uniform()
            x, z = np.array(start)*(1.-t)+np.array(end)*t+rng.normal(size=2)*radius*.73
            self.impact(x,z,radius*rng.uniform(.32,1.0),rng.uniform(.21,.82))

    def features(self):
        if self.index == 0:
            # Primary silhouettes (metres). Keep the near-side launch wedge open.
            for x,z,r,f in [
                (-591,-317,113,.48), (-393, -31,111,.32), (228, -411,124,.56),
                (536, 187,148,.31), (-46,-363,94,.45), (132,382,91,.37),
                (-90, 388,86,.55), (457, 280,102,.33), (-259,-271,69,.72),
                (-118,191,81,.72), (-142,245,29,.81), (87,208,52,.87),
                (124,154,28,.72), (56,-165,58,.87), (-212,38,48,.81),
                (222,19,73,.54), (-487,291,67,.81), (-370,380,30,.97),
                (303,-121,36,.86), (-95,-81,38,.64), (-58,-78,19,.73),
            ]:
                self.impact(x*1000,z*1000,r*1000,f)
            self.chain((-243000,132000),(-108000,341000),6100)
            self.chain((292000,-279000),(416000,-75000),7500)
        elif self.index == 1:
            self.impact(24100,-9000,10400,.59)
            self.impact(-31000,32100,11500,.79)
            self.impact(9300,35200,8800,.76)
            self.impact(-8590,-12410,4760,.83)
            self.chain((18000,18300),(70000,46300),1200)
        else:
            self.impact(5360,720,1380,.71)
            self.impact(-5490,-4360,1200,.64)
            self.impact(1030,-6330,2010,.85)
            self.impact(-1780,5130,700,.88)
            self.chain((-4200,3900),(-9400,4800),139)

    def populate(self):
        rng = self.rng
        self.features()
        aged = ramp(self.noise(10)+.48*self.noise(17),-.81,1.46)
        for count,r0,r1 in [(48,24.,66.),(347,8.,26.),(1060,4.,9.),(4760,1.2,4.4)]:
            for _ in range(int(count*(self.n/2304)**2)):
                r = rng.uniform(r0,r1)*self.step
                x,z = rng.uniform(-self.half,self.half,size=2)
                if math.hypot(x,z)<1.25*r+max(3000.,self.step*12.):
                    continue
                # Overlapping, degraded craters dominate the ancient highlands.
                loc = (int((z+self.half)/self.step),int((x+self.half)/self.step))
                vitality = rng.random()**1.47
                if rng.random() < .76*self.melt[loc]+.35*aged[loc]:
                    continue
                vitality *= 1.-.34*self.melt[loc]-.22*aged[loc]
                self.impact(x,z,r,vitality)
        if self.index==0:
            self.impact(35700,134000,22100,.89,.72)
            self.impact(-278000,277000,16400,.95,1.13)
            self.impact(133000,-211000,33400,.97,.58)
        elif self.index==1:
            self.impact(37700,-41700,4500,.93,.72)
            self.impact(-11100,6400,2800,.96,.72)
        else:
            self.impact(1720,4460,532,.98,.84)

        # Unresolved mass wasting and fractured rims. Amplitudes fall with pixel size.
        scale = self.step**.87*.32
        weight = (.93+.91*np.clip(self.rough,0.,1.))*(1.-self.melt*.81)*(1.-.32*aged)
        # Discontinuous ridges among the oldest knotted scarps.
        crease = np.abs(self.noise(self.n//19)+.17*self.noise(self.n//6))
        self.h += np.exp(-2.7*crease)*weight*scale*1.45
        for interval,amplitude in [(33,1.07),(17,.78),(8,.53),(4,.29),(2,.19),(1,.087)]:
            n = self.noise(self.n//interval)
            self.h += n*weight*scale*amplitude
            self.light += n*.010
        self.light += self.noise(self.n)*.014
        self.rough = None

        # A chain of declining scarps makes room for the hand-authored polar campaign patch.
        t = (np.arange(self.n,dtype=F)-(self.n-1)*.5)*self.step
        d = np.hypot(t,t[:,None])
        if self.index == 0:
            self.h *= ramp(d,12000.,109000.)
        elif self.index == 1:
            self.h *= ramp(d,3600.,18750.)
        else:
            self.h *= ramp(d,1950.,5360.)
            self.landing_patch()
        print(self.name, "height",float(self.h.min()),float(self.h.max()),
              "albedo",float(self.light.min()),float(self.light.max()),flush=True)
        return self.h, self.light, self.melt, self.step

    def landing_patch(self):
        """Preserve each play site and open the campaign boundary into broken foothills."""
        a = np.vstack([np.frombuffer(zlib.decompress(
            (ROOT/f"assets/terrain/polar_{i}.lfh").read_bytes()),dtype="<f2").reshape(-1,6145)
                       for i in range(4)])
        ground = a.astype(F)
        n = 7040//self.step
        # Average to the scale of each orbital pixel, preserving the original datum and orientation.
        ground = cv2.resize(ground[:-1,:-1], (6144//self.step,)*2, interpolation=cv2.INTER_AREA)
        edge = np.abs(np.arange(-192,192,dtype=F)+.5)*self.step
        # region.py raises a square retaining ridge at 2250..3200 m to hide
        # the ground-level map limit. From above, continue the natural relief.
        ground -= 214.*ramp(np.maximum(edge,edge[:,None]),2250.,3200.)
        margin = n-len(ground)//2
        ground = np.pad(ground,margin,mode="reflect")
        patch = slice(self.n//2-n, self.n//2+n)
        x = (np.arange(-n,n,dtype=F)+.5)*self.step
        z = x[:,None]
        side = np.maximum(np.abs(x),np.abs(z))
        phi = np.arctan2(z,x)
        distance = np.hypot(x,z)
        def bump(cells):
            a = self.rng.standard_normal((cells,cells),dtype=F)
            return cv2.resize(a,ground.shape,interpolation=cv2.INTER_CUBIC)
        ridges = bump(13)*73.+bump(37)*21.+bump(65)*11.
        warp = distance + 227.*bump(9)+135.*bump(21)+355.*np.cos(phi*3.+.85)
        apron = np.exp(-((warp-3650.)/884.)**2)
        shoulder = apron*(96.+38.*np.sin(4.*phi)+60.*np.cos(7.*phi))
        shoulder += ridges*(1.-ramp(distance,3810.,6580.))
        shoulder *= ramp(side,2250.,3390.)
        weight = 1.-ramp(side+np.clip(bump(19)*141.,-290.,290.),2540.,4320.)
        block = self.h[patch,patch]
        block += (ground-block)*weight+shoulder

    def save(self):
        """Separate half-float relief from filtered slope and albedo to keep shadow rays stable."""
        h = self.h
        pixels = np.empty((self.n,self.n,4),dtype=np.uint8)
        for j,axis in enumerate((1,0)):
            slope = np.gradient(h,self.step,axis=axis)
            pixels[:,:,j] = np.clip(np.round(slope*255./1.52+128.),0.,255.)
        pixels[:,:,2] = np.clip(np.round(self.light*155.),0.,255.)
        pixels[:,:,3] = np.clip(np.round(255.-self.melt*186.),0.,255.)
        raw = np.ascontiguousarray(h,dtype="<f2").tobytes()+pixels.tobytes()
        return report(self.name,self.n,raw,cell_m=self.step,
                      heights_m=[round(float(v),2) for v in (h.min(),h.max())])


class Secondaries(Highland):
    """A seamless residual layer of impact chains, darker glass and broken rim detail."""
    def __init__(self):
        self.rng = np.random.default_rng(534722)
        self.pad = 96
        self.n = 1024+self.pad*2
        self.step = 1
        self.h = np.zeros((self.n,self.n),dtype=F)
        self.light = self.h.copy()
        self.rough = self.h.copy()
        self.melt = self.h.copy()

    def periodic(self, t):
        p = self.pad
        a = t.copy()
        a[p:2*p] += a[-p:]
        a[-2*p:-p] += a[:p]
        a[:,p:2*p] += a[:,-p:]
        a[:,-2*p:-p] += a[:,:p]
        return a[p:-p,p:-p]

    def detail(self, step):
        n = 1024//step
        a = self.rng.standard_normal((n,n),dtype=F)
        a = np.pad(a,2,mode="wrap")
        s = len(a)*step
        return cv2.resize(a,(s,s),interpolation=cv2.INTER_CUBIC)[2*step:-2*step,2*step:-2*step]

    def build(self):
        rng = self.rng
        for count,r0,r1 in [(38,11.,24.),(282,5.,11.),(852,2.7,5.),(6200,.9,2.72)]:
            for _ in range(count):
                x,z = rng.uniform(-512.,512.,2)
                self.impact(x,z,rng.uniform(r0,r1),rng.random()**1.45)
        for _ in range(8):
            x,z = rng.uniform(-401.,401.,2)
            self.chain((x,z),(x+rng.uniform(27.,97.),z+rng.uniform(-87.,87.)),3.1)
        h = self.periodic(self.h)
        pigment = self.periodic(self.light)
        for scale,amplitude in [(32,.24),(16,.128),(8,.076),(4,.052),(2,.022),(1,.013)]:
            n = self.detail(scale)
            h += n*amplitude
            pigment += n*.015
        pixels = np.empty((1024,1024,4),dtype=np.uint8)
        for j,axis in enumerate((1,0)):
            slope = (np.roll(h,-1,axis)-np.roll(h,1,axis))*.5
            pixels[:,:,j] = np.clip(np.round(slope*255./.84+128.),0.,255.)
        pixels[:,:,2] = np.clip(np.round(pigment*470.+128.),0.,255.)
        pixels[:,:,3] = np.clip(np.round(h*71.+180.),0.,255.)
        return report("secondaries",1024,pixels.tobytes())


def report(name,n,raw,**extra):
    payload = zlib.compress(raw,6)
    assert len(payload) < 50*1024*1024
    (OUT/(name+".lfh")).write_bytes(payload)
    print(name,len(payload),"bytes",flush=True)
    return dict(name=name,edge_samples=n,**extra,sha256=hashlib.sha256(payload).hexdigest())


if __name__=="__main__":
    source = None
    charts = []
    for i in range(len(CHARTS)):
        chart = Highland(i,source)
        source = chart.populate()
        charts.append(chart.save())
    charts.append(Secondaries().build())
    Path(__file__).with_name("survey.json").write_text(json.dumps(charts,indent=2)+"\n")
