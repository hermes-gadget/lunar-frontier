"""Common instrument, color and transfer standards for Phase 2 installations."""
from fieldkit import *
from mathutils.bvhtree import BVHTree

ROOT=Path(__file__).resolve().parent
DEST=ROOT.parents[1]/'assets/volatiles'
RESOURCE={'water':('2077dd','a3ccff'),'oxygen':('27b881','8cebc9'),'hydrogen':('a060de','d7baff'),'heat':('dc6a29','ffdc9c')}
def palette():
    coatings()
    # One purpose-built atlas for the volatile family. Shared surface fields
    # remain the same calibrated scale as the utilities and lander.
    plate=materials['stencil'][0]
    old=images.pop('stencil')
    n=next(n for n in plate.node_tree.nodes if n.type=='TEX_IMAGE')
    n.image=images['stencil']=bpy.data.images.load(str(ROOT/'maps/volatile_stencil.png'))
    LABELS.clear()
    LABELS.update(json.loads((ROOT/'maps/volatile_stencil.json').read_text()))
    bpy.data.images.remove(old)
    bpy.data.materials.remove(materials.pop('wafer')[0])
    bpy.data.images.remove(images.pop('wafer'))
    for key,(base,light) in RESOURCE.items():
        mat(key,base,.27,.365)
        mat(key+'Pin',light,.06,.31,strength=1.6)
    mat('shell','d9dbd6',.16,.402)
    mat('rubber','18222a',.29,.421)
    mat('silver','e4e3df',.77,.358,'blanket',.83,normal=.573)
    mat('warm','b85b28',.74,.38)
    mat('ceramic','eae6db',.18,.41)
    mat('tray','343f4d',.59,.33)
    for name,(m,_) in materials.items():
        if not m.name.startswith('LF_Field_'): m.name='LF_Process_'+name

def annulus(b,p,axis,r,t,w,m,n=24):
    b.turn(p,axis,[(-w*.5,r-t),(-w*.5,r-.007),(-w*.38,r),(w*.38,r),(w*.5,r-.007),
                   (w*.5,r-t),(-w*.5,r-t)],m,n,True,False)

def flanged(b,a,end,r,mat='titanium',stripe='seal',n=12):
    a=V(a)
    axis=(V(end)-a)
    h=axis.length
    b.turn(a,axis,[(0,r*1.31,'titanium'),(.037,r*1.33,'seal'),(.052,r*1.18,'alloy'),(.073,r*1.14,mat),
       (h*.689,r,'armor'),(h*.718,r*1.081,stripe),(h*.854,r*1.073,'titanium'),(h-.058,r*1.09,'ink'),
       (h-.011,r*1.22,'alloy'),(h,r*1.22,'armor')],mat,n)

def handwheel(b,p,f,r,name='Bypass',mat='orange'):
    p=V(p)
    b.turn(p,f[2],[(-.054,.079,'seal'),(.034,.081,'brass'),(.073,.051,'armor'),(.093,.048,'titanium')],'ink',14)
    v=Module(name,local(p,f,0,0,.118),motion='Valve handwheel. Rotate around the shaft, limited to a quarter turn.')
    q=v.origin
    v.shaft(q-f[2]*.024,q+f[2]*.021,.049,'titanium',18)
    annulus(v,q,f[2],r,.028,.039,mat,24)
    for j in range(3):
        a=j*2*pi/3+.26
        axis=f[0]*cos(a)+f[1]*sin(a)
        v.shaft(q,q+axis*(r-.011),.015,mat,8)
        v.bolt(q+axis*(r-.024)+f[2]*.015,f[2],.016,'alloy')
    v.bolt(q+f[2]*.018,f[2],.05,'alloy',True)
    return v

def instrument(b,p,f,key,caption,start='Level',segments=5):
    p=V(p)
    b.box(p,(.356,.797,.112),'ivory',.066,.013,f)
    b.box(local(p,f,0,.013,.058),(.292,.697,.056),'black',.039,.007,f)
    b.tag(caption,local(p,f,0,.244,.089),.199,.066,f)
    b.tag('bar',local(p,f,0,-.276,.088),.169,.037,f)
    for j in range(segments):
        q=local(p,f,.013,(j+.5)*.419/segments-.227,.094)
        b.box(q,(.193,.33/segments,.023),'seal',.009,.003,f)
        b.box(local(q,f,-.117,0,.007),(.026,.019,.009),'titanium',.003,0,f)
        lamp=Module(start+str(j+1),q+f[2]*.019,motion='Hide when stored amount falls below this band. Bands count from lowest at 1.')
        lamp.box(lamp.origin,(.158,.275/segments,.017),key+'Pin',.007,.003,f)
    ringposts(b,p+f[2]*.055,f,.259,.703,.013)

