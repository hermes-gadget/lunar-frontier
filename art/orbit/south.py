"""Reproject NASA LRO LOLA south-polar heights into the flight chart.

Run with a local copy of LDEM_45S_400M.IMG. Only the two derived, compressed
height/slope tables are shipped. See README.md for origin, scale and credit.
"""
import argparse
import hashlib
from pathlib import Path
import zlib

import numpy as np

SOURCE_SHA256 = "e591460494c6678577e8416f94d4a2fda089e111363f4793ac8d7fac355d5a56"
RADIUS = 1_737_400.
LAT = np.radians(-82.39)
OUTPUT = Path(__file__).resolve().parents[2]/"assets"/"orbit"


def sample(heights, x, z):
    """Azimuthal equidistant east/south metres to PDS pixel registration."""
    # Exponential map from the site at 0 E, then stereographic projection
    # from the opposite pole. Column +X east, row +Z toward the south pole.
    arc = np.hypot(x, z)/RADIUS
    spread = np.sinc(arc/np.pi)/RADIUS
    east = x*spread
    north = -z*spread
    up = np.cos(arc)
    y = up*np.sin(LAT) + north*np.cos(LAT)
    toward_earth = up*np.cos(LAT) - north*np.sin(LAT)
    pixels = (2*RADIUS/400.)/(1.-y)
    col = 3599.5+pixels*east
    row = 3599.5-pixels*toward_earth
    assert col.min() >= 0 and row.min() >= 0 and col.max()<7199 and row.max()<7199
    i, j = col.astype(np.int32), row.astype(np.int32)
    u, v = col-i, row-j
    return .5*((1.-v)*((1.-u)*heights[j,i]+u*heights[j,i+1]) +
               v*((1.-u)*heights[j+1,i]+u*heights[j+1,i+1]))


def reprojection(heights, n, cell, steps):
    coord = (np.arange(n)-(n-1)*.5)*cell
    h = np.empty((n,n), dtype=np.float32)
    # Bound working memory independently of the source extent.
    offsets = ((np.arange(steps)+.5)/steps-.5)*cell
    for start in range(0,n,48):
        strip = h[start:start+48]
        x, z = coord[None,:], coord[start:start+48,None]
        strip[:] = sum(sample(heights, x+i, z+j) for i in offsets for j in offsets)/(steps*steps)
    return h


def store(name, chart, cell):
    # Physical elevations use the original datum. Heights stay half floats
    # throughout the pipeline. East/south rise over run uses 1/160 steps.
    z, x = np.gradient(chart, cell)
    gradients = np.stack([x,z], axis=-1)
    slopes = np.clip(np.rint(160*gradients)+128,0,255).astype('u1')
    metres = chart.astype('<f2')
    raw = metres.tobytes()+slopes.tobytes()
    assert np.max(np.abs(chart-metres)) <= 4.0
    assert np.mean(np.abs(gradients-(slopes.astype('f4')-128)/160)) < .003
    data = zlib.compress(raw,6)
    (OUTPUT/(name+'.lfh')).write_bytes(data)
    print(name, chart.shape[0], cell, chart.min(), chart.max(), len(data), hashlib.sha256(data).hexdigest())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    source = parser.parse_args().source
    with source.open('rb') as file:
        digest = hashlib.sha256()
        for block in iter(lambda: file.read(2**20), b''):
            digest.update(block)
    if digest.hexdigest() != SOURCE_SHA256:
        parser.error("Use LDEM_45S_400M.IMG v2.0, not a different datum or map scale")
    heights = np.memmap(source, dtype='<i2', mode='r', shape=(7200,7200))
    assert (heights.min(),heights.max()) == (-18249,14041)
    # The pole lies due south. At the exact pole the four central samples
    # have equal weights. This also checks the longitude and line direction.
    pole = sample(heights, 0., (np.pi/2+LAT)*RADIUS)
    assert np.isclose(pole, heights[3599:3601,3599:3601].mean()*.5)
    print("Pole, Rook (m)",pole,sample(heights,0.,0.))
    store('polar_range',reprojection(heights,512,400,1),400)
    store('polar_cap',reprojection(heights,1536,1200,3),1200)


if __name__ == "__main__":
    main()
