"""Fixture drawings use operator's right, altitude, depth toward operator.
The operator stands on +Y in Blender and -Z in Godot.
"""
from math import pi, sin, cos, tau
from fabricate import Basis, wall, X, Y, Z, V, transverse, hose
import fabricate as kit

F=wall('y',1)
T=Basis((0,0,0),-X,-Y)
P=F.p
high=True

def begin(name,rich):
    global high
    high=rich
    kit.RENDER_DETAIL=rich
    kit.part(name if rich else name+'Lite')

def pad(face,pt,size,mat,r=.015,b=.003):
    if not high:
        r=0 if r<.014 else r
        b=0
    face.plate(pt,size,mat,r,b,3 if high else 1)

def box(x,h,d,w,t,l,m,r=.016,b=.003):
    pad(F,(x,h,d),(w,t,l),m,r,b)

def top(x,h,d,w,l,t,m,r=.02,b=.004):
    pad(T,(x,-d,h),(w,l,t),m,r,b)

def ring(face,pt,r,ir,t,m,n=24):
    face.rim(pt,r,ir,t,m,n if high else min(n,10),.0015 if high else 0.)

def disk(face,pt,r,t,m,n=20):
    face.disc(pt,r,t,m,n if high else min(n,10),.0015 if high else 0.)

def tube(a,b,r,m,n=14):
    face,length=transverse(P(*a),P(*b))
    disk(face,(0,0,0),r,length,m,n)

def strut(a,b,w,t,m):
    face,length=transverse(P(*a),P(*b))
    pad(face,(0,0,0),(w,t,length),m,.009,.003)

def cable(points,r,m):
    hose([P(*p) for p in points],r,m,10 if high else 6)

def word(face,text,x,y,z,h=.03,m='white'):
    face.label(text,x,y,z,h,m,weight=.13,width=.65,gap=.21)

def path(face,points,d,t,m):
    for a,b in zip(points,points[1:]):face.line(a,b,d,t,m)

def paint(face,x,y,d,w,t,m):
    face.ink([(x-w/2,y-t/2),(x+w/2,y-t/2),(x+w/2,y+t/2),(x-w/2,y+t/2)],d,m)

def circle(face,x,y,d,r,m,n=12):
    face.ink([(x+r*cos(tau*i/n),y+r*sin(tau*i/n)) for i in range(n)],d,m)

def drawer(x,h,d,w,t,m='shell',trim='orange'):
    box(x,h,d,w,t,.028,m,.019)
    box(x,h+.11*t,d+.018,w*.54,.042,.021,'graphite',.014)
    box(x,h+.11*t,d+.033,w*.47,.021,.013,trim,.008)
    if high:
        F.stud(x+.417*w,h,d+.014,.01)
        for i in range(4):
            paint(F,x-.424*w+i*.012,h,d+.0146,.006,.031 if i%3 else .023,'slate')

def pilot(x,h,d,label):
    box(x,h,d,.243,.061,.019,'rubber',.014)
    word(F,label,x-.028,h,d+.0107,.022)
    disk(F,(x+.084,h,d+.014),.018,.011,'pilot',16)

def adjustable_foot(x,h,d):
    disk(T,(x,-d,.018),.072,.036,'rubber')
    tube((x,.026,d),(x,h,d),.037,'iron')
    if high:ring(T,(x,-d,h*.62),.052,.034,.022,'bright',16)

def optic(face,x,y,z,r):
    disk(face,(x,y,z),r,.034,'rubber')
    disk(face,(x,y,z+.019),r*.83,.009,'visor')
    if high:
        ring(face,(x,y,z+.026),r*.93,r*.77,.014,'bright')
        circle(face,x-r*.26,y+r*.32,z+.024,r*.25,'mint')

def screen(face,w,h):
    pad(face,(0,0,0),(w,h,.066),'graphite',.026,.006)
    pad(face,(0,0,.034),(w-.022,h-.022,.009),'rubber',.016)
    pad(face,(0,0,.040),(w-.053,h-.055,.009),'smoke',.012)
    if high:
        face.studs(0,0,.034,w-.026,h-.026,.006)
        for i in range(3):
            paint(face,.5*w-.06-.023*i,-h*.5+.018,.039,.017,.005,'pilot')

def beverage(x,d,h,mat,name):
    # A small thermos, with a sipper lid and a folding thumb latch.
    T.radial((x,-d,h),[(.042,0),(.049,.007),(.054,.123),(.049,.133)],mat,24 if high else 10)
    disk(T,(x,-d,h+.133),.057,.019,'rubber')
    top(x,h+.147,d-.019,.056,.028,.012,'orange',.006)
    if high:
        ring(T,(x,-d,h+.019),.051,.046,.02,'bright')
        cable([(x+.042,h+.106,d),(x+.086,h+.097,d),(x+.088,h+.049,d),(x+.05,h+.03,d)],.009,'graphite')
        paint(F,x,h+.079,d+.053,.068,.033,'white')
        word(F,name,x,h+.078,d+.054,.016,'blue')
