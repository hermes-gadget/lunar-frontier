"""Short cycle lock with four pocketed pressure leaves on the rear of G01."""
from math import pi
from fabricate import TOP,X,Y,Z,V,Basis,wall,part,rod,flex,bar
from hatches import pipe_union,crest
from common import beacon,marker,vent
from metallurgy import axis,control,lamps_on
from hardware import solid,foot,handrail,slope,sign,lamp,lightbar
from cold import stencil
import flight

DECK=flight.G_FLOOR
INNER=-flight.G_INNER
OUTER=-flight.G_OUTER
C=(INNER+OUTER)*.5
DH=2.309
FRAME='GalleryThreshold'


def entrance():
    part('GalleryApproach')
    start=flight.blender(flight.G01['StepIn'])
    end=flight.blender(flight.G01['StepOut'])
    angle=flight.gallery_data()['ramp']['rotation_x_degrees']
    g,length=slope('GalleryRamp',start,end,1.894,.112,'X',angle)
    g.plate((0,0,-.077),(1.908,length,.107),'iron',.039,.004)
    for i in range(15):
        h=g.at(0,(i-7)*length/15)
        h.plate((0,0,-.022),(1.894,length/15-.011,.044),'slate',.027,.004,2)
        h.plate((0,.051,0),(1.379,.038,.012),'satin',.009,.001)
        for side in [-1,1]:
            h.plate((side*.789,0,.001),(.076,.151,.009),'bay',.019,0,1)
        if i in (0,14):
            h.stripes(0,-.032,.003,1.274,.081,'lane',12)
    for k in [-1,1]:
        a=g.p(.914*k,-length*.5,.012)
        b=g.p(.914*k,length*.5,.012)
        handrail(a,b,1.013,3)
        solid('GalleryRampRail'+str(k),(a+b)/2+Z*.501,(.099,length,1.046),rotation=[angle,0,0])
        for i in (1,2):
            v=g.p(.914*k,length*(-.5+i/3),-.127)
            rod((v.x,v.y,.016),v,.063,'graphite',10,.002)
    TOP.plate((0,C+.102,.295),(4.267,3.264,.567),'indigo',.218,.013,4)
    TOP.plate((0,C+.102,.532),(4.385,3.274,.169),'satin',.187,.007)
    TOP.plate((0,C+.107,.617),(4.381,3.267,.046),'graphite',.203,.004,4)
    for i in range(5):
        g=TOP.at(0,C+(i-2)*.428)
        g.plate((0,0,.634),(2.647,.417,.019),'slate',.014,.003)
        for k in [-1,1]:
            g.line((k*.934,-.169),(k*.934,.169),.647,.039,'bay')
    for y in [INNER,OUTER]:
        TOP.plate((0,y,.634),(2.032,.413,.023),'satin',.035,.003)
        for k in [-1,1]:
            TOP.plate((0,y+k*.138,.648),(1.839,.057,.014),'graphite',.016,.002)
            TOP.stripes(0,y+k*.138,.657,1.718,.047,'lane',19)
    solid('LockFloor',(0,2.355,.32),(4.308,3.21,.64))


