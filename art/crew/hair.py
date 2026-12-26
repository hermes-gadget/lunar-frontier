"""Cropped hair under the seal of the communications cap."""
from suitkit import *

def style(b,role,m,rng,face_y):
    base=role+'Base'
    fibre=role+'Strand'
    def point(x,z,lift=0.):
        # Follow the brow plane even where the face tucks back into the hood.
        scarf=103.*sqrt(max(.01,1.-(x/94.)**2-((z-1693.)/135.)**2))-4.
        return V((x,max(face_y(m,x,z),scarf)+lift,z))*.001
    def lock(x0,z0,x1,z1,bend,wide,depth,curve=0.,count=3):
        def run(t,blend):
            x=x0+(x1-x0)*t+bend*sin(t*pi)
            z=z0+(z1-z0)*t+curve*sin(t*pi)
            ax=x1-x0+pi*bend*cos(t*pi)
            az=z1-z0+curve*pi*cos(t*pi)
            denom=max(1.e-4,sqrt(ax*ax+az*az))
            dx=-az/denom
            dz=ax/denom
            x+=dx*blend
            z+=dz*blend
            return x,z
        profile=[]
        for i in range(8):
            t=i/7
            x,z=run(t,0.)
            width=.17+(1.-t**3.54)*wide
            deep=.118+(1.-t**2.18)*depth
            profile.append((point(x,z,.39*deep),.001*width,.001*deep))
        loft(b,profile,base,6,Z if abs(x1-x0)>abs(z1-z0) else X)
        for j in range(count):
            side=rng.uniform(-.965,.964)
            length=rng.uniform(.884,1.097)
            radius=rng.uniform(.175,.391)
            path=[]
            for k in range(6):
                t=length*k/5
                h=side*wide*max(.08,1-t*t)
                x,z=run(t,h)
                curl=.31+.17*rng.random()
                lift=(1.17-.42*side*side)*depth*max(.06,1.-t**1.86)+curl
                r=radius*.001*(1.12-.98*(k/5.)**2)
                path.append((point(x,z,lift),r,r))
            loft(b,path,fibre if (j%3 or count==1) else base,4)
    # Temple wisps overlap the fabric edge and tuck beneath the earcups.
    for s in SIDES:
        for i in range(7):
            x=s*(61.4+i*2.23+rng.uniform(-.92,.96))
            z1={'Inez':1693.,'Sam':1702.,'Noor':1698.}[role]+abs(i-4)*4.+rng.uniform(-5.,4.)
            lock(x,1739.-i*.66,x+s*rng.uniform(4.2,8.1),z1,
                 s*(-3.84+.72*i),rng.uniform(2.14,4.54),2.64,3.2,4)
    if role=='Inez':
        for i in range(12):
            x=-56.+i*9.39
            shift=2.4*cos(.71*i)+rng.uniform(-2.62,2.)
            lock(x,1748.+shift,x-rng.uniform(7.,16.),1740.+shift+4.4*sin(pi*i/11),
                 rng.uniform(.32,3.12),rng.uniform(5.2,7.25),2.18,1.6,5)
        for i in range(4):
            lock(41.+5.3*i,1743.,59.+3.1*i,1722.+3.*i,-.88,3.28,2.54,3.81,4)
        lock(-31.,1746.,-49.,1729.,5.3,1.86,1.04,-.4,3)
    elif role=='Noor':
        for i in range(8):
            a=i/7.
            lock(-35.+29.*a,1744.+5.3*a,49.+18.*a,1738.-a*18.6,
                 13.5-8.2*a,4.74,3.21,-5.8+14.5*a,5)
        for i in range(4):
            lock(-28.-i*6.,1749.,-62.-i*1.04,1731.-5.*i,-5.1,4.43,3.18,1.61,3)
        lock(-41.,1746.,-51.,1709.,-9.38,1.1,1.04,-1.2,3)
        lock(-51.,1744.,-55.,1708.,-4.38,.721,.748,1.11,2)
    else:
        # Small overlapping curls and a cropped temple line.
        for i in range(21):
            x=(i-10)*6.34
            z=1745.-6.6*(x/64.)**2+rng.uniform(-1.61,.64)
            lock(x-2.,z+5.,x+rng.uniform(-1.6,2.4),z-rng.uniform(3.8,7.26),2.12,4.52,3.61,-1.2,2)
            for k in range(2):
                a=rng.random()*pi*2
                r=rng.uniform(2.14,4.67)
                strip=[]
                for h in range(8):
                    t=a+4.61*h/7.
                    p=point(x+r*cos(t),z+r*sin(t)-2.94,1.22+1.84*sin(pi*h/7.))
                    w=.001*(.15+1.28*sin(pi*h/7.))
                    strip.append((p,w,w))
                loft(b,strip,base if i%3 else fibre,5)
        for s in SIDES:
            for j in range(9):
                x=s*rng.uniform(62.,68.)
                z=1734.-4.32*j
                lock(x,z+3.4,x-s*.88,z-6.21,-s*rng.uniform(1.35,4.81),
                     rng.uniform(2.2,3.96),2.61,rng.uniform(-1.2,.4),2)
