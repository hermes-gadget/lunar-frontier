"""Millimetre measurements and local pigmentation for the three sitters."""

# Positions are expressed on the right half of the face. Each side has its
# own lid and brow contour, including a slight habitual raised brow.
CAST={
    'Inez': dict(centre=30.7,z=1698.2,aperture=14.2,tilt=1.23,upper=4.04,lower=4.06,depth=111.7,
       nasal=13.3,arch=6.17,brow=15.3,raise_=.71,skin=(197,134,100),hair=(72,41,33),
       iris=(76,49,31),fibre=(129,84,55),hair_dark='36241f',hair_light='6c4230'),
    'Sam': dict(centre=32.8,z=1696.6,aperture=14.94,tilt=.68,upper=4.28,lower=4.45,depth=113.6,
       nasal=15.6,arch=4.56,brow=16.1,raise_=-.48,skin=(142,85,62),hair=(35,23,20),
       iris=(63,39,29),fibre=(103,67,38),hair_dark='1d1717',hair_light='3c2927'),
    'Noor': dict(centre=31.6,z=1699.1,aperture=14.63,tilt=1.66,upper=4.26,lower=3.91,depth=110.4,
       nasal=12.1,arch=6.36,brow=18.5,raise_=.63,skin=(182,120,83),hair=(37,23,23),
       iris=(64,74,54),fibre=(126,114,74),hair_dark='211d21',hair_light='473539'),
}
TOP=1762.
BOTTOM=1640.
HALF=94.
SIDE=1024
TILE=512
ATLAS=2048
LENS=320
EYE=23.5

def brow(measure,t,side):
    # Inner edge to fine lateral tip.
    return measure['z']+measure['brow']+measure['raise_']*side+measure['arch']*(4*t*(1-t))**1.375-4.16*t*t*t

def opening(m,s,u):
    z=m['z']+s*.226+m['tilt']*u
    t=max(0.,1.-u*u)
    return (z-m['lower']*t**.724*(1+.138*u),
            z+m['upper']*t**.653*(1-.201*u+.037*s))