def leaf(tag,depth,k):
    name=tag+('Left' if k<0 else 'Right')
    x=k*.463
    z=DECK+DH*.5
    axis(name,(x,depth,z),'translate','X',
         'Move by %.3f m on X after equalisation. Pair both leaves.'%(flight.G_SHIFT*k),
         [min(0.,flight.G_SHIFT*k),max(0.,flight.G_SHIFT*k)])
    f=wall('y',1,depth,-x,z)
    f.frame((0,0,0),(.924,2.343,.082),(.433,.501),'indigo',.054,.129,.009,5,(0,.352))
    if k<0:
        f.plate((-.461,0,0),(.029,2.307,.085),'rubber',.011,.003)
    f.ink([(-.217,.102),(.217,.102),(.217,.604),(-.217,.604)],0,'optics')
    for direction in [-1,1]:
        g=wall('y',direction,depth*direction,-direction*x,z)
        i=-direction*k
        g.frame((0,0,.047),(.884,2.281,.026),(.437,.514),'perlite',.041,.113,.006,4,(0,.352))
        g.frame((0,.352,.066),(.647,.703,.051),(.438,.501),'graphite',.164,.127,.006,5)
        g.frame((0,.352,.091),(.533,.591,.019),(.419,.481),'satin',.137,.129,.004,5)
        g.frame((0,.352,.102),(.481,.543,.011),(.397,.463),'rubber',.116,.127,.003,5)
        for u in [-1,1]:
            for v in [-1,1]:
                g.stud(.267*u,.352+.301*v,.092,.011,hero=True)
        g.plate((0,.904,.062),(.633,.219,.028),'thermalgrey',.027,.003)
        stencil(g,'G01',0,.93,.079,.089,'graphite')
        g.plate((0,.826,.078),(.397,.034,.015),'bay',.006,.001)
        g.plate((i*-.371,0,.061),(.068,2.236,.019),'orange',.011,.002)
        g.plate((i*.39,0,.061),(.03,2.231,.024),'slate',.008,.002)
        for j in [-1,0,1]:
            g.plate((i*.378,j*.839,.078),(.074,.167,.032),'iron',.011,.002)
            g.stud(i*.378,j*.839,.096,.017)
        g.plate((0,-.111,.064),(.641,.143,.027),'graphite',.025,.003)
        g.line((-i*.173,-.111),(i*.178,-.111),.08,.021,'white')
        for j in [-1,1]:
            g.line((i*.178,-.111),(i*.099,-.111+j*.041),.081,.019,'white')
        g.plate((0,-.578,.063),(.638,.678,.022),'linen',.069,.004)
        g.plate((0,-.578,.073),(.544,.592,.024),'shell',.051,.005)
        for j in range(4):
            g.plate((0,-.719+j*.077,.087),(.372,.039,.015),'shadow',.013,.001)
        g.studs(0,-.576,.087,.451,.488,.015)
        g.stripes(0,-1.029,.066,.622,.074,'graphite',9)
    solid(name,(x,depth,z),(.926,.189,2.316),driver=name)


def cutoff(h):
    """Mushroom contact under a hinged, lift-before-press cage."""
    part('CutoffCabinet')
    h.plate((0,.221,.112),(.536,.948,.139),'graphite',.048,.007)
    h.plate((0,.188,.179),(.478,.682,.059),'saffron',.039,.004)
    h.plate((0,.598,.181),(.467,.112,.026),'cutoff',.021,.003)
    stencil(h,'CUT OFF',0,.599,.197,.054,'white')
    h.studs(0,.225,.18,.479,.866,.012,hero=True)
    h.plate((0,-.099,.212),(.402,.086,.024),'graphite',.019,.003)
    stencil(h,'LIFT GUARD',0,-.099,.226,.033,'white')
    d=h.at(0,.207,.211)
    d.disc((0,0,0),.151,.034,'iron',28,.003)
    d.disc((0,0,.025),.139,.031,'graphite',26,.004)
    d.rim((0,0,.041),.127,.098,.026,'rubber',24,.003)
    for k in [-1,1]:
        h.plate((k*.187,.428,.232),(.082,.142,.093),'iron',.013,.003)
        h.plate((k*.187,.429,.273),(.067,.077,.037),'satin',.013,.002)
    rod(h.p(-.189,.428,.272),h.p(.189,.428,.272),.017,'satin',16,.002)
    # Reserve the entire swing. The bottom bar projects to +0.0894 m
    # immediately before its upper stop.
    solid('CutoffBox',h.p(0,.221,.37),(.548,.68,.953))
    marker('CutoffPanel',d.p(0,0,.12))
    marker('CutoffStand',(-1.631,-.547,.64))
    control('CutoffLight','Red side lamps for the active hold or cut-off circuit.')
    for side in [-1,1]:
        d.plate((side*.191,0,.009),(.025,.143,.026),'alert',.011,.001)
    axis('CutoffButton',d.p(0,0,.096),'translate','Z',
         'Move the red button inward 33 mm along -Z after lifting the guard.',[-.033,0.])
    d.disc((0,0,.057),.068,.077,'cutoff',24,.007)
    d.disc((0,0,.094),.108,.051,'cutoff',28,.009)
    d.rim((0,0,.12),.074,.066,.004,'white',24,.001)
    d.plate((0,0,.121),(.052,.052,.005),'white',.004,.001)
    axis('CutoffGuard',h.p(0,.428,.272),'rotate','X',
         'Raise the hinged red cage toward the operator before the button can travel.',[-1.72,0.])
    for k in [-1,1]:
        rod(h.p(.079*k,.428,.272),h.p(.141*k,.428,.272),.038,'cutoff',14,.004)
        flex([h.p(.113*k,.428,.272),h.p(.141*k,.393,.334),h.p(.143*k,.31,.377),
              h.p(.143*k,.101,.377),h.p(.129*k,.045,.372),h.p(.079*k,.029,.369)],
             .014,'cutoff',10,4)
    rod(h.p(-.091,.029,.369),h.p(.091,.029,.369),.019,'cutoff',16,.003)
    h.plate((0,.136,.377),(.289,.052,.027),'cutoff',.012,.002)
    h.stripes(0,.136,.392,.247,.038,'white',6)
    part(FRAME)


