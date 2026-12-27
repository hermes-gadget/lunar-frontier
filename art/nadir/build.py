"""Nadir descent capsule and Switchback rolling stock. Run in Blender 4.5.
Z is up, +Y forward. All modules have ground/rail contact at zero.
"""
from pathlib import Path
import sys
here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent / "lander"))
from tooling import *
import publish

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system = 'METRIC'
surfaces()


def axis(angle):
    return X*cos(angle) + Y*sin(angle)


def pod():
    a = Batch("Nadir")
    # A narrow, ribbed ablation skirt and a squat pressure shell.
    a.turn(Z*.38,Z,[(0,1.04,'titanium'),(.12,1.26,'black'),(.21,1.32,'armor'),
        (.25,1.32,'ink'),(.33,1.25,'brass'),(.39,1.25,'ink'),(.5,1.18,'armor'),
        (.56,1.09,'copper'),(1.65,1.08,'ink'),(1.81,1.1,'orange'),(1.94,1.08,'black'),
        (2.06,1.04,'ivory'),(2.61,.71,'ink'),(2.66,.71,'armor'),(2.74,.65)],'armor',64)
    for i in range(12):
        u=axis(i*pi/6)
        v=Z.cross(u)
        f=frame(v,Z)
        if i!=3:
            at=u*1.108+Z*1.53
            a.box(at,(.553,1.13,.116),'ink',.09,.01,f)
            a.box(at+u*.055,(.51,1.07,.077),'orange' if i in (7,11) else 'ivory',.08,.012,f)
            for h in [-.39,.39]:
                for j in [-1,1]:
                    a.bolt(at+u*.095+v*.197*j+Z*h,u,.015,'armor',True)
            if i in (1,2,4,5,8,10):
                a.box(at+u*.1+Z*.17,(.46,.53,.07),'armor',.096,.012,f)
                a.box(at+u*.148+Z*.17,(.386,.457,.05),'seal',.081,.006,f)
                a.box(at+u*.174+Z*.17,(.349,.409,.03),'glass',.075,.005,f)
                a.tag("caution",at+u*.095-Z*.248,.35,.105,f)
            elif i==9:
                a.tag("wingb",at+u*.096+Z*.14,.41,.41,f)
                a.tag("rescue",at+u*.096-Z*.208,.41,.123,f)
            else:
                a.tag("07b",at+u*.096+Z*.118,.32,.31,f)
            for q in range(4):
                a.box(at+u*.097-Z*(.309+q*.034),(.22,.018,.013),'ink',.004,.002,f)
        # Exposed propellant lines under hull.
        a.shaft(u*1.215+Z*.73,u*1.215+Z*.9,.037,'titanium',12)
        a.bolt(u*1.291+Z*.575,u,.026,'alloy',True)
        # Removable conical nose tiles.
        a.beam(u*.701+Z*2.993,u*1.023+Z*2.459,.031,.019,'mist',.003,up=u)
    a.turn(Z*3.12,Z,[(0,.57,'alloy'),(.02,.57,'orange'),(.048,.519,'web'),(.065,.435)],'seal',56)
    # Irreversible ejection hatch, outer shutters captive.
    for i,(m,d,w,h) in enumerate([('ink',1.125,1.13,1.69),('ivory',1.18,1.073,1.61),
            ('orange',1.22,.947,1.49),('seal',1.25,.85,1.399),('armor',1.27,.812,1.36)]):
        a.box((0,d,1.66),(w,h,.088),m,.19,.012,FRONT)
    a.box((0,1.326,1.887),(.55,.48,.044),'black',.095,.012,FRONT)
    a.box((0,1.352,1.887),(.477,.402,.023),'glass',.072,.006,FRONT)
    a.tag("inert",(0,1.316,1.49),.575,.162,FRONT)
    a.tag("rescue",(0,1.317,1.255),.48,.122,FRONT)
    for s in (-1,1):
        a.pipe([(s*.491,1.21,1.35),(s*.491,1.43,1.35),(s*.491,1.43,1.96),(s*.491,1.21,1.96)],.024,"orange")
    for i in range(4):
        u=axis(pi*.25+i*pi*.5)
        v=Z.cross(u)
        foot=u*2.16+Z*.136
        a.turn(foot,Z,[(-.155,.345,'titanium'),(-.107,.36,'alloy'),(-.069,.322,'ink'),
            (-.04,.159,'armor'),(.059,.119)],'armor',32)
        for sign in [-1,1]:
            top=u*1.09+v*.391*sign+Z*.77
            a.shaft(top,foot,.041,'alloy',12)
            a.shaft(top,top.lerp(foot,.59),.057,'ink',16)
        arm=u*1.193+Z*1.471
        a.shaft(arm,foot,.082,"chrome",24)
        a.shaft(arm,arm.lerp(foot,.612),.116,"orange",24)
        for t in (.17,.49,.62,.81):
            a.shaft(arm.lerp(foot,t),arm.lerp(foot,t+.033),.131 if t<.7 else .093,'ink',20)
        a.shaft(arm-v*.21,arm+v*.21,.146,"armor",24)
        a.pipe([arm+v*.16,arm+u*.215+v*.15-Z*.13,foot+v*.13+Z*.3,foot+v*.1],.017,'copper')
        a.turn(.806*u+Z*.691,-Z,[(0,.207,'copper'),(.188,.141,'titanium'),
            (.268,.168,'ink'),(.5,.243,'black'),(.523,.243,'black'),(.512,.223),(.29,.113)],'ink',32)
    a.shaft((.35,0,3.13),(.35,0,3.39),.044,'titanium')
    a.shaft((.35,0,3.39),(.35,0,3.687),.014,'alloy')
    a.shaft((.35,0,3.671),(.35,0,3.714),.023,'orange')


