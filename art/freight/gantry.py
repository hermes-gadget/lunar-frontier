"""A04 gantry, with separate bridge, trolley, reeving, lifting beam and jaw datums."""
from math import pi,tau
from fabricate import TOP,bar,rod,hose,flex,wall
from hatches import pipe_union
from metallurgy import axis,arms
from cold import stencil
import rig

SX,DEPTH,BASE=rig.blender(rig.HOME)


def bridge():
    from dispatch import WEST,EAST
    axis('DispatchBridge',(0,DEPTH,6.093),'translate','Z',
         'Travel over the transfer lane by the load base Z offset from TransitBase.',[0,6.26])
    # Two box girders leave an unobstructed vertical opening for the four rope falls.
    for side in [-1,1]:
        y=DEPTH+side*.518
        g=TOP.at(.041,y)
        g.plate((0,0,6.173),(8.423,.178,.294),'teal',.033,.005)
        g.plate((0,0,6.02),(8.383,.237,.133),'iron',.023,.005)
        g.plate((0,0,6.329),(8.413,.243,.093),'perlite',.021,.004)
        g.plate((0,0,6.394),(8.244,.141,.081),'satin',.013,.003)
        g.plate((0,0,6.441),(8.224,.117,.041),'bright',.011,.002)
        # Service bars and protective stripes let an operator judge bridge motion.
        h=wall('y',side,side*y+.091,0,6.185)
        for i in range(9):
            f=h.at((i-4)*.861)
            f.plate((0,0,0),(.789,.261,.047),'slate',.023,.004)
            if not i%4:
                f.stripes(0,0,.026,.629,.159,'lane',6)
            elif i in [2,6]:
                stencil(f,'A04',0,0,.026,.128,'white')
            else:
                f.plate((0,0,.024),(.617,.107,.021),'graphite',.011,.002)
                f.plate((0,0,.039),(.403,.042,.016),'orange',.008,.001)
            for k in [-1,1]:
                f.stud(.356*k,0,.026,.013)
    for k in [-1,1]:
        x=EAST if k>0 else WEST
        g=TOP.at(x,DEPTH)
        g.plate((0,0,6.175),(.331,1.251,.479),'blue',.051,.009,4)
        g.plate((0,0,6.386),(.351,1.273,.117),'perlite',.039,.007)
        g.plate((0,0,6.459),(.301,.788,.116),'slate',.039,.006)
        g.plate((0,0,6.496),(.218,.612,.083),'teal',.023,.004)
        f=wall('x',k,abs(x),k*DEPTH)
        for j in [-1,1]:
            h=f.at(.367*j,5.966)
            h.disc((0,0,0),.119,.183,'iron',18,.003)
            h.disc((0,0,.107),.114,.033,'chute',16,.002)
            h.disc((0,0,.134),.083,.037,'bright',16,.002)
            h.disc((0,0,.153),.051,.029,'orange',10,.002)
            h.stud(0,0,.166,.017)
        h=f.at(0,6.188,.169)
        h.plate((0,0,0),(.933,.201,.037),'iron',.016,.003)
        h.stripes(0,0,.022,.767,.117,'saffron',8)


def trolley():
    x,y=SX,DEPTH
    axis('DispatchHoist',(x,y,6.449),'translate','XZ',
         'Follow the X and Z offsets of the load base. Preserve original height.')
    g=TOP.at(x,y)
    # Narrow centre spine passes between girders, straddled by roller bogies.
    g.plate((0,0,6.116),(.68,.664,.659),'blue',.081,.011,5)
    g.plate((0,0,5.924),(.741,.718,.217),'graphite',.044,.009)
    g.plate((0,0,5.816),(.698,.692,.109),'iron',.033,.005)
    g.plate((0,0,6.646),(.819,1.246,.259),'perlite',.069,.009)
    g.plate((0,0,6.746),(.829,1.253,.118),'teal',.039,.006)
    for k in [-1,1]:
        f=wall('y',k,y*k+.506,-x*k)
        for j in [-1,1]:
            h=f.at(.269*j,6.549)
            h.disc((0,0,0),.088,.257,'iron',16,.002)
            h.disc((0,0,.136),.085,.055,'graphite',14,.002)
            h.disc((0,0,.154),.059,.033,'bay',10,.002)
            h.stud(0,0,.173,.017)
        h=f.at(0,6.729,.121)
        h.plate((0,0,0),(.689,.226,.083),'graphite',.026,.005)
        stencil(h,'LIFT',0,.006,.044,.103,'white')
        g.plate((k*.349,0,6.977),(.123,.719,.492),'blue',.051,.008)
        g.plate((k*.349,0,7.194),(.132,.762,.177),'perlite',.042,.007)
    # Wound drum, outboard motor and visible protective tubular rails.
    f=wall('x',1,x,y,7.046)
    f.disc((0,0,0),.221,.669,'iron',24,.006)
    for k in [-1,1]:
        f.disc((0,0,.251*k),.271,.033,'orange',24,.003)
        f.disc((0,0,.399*k),.178,.063,'iron',22,.005)
        f.disc((0,0,.434*k),.149,.041,'slate',20,.004)
        f.disc((0,0,.451*k),.093,.026,'bright',12,.003)
        g.plate((0,k*.394,6.887),(.767,.099,.148),'graphite',.027,.005)
        hose([g.p(-.283,k*.398,6.879),g.p(-.282,k*.398,7.203),
              g.p(-.223,k*.398,7.251),g.p(.22,k*.398,7.251),
              g.p(.282,k*.398,7.209),g.p(.282,k*.398,6.879)],.019,'orange',10)
    for i in range(12):
        f.disc((0,0,(i-5.5)*.037),.229,.034,'satin' if i%4 else 'copper',22,.006)
    f=wall('x',-1,-x+.344,-y,6.12)
    f.plate((0,0,0),(.563,.474,.106),'perlite',.041,.007)
    for i in [-1,1]:
        pipe_union(f,i*.124,.026,.054,.073,'mint' if i>0 else 'brick')
    # Upper fairleads remain fixed relative to the trolley.
    for k in [-1,1]:
        for j in [-1,1]:
            h=g.at(k*.254,j*.287)
            h.disc((0,0,5.839),.069,.097,'graphite',16,.003)
            h.disc((0,0,5.796),.057,.069,'bright',14,.002)
            h.disc((0,0,5.761),.041,.044,'brass',12,.002)


