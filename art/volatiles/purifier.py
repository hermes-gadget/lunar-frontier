"""P05. A horizontal jacketed separator with an exposed rotating drum."""
from plantkit import *

AXLE=V((0,0,3.682))

def yoke():
    b=Module('BearingCradle')
    for s in (-1,1):
        x=1.797*s
        b.box((x,0,2.801),(.617,2.71,.367),'ink',.091,.023)
        b.box((x,0,2.659),(.419,1.569,.117),'armor',.038,.009)
        b.box((x,0,2.597),(.136,1.154,.028),'lamp',.013,.004)
        for t in (-1,1):
            p=V((x,t*1.134,1.183))
            b.box(p+Z*.676,(.437,.653,1.519),'ivory',.087,.023)
            b.box(p+Z*.399,(.468,.679,.214),'armor',.064,.011)
            b.beam(p+Z*1.026+Y*t*.089,AXLE+X*x+Y*t*.717,.278,.369,'titanium',.019,X)
            b.beam(p+Z*1.035+Y*t*.026-X*.301*s,AXLE+X*x+Y*.726*t-X*.236*s,.097,.124,'orange',.013,X)
            b.box(p+Z*.893+X*s*.208,(.312,.433,.093),'ink',.061,.01,side(s))
            b.bolt(p+X*s*.269+Z*.891,X*s,.079,'chrome',True)
            b.pipe([p+Y*t*.287+Z*.366,p+Y*t*.396+Z*.473,p+Y*t*.418+Z*1.119,
                    p+Y*t*.287+Z*1.331],.033,'orange',.098)
            b.box(p+Y*t*.316+Z*1.407,(.272,.103,.206),'ink',.017,.006)
            b.box(p+Y*t*.375+Z*1.407,(.173,.031,.063),'pilot',.009,.004)
        # A stationary ring lets the front flange, rim indexing stripe and
        # counterweight turn as a rigid assembly without cutting the cradle.
        p=AXLE+X*x
        annulus(b,p,X,.792,.268,.467,'armor',32)
        annulus(b,p+X*.249*s,X,.812,.166,.133,'ivory',32)
        annulus(b,p+X*.321*s,X,.718,.159,.063,'ink',32)
        for i in range(16):
            a=pi*i/8
            u=Y*cos(a)+Z*sin(a)
            b.bolt(p+X*.361*s+u*.645,X*s,.029,'alloy',True)
            if i%4==0:
                q=p+Y*cos(a)*.758+Z*sin(a)*.758
                b.box(q+X*.249*s,(.109,.247,.142),'orange',.021,.007,frame(u,X.cross(u)))
        f=side(s)
        b.box((x+s*.314,0,2.728),(1.369,.217,.155),'ink',.064,.011,f)
        b.tag('rotor',(x+s*.397,0,2.727),.493,.111,f)
        for t in (-1,1): b.box((x+s*.398,t*.468,2.735),(.152,.066,.026),'amber',.009,.004,f)

def rotor():
    b=Module('Drum',AXLE,motion={'axis':'X','mode':'continuous','cycle_deg':360})
    b.turn(AXLE,X,[(-2.191,.333,'titanium'),(-2.136,.456,'black'),(-1.511,.471,'ink'),(-1.406,.657,'armor'),
          (-1.287,.746,'titanium'),(-1.212,.772,'silver'),(.423,.772,'titanium'),(.525,.774,'ink'),
          (.681,.758,'water'),(1.156,.749,'titanium'),(1.328,.736,'armor'),(1.499,.487,'seal'),
          (2.137,.472,'alloy'),(2.219,.356,'ink')],'ink',36)
    for x in (-1.264,-.794,-.283,.224,.668,1.169):
        annulus(b,AXLE+X*x,X,.804,.044,.093,'ink',32)
        annulus(b,AXLE+X*x,X,.819,.029,.051,'alloy',32)
    for i in range(12):
        a=pi*i/6
        u=Y*cos(a)+Z*sin(a)
        f=frame(X,u.cross(X))
        p=AXLE+u*.793
        for j in range(3):
            q=p+X*(-1.023+j*.496)
            b.box(q,(.383,.091,.051),'armor',.013,.007,f)
            for t in (-1,1):
                b.bolt(q+u*.029+X*t*.133,u,.015,'alloy')
        b.box(p+X*.922,(.336,.179,.061),'mist' if i%3 else 'orange',.034,.009,f)
        b.box(p+X*.922+u*.029,(.227,.047,.027),'black',.011,.005,f)
    for s in (-1,1):
        p=AXLE+X*2.16*s
        b.turn(p,X*s,[(0,.341,'titanium'),(.071,.347,'water'),(.109,.351,'black'),(.141,.28,'armor'),(.164,.194,'ink')],'armor',24)
        for j in range(6):
            a=j*pi/3
            u=Y*cos(a)+Z*sin(a)
            b.bolt(p+u*.244+X*.149*s,X*s,.028,'alloy')
        b.box(p+Y*.078+X*.176*s,(.26,.047,.046),'orange',.011,.004,side(s))
        b.bolt(p+X*.206*s,X*s,.075,'chrome',True)