def field_case():
    a=Batch("DropCase")
    a.box((0,0,.239),(.756,.548,.451),'grid',.064,.021)
    a.box((0,0,.471),(.768,.559,.092),'orange',.064,.013)
    for i in [-1,1]:
        a.box((i*.239,0,.24),(.062,.59,.48),'armor',.012,.008)
        a.box((i*.239,0,.481),(.059,.592,.08),'ink',.011,.007)
        for s in [-1,1]:
            a.box((i*.238,.289*s,.376),(.09,.04,.116),'chrome',.01,.005)
    a.tag("pack",(0,0,.518),.36,.115)
    a.tag("stow",(0,.275,.235),.36,.11,FRONT)
    a.tag("stow",(0,-.275,.235),.36,.11,INSIDE)


def motor():
    a=Batch("Switchback")
    a.box((0,0,.757),(2.62,8.25,.48),"armor",.42,.052)
    a.box((0,0,1.064),(2.712,8.09,.191),"orange",.397,.024)
    a.box((0,0,1.83),(2.45,7.99,1.335),"ink",.437,.088)
    a.box((0,0,2.665),(2.384,7.501,.358),"ivory",.459,.072)
    for s in [-1,1]:
        f=side(s)
        for j in range(6):
            y=(j-2.5)*1.193
            a.box((s*1.238,y,1.855),(1.141,1.227,.078),"bone" if j<4 else "orange",.121,.021,f)
            a.box((s*1.28,y,2.037),(.981,.717,.063),"ink",.102,.018,f)
            a.box((s*1.32,y,2.037),(.908,.628,.029),"glass",.073,.01,f)
            if j in [1,2,4]:
                a.tag("wingb",(s*1.283,y,1.49),.273,.262,f)
            else:
                for k in range(5):
                    a.box((s*1.283,y,1.356+k*.057),(.682,.023,.026),"armor",.009,.003,f)
        for y in [-2.881,-1.791,1.791,2.881]:
            a.turn((s*.792,y,.363),X*s,[(0,.21,'armor'),(.091,.358,'titanium'),(.126,.358,'chrome'),
                (.294,.358,'ink'),(.325,.286,'alloy'),(.33,.14,'brass'),(.357,.096)],'ink',40)
            a.box((s*1.171,y,.394),(.173,.448,.341),'ink',.03,.023)
            a.shaft((s*1.224,y,.374),(s*1.291,y,.374),.102,'alloy')
        for y in [-2.343,2.343]:
            a.box((s*1.084,y,.52),(.203,1.992,.201),'armor',.043,.017)
        f=FRONT if s==1 else INSIDE
        a.box((0,s*3.943,2.037),(1.972,.877,.24),"ivory",.152,.052,f)
        a.box((0,s*4.07,2.037),(1.819,.721,.110),"seal",.121,.019,f)
        a.box((0,s*4.135,2.037),(1.713,.658,.039),"glass",.114,.011,f)
        a.tag("07w",(0,s*4.008,1.383),.295,.291,f)
        for i in [-1,1]:
            a.box((i*.792,s*3.984,1.397),(.445,.211,.117),"black",.048,.013,f)
            a.shaft((i*.792,s*4.032,1.397),(i*.792,s*4.067,1.397),.076,"tube" if s==1 else "amber")
    for j in range(19):
        a.box((0,(j-9)*.251,2.858),(1.802,.147,.096),'armor',.031,.012)
    for y in [-3.,3.]:
        a.box((0,y,2.909),(1.87,.606,.167),'teal',.103,.031)


def hopper():
    a=Batch("Skipjack")
    a.box((0,0,1.137),(1.871,2.25,1.643),"armor",.23,.059)
    a.box((0,0,1.226),(1.969,2.351,1.298),"ivory",.262,.053)
    a.box((0,0,1.949),(1.858,2.164,.239),"orange",.181,.041)
    for i in [-1,1]:
        f=FRONT if i==1 else INSIDE
        a.box((0,i*1.17,1.19),(1.256,.977,.086),"seal",.172,.015,f)
        a.box((0,i*1.214,1.19),(1.168,.901,.053),"armor",.157,.01,f)
        a.tag("cargow",(0,i*1.245,1.177),.81,.145,f)
        for j in [-1,1]:
            p=V((i*1.157,j*.764,0))
            a.turn(p,Z,[(.189,.241,'titanium'),(.39,.123,'ink'),(.53,.252,'orange'),
                (.592,.272,'copper'),(1.643,.272,'silver'),(1.766,.241,'ink'),(1.882,.119)],'ink',32)
            a.shaft(p+Z*.797,p+V((i*.44,0,.083)),.053,'titanium')
            a.shaft(p+V((i*.44,0,0)),p+V((i*.44,0,.08)),.17,'armor')


pod()
field_case()
motor()
hopper()
total=0
for group in groups:
    ob=group.finish()
    total+=sum(len(poly.vertices)-2 for poly in ob.data.polygons)
publish.NAME='nadir'
publish.SRC=here
publish.DEST=here.parents[1]/'assets/nadir'
publish.export(groups,total)
manifest=publish.DEST/'manifest.json'
record=json.loads(manifest.read_text())
record.update(source='art/nadir/nadir.blend',generator='art/nadir/build.py',runtime='assets/nadir/nadir.glb')
manifest.write_text(json.dumps(record,indent=2)+'\n')