def badge(b,p,f,label):
    p=V(p)
    b.box(p,(1.242,.389,.107),'ink',.067,.011,f)
    b.box(local(p,f,0,0,.057),(1.187,.312,.042),'bone',.054,.008,f)
    b.tag(label,local(p,f,-.098,.053,.081),.804,.124,f)
    b.tag(label+'sub',local(p,f,-.141,-.078,.081),.706,.066,f)
    b.tag('wingb',local(p,f,.433,.005,.082),.244,.183,f)
    ringposts(b,p+f[2]*.081,f,1.098,.231,.013)

def transfer(label):
    """Ground frame, through-track and visible interlock shared across the line."""
    b=Module('Saddle')
    b.box((0,0,.468),(4.612,3.421,.384),'ink',.248,.034)
    b.box((0,0,.679),(4.67,3.493,.134),'mist',.188,.019)
    b.box((0,0,.837),(4.719,3.461,.235),'armor',.16,.026)
    for sx in (-1,1):
        for sy in (-1,1):
            p=V((sx*1.94,sy*1.467,0))
            cleat(b,p.x,p.y,.31,.31,'orange')
            b.box(p+Z*.331,(.681,.619,.196),'titanium',.096,.017)
            b.box(p+Z*.808,(.674,.598,.224),'ink',.087,.016)
            for k in (-1,1):
                b.bolt(p+Z*.925+X*k*.217+Y*.19*sy,Z,.032,'alloy',True)
            b.beam((2.281*sx,1.36*sy,.493),(2.289*sx,1.007*sy,1.068),.161,.198,'ivory',.014,Y)
        b.box((sx*2.296,0,.684),(.204,2.891,.443),'ink',.086,.019)
    for sy in (-1,1):
        f=FRONT if sy>0 else INSIDE
        b.box((0,sy*1.731,.599),(3.887,.247,.386),'armor',.064,.019)
        b.box((0,sy*1.849,.611),(3.834,.318,.153),'ink',.063,.014,f)
        for j in range(6):
            q=V(((j-2.5)*.603,sy*1.941,.635))
            b.box(q,(.529,.157,.042),'armor',.033,.007,f)
            b.bolt(local(q,f,-.186,0,.024),f[2],.024,'alloy')
            b.bolt(local(q,f,.186,0,.024),f[2],.024,'alloy')
            b.box(local(q,f,0,0,.022),(.221,.043,.014),'orange',.013,.003,f)
        b.box((0,sy*1.193,1.083),(4.602,.901,.371),'ink',.105,.017)
        for j in (-1,1):
            b.box((1.843*j,sy*1.682,1.063),(.642,.287,.551),'mist',.088,.019)
        if sy==1:
            couple('PowerPort',(-1.839,1.993,1.05),FRONT,'power')
            couple('DataPort',(1.839,1.993,1.05),FRONT,'data')
        else:
            for j in (-1,1):
                b.tag('isolator',(1.843*j,-1.831,1.076),.557,.111,INSIDE)
        b.box((0,sy*1.705,1.096),(2.951,.358,.347),'armor',.082,.019,f)
    badge(b,(0,1.895,1.066),FRONT,label)
    telltale('StatusLamp',(.998,1.908,1.062),FRONT,.44)
    b.tag('warning',(-1.046,1.89,1.058),.676,.126,FRONT)
    for s in (-1,1):
        p=V((2.5*s,0,1.05))
        f=side(s)
        end=Module('RailLeft' if s<0 else 'RailRight',p)
        end.socket=('rail_input' if s<0 else 'rail_output',p,X*s)
        for k in (-1,1):
            end.box((s*1.25,.41*k,.988),(2.5,.151,.122),'ink',0,.007)
            end.box((s*1.25,.41*k,1.031),(2.5,.108,.038),'alloy',0,.004)
            end.box((s*1.25,.495*k,1.011),(2.5,.018,.033),'orange',0,.004)
            end.box((s*2.372,.596*k,.881),(.177,.139,.233),'armor',.039,.011)
            end.box((s*2.461,.591*k,.881),(.038,.073,.144),'pilot',.014,.004)
            end.box((s*2.292,.771*k,1.651),(.277,.187,1.374),'armor',.043,.013)
            end.box((s*2.424,.772*k,1.654),(.087,.143,1.183),'ivory',.025,.008)
            for z in (1.247,1.998):
                end.box((2.469*s,.774*k,z),(.023,.073,.149),'orange',.013,.004)
        for i in range(6):
            end.shaft((s*(.138+.339*i),-.332,.961),(s*(.138+.339*i),.332,.961),.055,'alloy',14)
        end.box((s*2.338,0,.969),(.293,1.117,.085),'ink',.038,.007)
        chevrons(end,(s*2.322,0,1.013),PLAN,.248,.181)
        end.box((s*2.414,0,.748),(.14,.581,.294),'armor',.041,.014)
        end.tag('in' if s<0 else 'out',(2.486*s,0,.784),.408,.086,f)
    return b
