"""Rolling intake shutter and the three-stage powered receipt table."""
from fabricate import TOP,part,wall
from common import moving
from cold import stencil
import kinematics as rig


def chamber():
    part('Crane')
    p=TOP.at(rig.PAD_X,-rig.PARK_Z)
    # Leave room underneath the rolled shutter and behind the rail ends.
    p.plate((0,-.500,1.716),(1.186,.031,1.215),'graphite',.026,.005)
    p.plate((0,-.482,1.783),(1.089,.013,1.042),'iron',.019,.002)
    for k in (-1,1):
        x=k*.595
        p.plate((x,.022,1.772),(.034,1.061,1.321),'iron',.014,.002,1)
        p.plate((x,.538,1.783),(.038,.136,1.288),'graphite',.009,.003)
        p.plate((x,.582,1.801),(.044,.071,1.194),'slate',.009,.003)
        # Low tracks stay on the floor of the emptied front stock chamber.
        p.plate((k*.424,.017,1.113),(.121,.949,.019),'iron',.008,.001,1)
        p.plate((k*.398,.016,1.121),(.021,.946,.01),'brass',.005,.001,1)
    p.plate((0,.049,2.427),(1.224,1.088,.039),'iron',.014,.002)
    p.plate((0,.610,2.339),(1.213,.017,.203),'indigo',.018,.002)
    f=wall('y',1,1.995,-rig.PAD_X,2.339)
    stencil(f,'SIDE LIFT',0,0,0,.086,'white',.281,.166)
    for k in (-1,1):
        f.stripes(.494*k,0,0,.141,.074,'bay',4)
    # Service spine beside the roller guide. Kept above the cable coupling.
    g=wall('y',1,1.873,-1.539,1.871)
    g.plate((0,0,-.437),(.239,1.076,.947),'indigo',.041,.006)
    g.plate((0,0,.046),(.217,1.013,.049),'shell',.032,.005)
    g.plate((0,.243,.082),(.156,.363,.039),'rubber',.024,.003)
    g.stripes(0,-.344,.074,.148,.064,'bay',4)
    g.handhold(0,-.135,.069,.254,.041,.012,'orange',True)
    for k in (-1,1):
        g.stud(0,k*.457,.073,.014,hero=True)
    part('TransferLive')
    for i in range(3):
        g.plate((0,.136+i*.109,.099),(.101,.054,.017),'gold',.009,.002)


def shutter():
    for i in range(rig.SLATS):
        pos,_=rig.slat(i,0.)
        name='Shutter%02d'%i
        moving(name,rig.blender(pos),'Roll up around the chamber guide using local X rotation.')
        f=wall('y',1,-pos[2],-pos[0],pos[1])
        coat='bay' if i in (0,1,10,11) else 'shell'
        f.plate((0,0,0),(1.129,.091,.013),coat,.012,.002,1)
        # A black flexible backing closes the seams of the flat leaves.
        f.ink([(-.551,-.048),(.551,-.048),(.551,.048),(-.551,.048)],-.008,'rubber')
        if i==0:
            f.stripes(0,0,.007,.976,.048,'graphite',12)
        elif i in (3,8):
            for k in (-1,1):
                f.line((.322*k,0),(.491*k,0),.007,.031,'graphite')
        elif i in (4,5,6,7):
            d=(5.5-i)*.051
            for k in (-1,1):
                # Cut the printed chevron at each slat edge so it rolls up
                # with the aluminium backing, without bridging a hinge.
                points=[(k*(x+d),y) for x,y in ((.126,-.043),(.166,-.043),
                          (.115,.043),(.075,.043))]
                f.ink(points if k>0 else points[::-1],.007,'indigo')


def sled():
    fx=rig.PAD_X
    z=-rig.PARK_Z
    for i,mt in enumerate(('graphite','satin')):
        moving('Drawer'+'AB'[i],(fx,z,1.135+.02*i),'Extend along Godot -Z under the receipt tray.')
        p=TOP.at(fx,z,1.135+.02*i)
        for k in (-1,1):
            q=p.at(k*.424)
            q.plate((0,0,0),(.108,.924,.018),mt,.006,.001,1)
            for d in (-1,1):
                q.plate((d*.059,0,0),(.016,.91,.021),'iron',.005,.001,1)
        for k in (-1,1):
            p.plate((0,k*.361,0),(.825,.049,.017),'graphite',.005,.001)
    moving('Receipt',rig.blender(rig.STOW),'Empty or loaded receipt table. Local -Z travel 1.385 m.')
    p=TOP.at(fx,z,rig.PAD_Y)
    p.plate((0,0,-.023),(1.131,.846,.028),'graphite',.041,.003,2)
    p.plate((0,0,-.008),(1.119,.825,.016),'satin',.034,.003,2)
    for k in (-1,1):
        p.plate((k*.556,0,.011),(.029,.791,.044),'bay',.01,.002,1)
        for j in (-1,1):
            p.plate((k*.512,j*.397,.006),(.076,.026,.03),'indigo',.006,.001,1)
    p.plate((0,.431,-.014),(1.126,.035,.044),'indigo',.014,.003)
    q=wall('y',1,z+.451,-fx,rig.PAD_Y-.016)
    q.stripes(0,0,0,.861,.027,'lane',14)


def build():
    chamber()
    shutter()
    sled()