def separation():
    b=Module('WaterManifold')
    # Four restrained membrane cartridges with replaceable orange lock rings.
    for i in range(4):
        x=-1.274+i*.493
        p=V((x,1.246,1.248))
        b.turn(p,Z,[(0,.151,'ink'),(.083,.172,'titanium'),(.148,.204,'ink'),(.23,.208,'ivory'),
           (.746,.207,'water'),(.837,.211,'ivory'),(1.073,.21,'alloy'),(1.118,.211,'black'),(1.223,.173,'ink'),
           (1.272,.143,'titanium'),(1.294,.083,'alloy')],'ivory',22)
        for z in (.246,.9):
            annulus(b,p+Z*z,Z,.228,.028,.059,'armor',20)
            b.box(p+Z*z+Y*.224,(.159,.044,.089),'titanium',.019,.004)
            b.bolt(p+Z*z+Y*.251,Y,.027,'black',True)
        b.box(p+Y*.195+Z*.544,(.248,.267,.076),'water',.045,.009,FRONT)
        b.tag('waterwid',p+Y*.237+Z*.547,.197,.079,FRONT)
        b.pipe([p+Z*1.229,p+Z*1.467,p-Y*.331+Z*1.479,p-Y*.354+Z*1.199],.054,'titanium',.091,12)
        b.shaft(p+Z*1.222,p+Z*1.329,.084,'brass',12)
    b.shaft((-1.499,.903,2.434),(.553,.903,2.434),.089,'armor',18)
    b.shaft((-1.536,1.556,1.424),(.613,1.556,1.424),.064,'brass',18)
    for x in (-1.274,-.781,-.288,.205):
        b.shaft((x,1.297,1.424),(x,1.555,1.424),.062,'titanium',14)
        b.shaft((x-.051,1.555,1.424),(x+.051,1.555,1.424),.092,'black',16)
    b.box((-.517,1.45,2.518),(2.126,.183,.177),'ink',.048,.013)
    for sx in (-1,1):
        b.box((-.515+.688*sx,1.549,2.521),(.517,.021,.061),'lamp',.009,.004)
    b.tag('screen',(-.517,1.548,2.518),.541,.111,FRONT)
    b.box((.973,1.303,1.942),(.938,.72,1.268),'ivory',.119,.022)
    b.box((.959,1.684,1.919),(.831,1.117,.128),'armor',.087,.017,FRONT)
    instrument(b,(.786,1.781,1.924),FRONT,'water','waterwid')
    handwheel(b,(1.186,1.773,2.133),FRONT,.153)
    b.tag('sample',(1.177,1.753,1.9),.288,.067,FRONT)
    vent(b,(1.169,1.765,1.677),FRONT,.291,.266,4)
    # Paired top return lines bridge over the heated drum while leaving the
    # orientation marks and moving jacket visible.
    for i in range(2):
        y=-1.276+i*.216
        path=[(-1.917,y,2.377),(-1.918,y,3.668),(-1.604,y,4.273),(.819,y,4.277),
             (1.319,y,3.673),(1.317,y,2.147)]
        b.pipe(path,.069,'alloy' if i==0 else 'water',.261,14)
        for x in (-1.193,-.644,.504):
            b.shaft((x-.041,y,4.275),(x+.041,y,4.275),.097,'ink',14)
            b.beam((x,y,4.18),(x,y,2.459),.056,.081,'armor',.008)
    p=V((0,-1.212,1.994))
    b.box(p,(2.908,.924,1.553),'armor',.191,.031)
    b.box(p-Y*.42,(2.71,1.379,.278),'ivory',.167,.028,INSIDE)
    vent(b,p-Y*.568,INSIDE,1.571,.744,9)
    b.tag('purifiersub',p-Y*.574-Z*.521,1.084,.109,INSIDE)
    for i in (-1,1):
        b.box(p+X*i*1.026-Y*.51,(.372,.346,.875),'water',.083,.017)
        b.tag('waterwid',p+X*i*1.026-Y*.687,.296,.121,INSIDE)
        grip(b,p+X*i*1.026-Y*.666+Z*.283,INSIDE,.216)

def build():
    transfer('purifier')
    yoke()
    rotor()
    separation()
