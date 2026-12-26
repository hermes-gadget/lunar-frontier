"""Common equipment and coordinates for the two 10 m pressure modules."""
from math import pi,tau,cos,sin
import bpy
from fabricate import X,Y,Z,V,TOP,Basis,wall,part,rod,bar,hose,flex,sheet,MATERIALS,UV_REPEAT
from hatches import crest
import finish

PORTS={}
LAMPS={}
COLLISION=[]
ANCHORS={}
BAYS=(-3.51,-1.17,1.17,3.51)
PEOPLE=(('Inez',1.17,'inez','FIELD SERVICE'),('Sam',-1.17,'sam','BIOLOGY'),
        ('Noor',-3.51,'noor','FLIGHT'))
WALL=3.746
OUTER=4.126
MODULE='Crew'
CODE='C02'
ROLE='QUARTERS'
TRIM='bay'


def reset(workshop):
    global MODULE,CODE,ROLE,TRIM
    PORTS.clear()
    LAMPS.clear()
    COLLISION.clear()
    ANCHORS.clear()
    MODULE='Workshop' if workshop else 'Crew'
    CODE='W03' if workshop else 'C02'
    ROLE='WORKSHOP' if workshop else 'QUARTERS'
    TRIM='mint' if workshop else 'bay'


def pigments():
    finish.make()
    for name,source,pigment,glow in [
        ('greenhouse','bay','608E58',0),('ocean','blue','36598D',0),
        ('inez','bay','F56024',0),('sam','bay','149F95',0),('noor','bay','9A71DC',0),
        ('silt','indigo','A76141',0),('willow','indigo','237D79',0),
        ('iris','indigo','7151AB',0),('seaglass','mint','8CCCBB',0),
        ('sprout','pale','8AD3C6',0),('plum','indigo','68516D',0),
        ('mist','pale','BCADDA',0),('sand','quilt','CEAD83',0),
        ('regolith','graphite','786C5F',0),('rock','slate','9B9DA1',0),
        ('vein','blue','654C46',0),('earth','mint','317DBD',0),
        ('peach','bay','E5844B',0),('dawn','gold','FFBC6B',2.6),('tomato','leaf','EA4927',0),
        ('sky','aqua','A1D8FF',2.8),('garden','soft','FFE1CF',2.9),
        ('lilac','aqua','D6B0FF',2.0),('leaflight','green','C1F585',1.4),
    ]:
        mat=MATERIALS[source].copy()
        rgb=finish.linear(pigment)
        mat.name='Wing_'+name
        mat.diffuse_color=(*rgb,1)
        bs=mat.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=(*rgb,1)
        if glow:
            bs.inputs['Emission Color'].default_value=(*rgb,1)
            bs.inputs['Emission Strength'].default_value=glow
        MATERIALS[name]=mat
        UV_REPEAT[name]=UV_REPEAT.get(source,1.)


def gcoords(p):
    return [round(float(v),5) for v in [p[0],p[2],-p[1]]]


def marker(suffix,p):
    key=MODULE+suffix
    assert key not in PORTS,key
    PORTS[key]=tuple(p)
    return key


def anchor(suffix,p,kind,facing,approach=None):
    """The position is the interaction datum. Facing is a Godot-space unit vector."""
    key=marker(suffix,p)
    ANCHORS[key]=dict(kind=kind,facing=facing)
    if approach:
        entry=MODULE+approach
        assert entry in ANCHORS and ANCHORS[entry]['kind']=='stand',entry
        ANCHORS[key]['approach']=entry


def lamp(suffix,p,target,rgb,power,size):
    key=marker('Light'+suffix,p)
    LAMPS[key]=dict(target=gcoords(target),rgb=list(rgb),watts=power,span=list(size))


def hitbox(name,p,dimensions,driver=None):
    """Box centroids in authoring coordinates, dimensions in full metres."""
    dx,dy,dz=dimensions
    assert min(dx,dy,dz)>0
    box={'name':MODULE+name,'centre':gcoords(p),'size':[round(s,5) for s in [dx,dz,dy]]}
    if driver:
        box['follows']=MODULE+driver
    COLLISION.append(box)


def bay(side,centre):
    return wall('x',-side,-WALL,-side*centre)


def surface(f,z):
    return Basis(f.p(0,z,0),f.u,-f.n)


def plate_label(f,text,x,y,z,w,h,bg='blue',fg='white',bar_color=None):
    f.plate((x,y,z),(w,h,.025),bg,.026,.005)
    margin=.092 if bar_color else .04
    height=min(h*.493,(w-margin)/max(len(text)*.952,1))
    if bar_color:
        f.plate((x-w*.5+.048,y,z+.014),(.028,h*.64,.016),bar_color,.007,.002,1)
    f.label(text,x+(.031 if bar_color else 0),y,z+.015,height,fg,gap=.268,weight=.135)


def louver(f,x,y,z,w,h,rows,case='graphite',blade='iron'):
    g=f.at(x,y,z)
    g.plate((0,0,0),(w,h,.081),case,.046,.011,4)
    g.plate((0,0,.039),(w-.071,h-.071,.022),'chute',.022,.004)
    pitch=(h-.137)/rows
    for i in range(rows):
        sub=Basis(g.p(0,pitch*(i-(rows-1)*.5),.063),g.u,g.v*.762-g.n*.648)
        sub.plate((0,0,0),(w-.139,pitch*.914,.019),blade,.008,.002,1)
    g.studs(0,0,.043,w-.061,h-.059,.013,hero=True)


def screen(f,x,y,z,w,h,tilt=.098):
    base=Basis(f.p(x,y,z),f.u,f.v*cos(tilt)-f.n*sin(tilt))
    base.plate((0,0,-.022),(w+.114,h+.115,.11),'slate',.064,.011,5)
    base.frame((0,0,.021),(w+.098,h+.095,.051),(w,h),'graphite',.037,.018,.007,4)
    base.plate((0,0,.034),(w+.031,h+.031,.017),'smoke',.027,.003)
    base.plate((w*.37,-h*.5-.026,.045),(.091,.012,.011),'aqua',.005,.001,1)
    base.studs(0,0,.046,w+.057,h+.052,.011,hero=True)
    return base.at(0,0,.044)


def keys(f,x,y,z,w=.47,rows=4):
    h=rows*.037+.048
    g=f.at(x,y,z)
    g.plate((0,0,.007),(w,h,.026),'blue',.026,.005)
    span=(w-.034)/12
    for j in range(rows):
        for k in range(12):
            if j==0 and 3<=k<=7:
                continue
            q=.036*(j-(rows-1)/2)
            a=(k-5.5)*span
            g.plate((a,q,.029),(span-.004,.032,.023),
                    'bay' if (j,k)==(1,11) else 'graphite' if j else 'slate',.005,.002,1)
            g.line((a-.005,q),(a+.004,q),.041,.003,'white')
    g.plate((-.5*span,-.036*(rows-1)/2,.029),(span*4.85,.032,.023),'slate',.005,.002,1)


def sample_bottle(g,x,y,z,height=.21,mt='mint',cap='slate'):
    f=g.at(x,y,z)
    r=height*.247
    f.radial((0,0,0),[(.8*r,0),(r,.014),(r,.695*height),(.948*r,.748*height),
                     (.511*r,.819*height),(.48*r,.913*height)],mt,18)
    f.disc((0,0,.923*height),r*.644,.144*height,cap,14)
    f.disc((0,0,.47*height),r*1.012,.183*height,'sheet',18)
