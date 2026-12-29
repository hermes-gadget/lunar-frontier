"""Paint the complete unmasked face directly in the Traverse bind frame.

One 1024-square cell per sitter at 5.45 x 4.2 texels/mm. Upper landmarks
share their recipe and random stream with the original masked portraits.
No photo source, resampled cheek strips or copied lip swatches.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from portrait_maps import CAST, SIDE, TILE, HALF, TOP, BOTTOM, pigment, field, stamp

OUT = Path(__file__).resolve().parents[2] / 'assets/crew'
# lip half-width, Cupid's bow height, fullness, mouth slope, smile, nasal scale
FEATURES = [(25.8, 1.28, 1.00, -.052, 3.64, 1.0),
            (28.2, .91, 1.21, .018, 1.94, 1.10),
            (24.1, 1.59, .89, -.024, 2.83, .94)]


def paint(name, index, measure):
    rng = np.random.default_rng(4476 + index)
    face, relief = pigment(name, measure, rng)
    yy, xx = np.indices((SIDE, SIDE), dtype='f')
    x = ((xx + .5) / SIDE - .5) * HALF * 2.
    y = TOP - (yy + .5) * (TOP - BOTTOM) / TILE
    r = np.abs(x)
    span, cupid, scale, slope, smile, nasal = FEATURES[index]
    f = r / span
    bow = np.exp(-((f - .27) / .24) ** 2)
    crease = np.clip((1.86 - f) / .86, 0, 1)
    crease = crease**2 * (3 - 2 * crease)
    line = 1615 + crease * (smile * np.minimum(f*f, 1) + slope*x + .46*bow)
    h = (y - line) / scale
    end = np.clip(1. - f**1.83, 0, 1)**.74
    upper, lower = (5.18 + cupid * bow) * end, 5.36 * end
    vermilion = np.clip(np.minimum(h + lower, upper - h) + .55, 0, 1) * np.clip((1.05 - f) * 11, 0, 1)
    c = np.zeros((SIDE, SIDE, 3), 'f') + np.array(measure['skin'], 'f')

    def brush(delta, mask):
        c[:] += np.array(delta, 'f') * mask[..., None]

    def noise(n):
        return np.asarray(Image.fromarray(field(rng, n, n)).resize((SIDE, SIDE), Image.Resampling.BILINEAR))

    # Under-plane of the nose, alar crease, cheek hollow and pad of the chin.
    fold = r - (17*nasal + .374*(1645 - y) - .003*(1632 - y)**2)
    brush((-7, -5, -4), stamp(x, y-1644, 14*nasal, 4.2))
    # The nostril is a recessed curved shadow under the ala, not a
    # separate dark mesh jutting out from the cheek.
    wing = r / nasal - 8.7
    brush((-45, -31, -23), stamp(wing, y-1646.5-.24*wing+.074*wing**2, 3.4, 1.39))
    brush((-22, -16, -12), stamp(wing, y-1646.7-.24*wing+.074*wing**2, 2.5, .76))
    brush((-13, -10, -9), stamp(r-14*nasal, y-1648, 2.6, 4.3))
    brush((-10, -11, -8), stamp(fold, y-1630, 2.8, 15.4))
    brush((5, -3, -3), stamp(fold-6, y-1635, 8, 16))
    brush((-6, -5, -5), stamp(x, y-1632, 3.2, 7))
    brush((6, 5, 3), stamp(r-4.7, y-1631, 2.8, 10))
    brush((-16, -13, -10), stamp(x, y-1605, 17, 3.8))
    brush((7, 4, 2), stamp(x, y-1594, 18, 8))
    brush((-32, -23, -19), np.clip((r-48)/31, 0, 1))
    brush((-18, -16, -12), np.clip((1592-y)/24, 0, 1))
    brush((-8, -4, -4), stamp(r-43, y-1615, 16, 13))
    # Pigment and furrows converge towards the mouth corners.
    lines = np.sin(6.4*x + .213*h + noise(47)) + .47*np.sin(2.7*x - .5*h)
    brush([(2,-38,-23), (2,-22,-10), (5,-33,-20)][index], vermilion)
    brush((-18,-12,-11), vermilion*np.clip(h*.45, 0, 1))
    brush((14,10,10), vermilion*stamp(x,h+2.8,16,1.1))
    brush((4,3,3), lines*vermilion)
    brush((-56,-39,-29), stamp(x,h,span*1.03,.69)*np.clip((1.12-f)*12,0,1))
    brush((-28,-21,-16), stamp(r-span,h,2.7,1.81))
    grain = noise(252)
    pore = field(rng, SIDE, SIDE)
    brush((1.7,2.2,2.5), noise(63))
    brush((2.3,2.1,2.0), grain + .73*pore)
    brush((2.1,3.4,2.6), noise(33))
    if index == 0:
        brush((-34,-25,-18), np.clip(noise(211)-1.46,0,1)*stamp(r-38,y-1649,28,15))
    elif index == 1:
        stipple = np.clip(grain + pore*.56 - .75,0,1)
        beard = np.clip((1610 + .53*r - y)*.083,0,1)*(1-vermilion)
        brush((-22,-13,-6), beard*(.32+stipple))
    else:
        brush((-48,-33,-28), stamp(x+35,y-1627,.93,.86))
    height = .154*pore + .268*grain + .21*vermilion*lines
    height -= 1.24*stamp(x,h,span,.61)+.71*stamp(fold,y-1630,1.9,13)
    dy, dx = np.gradient(height)
    n = np.stack((-.18*dx,.18*dy,np.ones_like(dx)),axis=-1)
    n /= np.linalg.norm(n,axis=-1,keepdims=True)
    n = (n+1)*127.5
    # The source pigment includes the pressure mask's broad contact shadow
    # 36 mm below the eyes. Fade back to that palette above the gasket.
    mix = np.clip((y[:TILE]-measure["z"]+39.)/24.,0,1)[...,None]
    mix = mix*mix*(3.-2.*mix)
    c[:TILE] += mix*(np.asarray(face)-c[:TILE])
    n[:TILE] += mix*(np.asarray(relief)-n[:TILE])
    # Opaque albedo carries micro-roughness in alpha, sampled independently.
    rough = .621 + .023*grain - .153*vermilion - .089*stamp(x,y-1657,16,23)
    rough += .058*stamp(r-39,y-1660,24,21)
    # Slight pigment valley at the commissures. A softer transition is
    # important for the oblique view, where mouth corners wrap the cheeks.
    c += np.array([-8,-7,-6], 'f') * stamp(r-span,h,4.8,3.4)[...,None]
    # Give the nape its own midtone wash. Keep pore response continuous
    # along the rim behind each ear.
    rear = np.clip((1569-y)/9.,0,1)[...,None]
    # The shared throat UVs use the lower 36 mm of this same tile.
    # Fine follicle stipple and a broader warm/cool wash carry down from
    # the jaw without duplicating the portrait or its mouth pigments.
    nape = np.array(measure['skin'], 'f') * .873
    nape = nape + noise(26)[...,None]*np.array([3.2,2.8,2.7], 'f')
    nape += noise(84)[...,None]*np.array([2.1,1.7,1.2], 'f')
    nape -= np.clip(pore+grain*.37-1.3,0,1)[...,None]*np.array([10,7,5], 'f')
    c += rear * (nape + (grain+pore)[...,None]*2.2 - c)
    return np.dstack([c, rough*255]), n


if __name__ == '__main__':
    colour = Image.new('RGBA', (SIDE, SIDE*len(CAST)))
    normals = Image.new('RGB', colour.size)
    for k, (name, params) in enumerate(CAST.items()):
        for atlas, pixels in zip((colour, normals), paint(name, k, params)):
            atlas.paste(Image.fromarray(np.clip(np.rint(pixels), 0, 255).astype('uint8')), (0, k*SIDE))
    colour.save(OUT/'unmasked.png')
    normals.save(OUT/'unmasked_n.png')
