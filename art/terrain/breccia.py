"""Bake an original chipped, jointed rock surface for the steepest polar walls.

The tile spans ten metres. RG encodes signed relief detail. Blue and alpha
carry packed reflectance variation and cavity attenuation respectively.
"""
from pathlib import Path
import math

import cv2
import numpy as np
from PIL import Image

cv2.setNumThreads(2)
N = 2048
TILE = 10.
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/terrain/breccia.png"
rng = np.random.default_rng(40904)
X, Y = np.meshgrid(np.arange(N, dtype=np.float32), np.arange(N, dtype=np.float32))


def sample(data, x, y):
    return cv2.remap(data, x, y, cv2.INTER_CUBIC, borderMode=cv2.BORDER_WRAP)


def noise(freq, cross=1):
    grid = rng.standard_normal((freq * cross, freq), dtype=np.float32)
    return sample(grid, X * freq / N, Y * (freq * cross / N))


def soften(src, sigma):
    pad = math.ceil(sigma * 3) + 2
    arr = cv2.copyMakeBorder(src, pad, pad, pad, pad, cv2.BORDER_WRAP)
    return cv2.GaussianBlur(arr, (0, 0), sigma)[pad:-pad, pad:-pad].copy()


def piece(dst, points, colour, closed, width=1):
    points = np.round(points).astype(np.int32)
    low, high = points.min(0), points.max(0)
    dx, dy = [0], [0]
    if low[0] < width:
        dx.append(N)
    if high[0] >= N - width:
        dx.append(-N)
    if low[1] < width:
        dy.append(N)
    if high[1] >= N - width:
        dy.append(-N)
    for u in dx:
        for v in dy:
            shifted = points + np.array([u,v], dtype=np.int32)
            if closed:
                cv2.fillConvexPoly(dst, shifted, colour)
            else:
                cv2.polylines(dst, [shifted], False, colour, width)


def splinters(scale, number):
    chips = np.zeros_like(X)
    for _ in range(number):
        center = rng.uniform(0., N, 2)
        axes = np.array([1., rng.uniform(.23, .96)])
        radius = scale * (.18 + .85 * rng.random() ** 2.2)
        angle = rng.uniform(-.75,.66) + rng.choice([-.18, -.18, -.18, .55])
        c, s = math.cos(angle), math.sin(angle)
        rays = np.arange(8) * math.tau / 8 + rng.random() * .5
        prism = np.column_stack((np.cos(rays),np.sin(rays)))
        prism *= axes * radius * rng.uniform(.49,1.15,(len(rays),1))
        points = np.round(prism @ np.array([[c,s],[-s,c]]) + center).astype(np.int32)
        face = cv2.convexHull(points).reshape(-1,2)
        piece(chips, face, float(rng.uniform(-.42, .89)), True)
    return chips


def joints(count, span, width):
    # Impacts open two main families of discontinuities. Some crack tips
    # throw off subsidiary fissures and die away before the next joint.
    seam = np.zeros_like(X)
    for _ in range(count):
        start = rng.uniform(0., N, 2)
        azimuth = rng.choice([-.16, -.16, -.29, .92, 1.3, 2.13]) + rng.normal(0.,.17)
        length = span * rng.uniform(.26,1.4)
        hops = 3 + int(length/51)
        angle = azimuth + rng.normal(0.,.185,hops)
        steps = np.column_stack((np.cos(angle),np.sin(angle))) * length / hops
        points = np.vstack((start, start + np.cumsum(steps, axis=0)))
        amp = float(rng.uniform(.39,1.0))
        piece(seam, points, amp, False, width)
        if rng.random()<.55:
            p = points[hops//2]
            direction = azimuth + rng.choice([-1.04,.68,1.3])
            tip = np.array([math.cos(direction),math.sin(direction)]) * length
            piece(seam,[p,p+tip*.14,p+tip*.22+steps[-1]*.45],amp*.81,False)
    return seam


def warp():
    return noise(7)*12. + noise(25)*4.9 + noise(74)*2.3 + noise(250)*1.05 + noise(719)*.61


def bake():
    u, v = X + warp(), Y + warp()
    joint = sample(joints(108,404,4),u,v).clip(0.,1.)
    hair = sample(joints(712,98,2),u+.55,v-.45).clip(0.,1.)
    plates = sample(splinters(142,271),u,v)
    clasts = sample(splinters(24,5400),X+noise(170)*1.9,Y+noise(183)*1.57)
    breadth = noise(6)
    fines = noise(15,2)
    cut = np.clip(.62 + .25*breadth + .17*noise(59), .03, 1.)
    chips = np.clip(.55 - .29*breadth + .26*fines, .06, 1.)
    # Coherent uplift, brittle bevels, chips and agglutinates. The height
    # gradient is measured in texel units before normalization.
    slabs = soften(plates,2.6)*cut
    toes = soften(clasts,.82)*chips
    seam = (soften(joint,7.1)*22. + soften(joint,1.36)*3.5 +
            soften(hair,2.)*4.4 + soften(hair,.78)*1.42)*cut
    ridges = np.abs(noise(21,2) + .44*noise(46,2))
    flecks = np.maximum(noise(720)-1.06,0.)
    speck = rng.standard_normal(X.shape,dtype=np.float32)
    hills = (14.*noise(8) - 2.83*ridges + 2.15*noise(35) + 1.1*noise(84,2) +
             .73*noise(166) + .51*noise(361) + .31*noise(811))
    height = hills + 11.*slabs + 2.*toes - seam + .25*flecks + .12*speck
    dx = (np.roll(height,1,axis=1)-np.roll(height,-1,axis=1))*.5
    dy = (np.roll(height,1,axis=0)-np.roll(height,-1,axis=0))*.5
    scale = 127.5 / np.sqrt(1.+dx*dx+dy*dy)
    mineral = .38*breadth + .21*fines + .25*noise(77) + .16*noise(215)
    albedo = 128. + mineral*42. + slabs*49. + toes*54. + speck*7. + flecks*20.
    cavity = np.maximum(soften(height,4.2) - height,0.)
    occlusion = 255. - cavity*36. - seam*11. - hair*26. - joint*33.
    packed = np.stack((127.5+scale*dx,127.5+scale*dy,albedo,occlusion.clip(17.,255.)),axis=-1)
    packed = np.rint(packed).clip(0.,255.).astype(np.uint8)
    print("Breccia", N, "pixels,", TILE, "m. Channel means", packed.mean((0,1)).round(2))
    for axis in (0,1):
        gradient = np.abs(np.diff(packed.astype(np.float32),axis=axis))
        gap = np.abs(packed.take(0,axis=axis).astype(np.float32)-packed.take(-1,axis=axis))
        ratio = gap.mean(0)/gradient.mean((0,1))
        print("Border / mean step", axis, ratio.round(2))
        if np.max(ratio)>1.32:
            raise ValueError("Visible tile boundary")
    Image.fromarray(packed).save(OUT, compress_level=6)


if __name__=="__main__":
    bake()
