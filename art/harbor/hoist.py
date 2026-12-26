"""Cable trolley, transverse load spreader and opposed fork shoes."""
from math import pi,tau
from fabricate import TOP,wall,rod,bar,part
from common import moving
from cold import stencil
import kinematics as rig


def drum(f):
    f.disc((0,0,0),.114,.121,'graphite',20,.005)
    f.rim((0,0,.063),.103,.071,.031,'satin',20,.003)
    f.disc((0,0,.072),.056,.031,'bay',14,.003)
    f.stud(0,0,.092,.024,hero=True)
    for j in range(6):
        q=f.at(0,0,0,j*tau/6)
        q.line((.078,0),(.094,0),.079,.012,'iron')


def trolley():
    x,y,z=rig.PAD_X,-rig.PARK_Z,rig.TIP_Y
    moving('Trolley',(x,y,z),'Slide along X. Follow the outer crossbeam on Z.')
    p=TOP.at(x,y,z)
    p.plate((0,0,.046),(.69,.541,.109),'graphite',.044,.005)
    p.plate((0,0,.017),(.721,.573,.053),'indigo',.026,.005)
    for k in (-1,1):
        q=wall('y',k,k*y+.293,-k*x,z+.034)
        q.plate((0,0,0),(.697,.186,.056),'perlite',.029,.004)
        q.plate((0,.062,.021),(.719,.076,.036),'bay',.018,.003)
        for j in (-1,1):
            drum(q.at(.238*j,-.031,.035))
        q.plate((0,-.049,.036),(.227,.102,.043),'rubber',.018,.003)
        q.plate((0,-.05,.062),(.189,.047,.022),'guide',.013,.002)
        p.plate((0,.227*k,.099),(.617,.104,.057),'iron',.013,.003)
    moving('Lines',(x,y,z),'Keep the top at the trolley and scale local Y to follow the spreader.')
    for side in (-1,1):
        for fore in (-1,1):
            for strand in (-1,1):
                q=p.at(.227*side+.022*strand,.197*fore)
                rod(q.p(0,0,-rig.SPAN),q.p(),.011,'rubber' if strand<0 else 'iron',8,0)


def spreader():
    moving('Spreader',rig.blender(rig.HOME),'Translate the vertical grip around its load datum.')
    x,y,z=rig.blender(rig.HOME)
    p=TOP.at(x,y,z)
    p.plate((0,0,1.13),(.921,.523,.134),'iron',.044,.006)
    p.plate((0,0,1.161),(.746,.611,.135),'indigo',.058,.009)
    p.plate((0,0,1.08),(.69,.449,.074),'coal',.038,.005)
    p.plate((0,0,1.229),(.234,.359,.113),'bay',.041,.004)
    p.plate((0,0,1.276),(.213,.314,.055),'perlite',.029,.003)
    for side in (-1,1):
        q=wall('y',side,side*y+.288,-side*x,z+1.176)
        q.plate((0,0,0),(.691,.147,.07),'perlite',.016,.003)
        q.stripes(0,0,.037,.518,.071,'graphite',8)
        for j in (-1,1):
            q.stud(.303*j,0,.041,.017,hero=True)
        # Sleeve clearance for the moving ram ends.
        for j in (-1,1):
            q=p.at(.227*side,.197*j)
            q.plate((0,0,1.236),(.124,.131,.073),'slate',.024,.004)
            for k in (-1,1):
                q.disc((.022*k,0,1.273),.017,.022,'iron',10,.002)


def jaw(side):
    key='WestJaw' if side<0 else 'EastJaw'
    moving(key,rig.blender(rig.HOME),'Follow the spreader. Pinch 9 mm inboard onto the pallet rail.')
    x,y,z=rig.blender(rig.HOME)
    g=TOP.at(x,y,z)
    # The projecting sleeve bars tuck into the upper carrier frame. Both side
    # shoes stay inside X +/-0.573 so bay 3 clears the H8 winding drum.
    for k in (-1,1):
        g.plate((.493*side,.171*k,1.147),(.136,.075,.073),'satin',.013,.002)
    p=g.at(.555*side)
    p.plate((0,0,1.113),(.023,.534,.151),'indigo',.009,.002)
    for k in (-1,1):
        q=p.at(0,.208*k)
        q.plate((0,0,.603),(.022,.087,1.049),'bay',.009,.002,2)
        # Compliant shoe at Y +0.049..0.106 meets both short and tall
        # cassette edge rails. Up to 3 mm of compression under load.
        q.plate((-.0075*side,0,.0775),(.019,.151,.057),'rubber',.005,.001,1)
        q.plate((0,0,.156),(.021,.107,.099),'iron',.006,.001,2)
    q=wall('x',side,x*side+.566,y*side,z+.765)
    q.plate((0,0,-.01),(.477,.186,.021),'slate',.018,.003)
    q.plate((0,0,.001),(.402,.149,.007),'perlite',.008,.001)
    stencil(q,'LIFT',0,.002,.006,.071,'ink',.235,.152)


def build():
    trolley()
    spreader()
    jaw(-1)
    jaw(1)