def gate(outer):
    tag='GalleryOuter' if outer else 'GalleryInner'
    y=OUTER if outer else INNER
    for side in [-1,1]:
        leaf(tag,y,side)
    for k in [-1,1]:
        part(FRAME)
        exterior=outer and k==1
        interior=not outer and k<0
        f=wall('y',k,y*k)
        z=DECK+DH*.5
        # The two skins leave a real 238 mm deep moving pocket between them.
        f.frame((0,1.937,.168),(4.306,3.211,.094),(1.861,2.347),'perlite',
                .356,.129,.009,5,(0,z-1.937))
        f.frame((0,z,.22),(2.197,2.593,.063),(1.823,2.325),'graphite',.232,.132,.008,5)
        f.frame((0,z,.264),(2.043,2.481,.053),(1.812,2.309),'satin',.211,.113,.005,4)
        f.frame((0,z,.286),(1.936,2.399,.031),(1.812,2.309),'rubber',.173,.103,.004,4)
        for side in [-1,1]:
            g=f.at(1.067*side,z,.236)
            g.plate((0,0,0),(.082,1.788,.045),'bay',.037,.005)
            for j in [-1,0,1]:
                g.plate((0,j*.551,.021),(.086,.237,.037),'indigo',.013,.003)
                g.stud(0,j*.551,.045,.014)
        g=f.at(0,3.298,.239)
        sign(g,'G01 / OBSERVATION' if exterior else 'EXIT' if interior or outer else 'GALLERY',
             2.81 if exterior else 1.517,.392,accent='orange' if outer else 'mint')
        for j in [-1,1]:
            if not (exterior or interior):
                continue
            h=f.at(j*1.631,1.761,.228)
            h.plate((0,0,0),(.693,1.986,.073),'linen',.102,.009)
            h.plate((0,0,.031),(.604,1.911,.044),'thermalgrey',.074,.007)
            vent(h,0,-.513,.041,.471,.607,5)
            if j<0 and interior:
                cutoff(h)
            elif j<0:
                h.handhold(.081,.135,.056,.482,.118,.023,'orange',True)
                crest(h,0,.714,.06,.233,'graphite')
            else:
                h.plate((0,.197,.084),(.431,.681,.122),'graphite',.061,.008)
                h.plate((0,.239,.148),(.354,.492,.031),'indigo',.031,.004)
                stencil(h,'LOCK',0,.39,.169,.069,'white')
                h.disc((0,.172,.171),.109,.047,'rubber',18,.003)
                h.disc((0,.172,.203),.08,.047,'orange',18,.004)
                h.studs(0,.196,.149,.359,.59,.011)
                marker(tag+('Outside' if k>0 else 'Inside'),h.p(0,.172,.231))
                solid(tag+'Panel',h.p(0,.197,.116),(.434,.233,.687))
        light=f.at(0,3.008,.277)
        light.plate((0,0,0),(.894,.104,.047),'graphite',.023,.003)
        control(tag+'Signal','Open indication for the equalised side of the pressure lock.')
        light.plate((0,0,.026),(.762,.041,.019),'aqua',.007,.002)
    for k in [-1,1]:
        solid(tag+'Frame'+str(k),(1.531*k,y,1.942),(1.25,.528,3.231))
    solid(tag+'Header',(0,y,3.251),(2.139,.528,.6))