def reeving():
    axis('DispatchLines',(SX,DEPTH,rig.CABLE_TOP),'translate_scale','XZ + scale Y',
         'Move with DispatchHoist and scale local Y by (5.821 - base.y - 1.295) / 0.306 from the fixed upper pivot.')
    for k in [-1,1]:
        for j in [-1,1]:
            x=SX+.254*k
            y=DEPTH+.287*j
            rod((x,y,rig.CABLE_BASE),(x,y,rig.CABLE_TOP),.017,'chute',10,0)
            for i in [-1,1]:
                rod((x+.015*i,y,rig.CABLE_BASE),(x+.015*i,y,rig.CABLE_TOP),
                    .006,'satin',6,0)


def beam():
    axis('DispatchSpreader',(SX,DEPTH,BASE),'translate','XYZ',
         'Use the world-in-apron coordinates of the cargo underside as this local position.')
    g=TOP.at(SX,DEPTH,BASE)
    g.plate((0,0,1.126),(.711,1.026,.124),'blue',.069,.009)
    g.plate((0,0,1.063),(.746,1.028,.057),'perlite',.049,.008)
    g.plate((0,0,1.179),(.681,.982,.071),'slate',.059,.006)
    g.plate((0,0,1.223),(.414,.527,.128),'iron',.057,.008)
    g.disc((0,0,1.286),.133,.046,'graphite',20,.003)
    g.disc((0,0,1.314),.082,.022,'orange',14,.002)
    g.disc((0,0,1.329),.047,.024,'satin',8,.001)
    for k in [-1,1]:
        for j in [-1,1]:
            h=g.at(.254*k,.287*j)
            h.disc((0,0,1.217),.084,.074,'graphite',18,.003)
            h.disc((0,0,1.261),.069,.067,'satin',14,.002)
            h.disc((0,0,1.296),.042,.032,'bay',12,.002)
        f=wall('x',k,SX*k+.367,k*DEPTH,BASE)
        f.plate((0,1.125,0),(.957,.183,.069),'graphite',.021,.003)
        f.stripes(0,1.127,.037,.729,.105,'saffron',8)
        h=g.at(0,.472*k)
        h.plate((0,0,1.14),(.758,.116,.188),'iron',.031,.005)
        h.plate((0,0,1.217),(.771,.126,.082),'bay',.016,.002)


def shoe(side):
    name='DispatchFront' if side>0 else 'DispatchRear'
    sign='+' if side>0 else '−'
    axis(name,(SX,DEPTH,BASE),'translate','XYZ',
          'Follow DispatchSpreader, then add '+sign+'0.005 m on Godot Z when gripping.')
    g=TOP.at(SX,DEPTH,BASE)
    h=g.at(0,side*.568)
    h.plate((0,0,1.128),(.716,.119,.148),'graphite',.033,.006)
    h.plate((0,0,1.171),(.597,.131,.093),'perlite',.019,.003)
    f=wall('y',side,DEPTH*side+.58,-SX*side,BASE)
    f.plate((0,1.099,.041),(.421,.126,.034),'blue',.016,.003)
    stencil(f,'A04',0,1.102,.061,.071,'white')
    for k in [-1,1]:
        # Slender tips enter the measured 37.5 mm gap between skid and runner stop.
        q=g.at(k*.234,side*.5495)
        q.plate((0,0,.169),(.139,.019,.221),'satin',.005,.001)
        q.plate((0,0,.224),(.146,.022,.068),'graphite',.004,.001)
        p=g.at(k*.234,side*.580)
        p.plate((0,0,.701),(.097,.062,.901),'iron',.011,.002)
        p.plate((0,0,.364),(.143,.069,.294),'slate',.019,.003)
        p.plate((0,0,.443),(.15,.071,.077),'bay',.012,.003)
        p.plate((0,0,.907),(.149,.077,.327),'perlite',.019,.003)
        p.plate((0,0,.909),(.153,.081,.137),'teal',.011,.002)
        for z in [.313,.967]:
            f.disc((k*.234,z,.034),.044,.034,'graphite',14,.002)
            f.disc((k*.234,z,.054),.023,.019,'bright',8,.001)


def build():
    bridge()
    trolley()
    reeving()
    beam()
    shoe(1)
    shoe(-1)
