"""Shared workshop details and runtime anchors for the launch complex."""
from math import pi,cos,sin,sqrt
from fabricate import X,Y,Z,TOP,V,Basis,part,wall,bar,rod,hose
from common import marker,beacon,status
from metallurgy import contact,PROXIES,control,lamps_on
from cold import stencil
import flight

LIGHTS={}


def godot(p):
    return [round(p[0],6),round(p[2],6),round(-p[1],6)]


def lamp(name,p,target,rgb,energy,radius):
    marker(name,p)
    LIGHTS[name]=dict(position=godot(p),target=godot(target),
                      colour_srgb=rgb,energy=energy,radius=radius)


def solid(name,centre,size,driver=None,rotation=None):
    contact(name,centre,size)
    if driver:
        PROXIES[-1]['driver']=driver
    if rotation:
        PROXIES[-1]['rotation_degrees']=rotation


def slope(name,start,end,width,thickness,axis,angle):
    a,b=V(start),V(end)
    length=(b-a).length
    n=(b-a).normalized()
    side=-X if axis=='X' else -Y
    incline=Basis((a+b)/2,side,n)
    center=incline.p(0,0,-thickness*.5)
    solid(name,center,(width,length,thickness) if axis=='X' else (length,width,thickness),
          rotation=[angle,0,0] if axis=='X' else [0,0,angle])
    return incline,length


def handrail(a,b,height=1.056,pieces=3,colour='orange',skirt=True):
    a,b=V(a),V(b)
    stride=(b-a)/pieces
    if skirt:
        bar(a+Z*.071,b+Z*.071,.055,.142,'graphite',.009,.003)
    for i in range(pieces+1):
        p=a+i*stride
        rod(p-Z*.016,p+Z*height,.032,'slate',10,0)
        rod(p+Z*.011,p+Z*.182,.046,'iron',10,0)
        rod(p+Z*(height-.197),p+Z*height,.033,colour,10,0)
        TOP.plate(p,(.113,.114,.061),'titanium',.021,.003,2)
    for h,r,mt in [(.507,.022,'satin'),(height,.037,colour)]:
        rod(a+h*Z,b+h*Z,r,mt,12,.003)


def sign(face,text,w,h,base='indigo',fg='white',accent='orange',letter=.437):
    face.plate((0,0,0),(w,h,.078),'graphite',h*.119,.009,4)
    face.plate((0,0,.033),(w-.053,h-.044,.043),base,h*.098,.007,4)
    face.studs(0,0,.055,w-.132,h-.119,min(.026,h*.032),hero=True)
    height=min(h*letter,(w-.228)/(.884*len(text)))
    stencil(face,text,0,.041*h,.059,height,fg,.197,.137)
    if accent:
        face.plate((0,-h*.323,.055),(w*.708,h*.071,.014),accent,.009,.003,2)


def signal_pair(face,prefix,width=.678):
    face.plate((0,0,0),(width,.211,.088),'graphite',.031,.005)
    face.plate((0,0,.048),(width-.034,.167,.051),'rubber',.026,.004)
    for i,t in enumerate((-1,1)):
        p='LaunchHold' if i else 'LaunchReady'
        control(p,'Amber exclusion sector when armed.' if i else 'Cool white standby indication.')
        face.plate((t*width*.228,0,.073),(width*.39,.104,.033),'gold' if i else 'guide',.016,.002)
    part(prefix)


def foot(g,bottom,top,diameter=.61):
    r=diameter*.5
    g.disc((0,0,bottom+.046),r,.092,'graphite',16,.006)
    g.disc((0,0,bottom+.095),r*.904,.06,'satin',16,.004)
    g.disc((0,0,(bottom+top)/2),r*.591,top-bottom,'iron',16,.003)
    g.disc((0,0,top-.033),r*.697,.094,'orange',16,.003)
    for i in range(6):
        a=g.at(0,0,0,pi*i/3)
        a.stud(r*.739,0,bottom+.128,.021)


def lightbar(g,w,prefix='LaunchFlood',tone='task'):
    g.plate((0,0,0),(w,.185,.167),'iron',.039,.006)
    g.plate((0,0,.079),(w-.042,.146,.044),'rubber',.031,.004)
    control(prefix,'Exterior floodlights when powered.')
    for k in [-1,0,1]:
        g.plate((w*.301*k,0,.102),(w*.273,.11,.028),tone,.014,.002,2)