def body():
    part('GalleryLock')
    for k in [-1,1]:
        h=TOP.at(1.716*k,C)
        h.plate((0,0,1.936),(.789,2.217,2.632),'indigo',.13,.013,4)
        h.plate((k*.378,0,1.893),(.144,2.063,2.372),'perlite',.064,.009)
        h.plate((k*.392,0,1.182),(.144,2.106,.241),'orange',.064,.009)
        f=wall('x',k,2.194,k*C,1.981)
        sign(f,'G01',1.304,.814,'thermalgrey','graphite')
        f.handhold(0,.66,.031,.881,.124,.029,'orange')
        inward=wall('x',-k,-1.337,-k*C,1.863)
        inward.plate((0,0,0),(2.196,2.548,.102),'thermalgrey',.149,.012)
        inward.plate((0,0,.039),(2.044,2.376,.073),'shell',.146,.009)
        inward.plate((0,.097,.081),(1.916,.187,.037),'indigo',.021,.003)
        if k<0:
            stencil(inward,'CONDITIONING',0,.102,.103,.089,'white')
        else:
            for d,suffix in [(-1,'OuterInside'),(1,'InnerOutside')]:
                q=inward.at(d*.286,.012,.117)
                q.plate((0,0,0),(.434,.456,.106),'graphite',.044,.005)
                q.plate((0,.012,.053),(.383,.366,.05),'indigo',.028,.005)
                stencil(q,'EVA' if d<0 else 'CABIN',0,.119,.081,.052,'white')
                q.disc((0,-.034,.086),.104,.037,'iron',20,.003)
                q.disc((0,-.034,.113),.079,.046,'bay' if d<0 else 'mint',20,.003)
                marker('Gallery'+suffix,q.p(0,-.034,.138))
        for side in [-1,1]:
            inward.handhold(.757*side,.063,.091,.831,.124,.019,'orange',True)
        vent(inward,0,.757,.101,1.059,.479,5)
        inward.plate((0,-.702,.052),(1.504,.407,.113),'slate',.031,.005)
        inward.stripes(0,-.702,.113,1.279,.106,'lane',11)
        solid('LockSide'+str(k),h.p(0,0,1.881),(.921,2.231,2.764))
        solid('LockControls'+str(k),(1.192*k,C,1.923),(.25,2.196,.978))
    TOP.plate((0,C,3.337),(4.196,2.359,.396),'iron',.171,.013)
    TOP.plate((0,C,3.479),(4.214,2.331,.136),'slate',.152,.009)
    TOP.plate((0,C,3.583),(3.919,2.287,.116),'perlite',.141,.011)
    for k in [-1,1]:
        TOP.plate((1.416*k,C,3.626),(.36,1.922,.163),'indigo',.041,.007)
        TOP.plate((1.416*k,C,3.691),(.236,1.696,.071),'bay',.034,.006)
        lightbar(Basis((0,C+.684*k,3.112),X,-Y),1.318,'GalleryGuide','warm')
        part('GalleryLock')
    solid('LockRoof',(0,C,3.389),(4.284,2.377,.549))
    lamp('LockLight',(0,C,2.939),(0,C,.693),'FFE6C6',1.51,3.06)
    # The power lead exits to the side of the approach, outside its walking width.
    f=wall('y',1,3.852,1.933,.785)
    pipe_union(f,0,0,.038,.111,'bay')
    TOP.plate((1.922,3.327,3.518),(.452,.613,.117),'indigo',.048,.006)
    beacon(1.928,3.354,3.57,'Gallery')
    lamps_on('Gallery')


def build():
    entrance()
    body()
    gate(True)
    gate(False)
