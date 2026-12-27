"""Original modular rail and cargo infrastructure. Blender +Y maps to Godot -Z."""
from pathlib import Path
import sys
here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent / "lander"))
from tooling import *
import publish

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
surfaces()
BOTH=(-1,1)


def arrows(a,p,f,tone):
    for j in range(2):
        a.prism(p+f[1]*j*.39,[(-.62,-.19),(0,.115),(.62,-.19),(.62,-.01),(0,.295),(-.62,-.01)],.012,tone,f)


def island(a, x, y, s):
    p=V((x,y,0))
    f=side(s)
    a.box(p+Z*.51,(1.04,1.84,.76),'ink',.143,.026)
    a.box(p+Z*.89,(1.13,1.92,.09),'orange',.14,.012)
    for j in BOTH:
        door=p+Y*(j*.429)+X*(s*.521)+Z*.52
        a.box(door,(.804,.55,.072),'mist',.059,.012,f)
        a.box(door+X*s*.04+Z*.139,(.51,.081,.041),'seal',.021,.005,f)
        for k in range(4):
            a.box(door+X*s*.04-Z*(.179-k*.051),(.52,.029,.04),'armor',.007,0,f)
        for h in BOTH:
            a.bolt(door+Y*.336*h+X*s*.042,X*s,.024,'titanium')
    a.box(p+Z*1.02,(.79,1.62,.17),'ivory',.08,.017)
    for dy in (-.59,.59):
        a.shaft(p+Y*dy+Z*1.03,p+Y*dy+Z*1.2,.198,'titanium')
    a.tag('caution',p+Z*1.109,.58,.163)


def base(name,w,l,far=False):
    a=Batch(name+('Far' if far else ''))
    a.box((0,0,.058),(w,l,.116),'armor',.32,.0 if far else .014)
    if far:return a
    for j in range(round(l)):
        y=j-(l-1)/2
        a.box((0,y,.12),(w-.54,.978,.024),'grid',.045)
        for s in BOTH:
            a.box((s*(w*.5-.39),y,.139),(.32,.887,.026),'ink',.023)
            for k in BOTH:
                a.box((s*(w*.5-.39),y+.225*k,.154),(.176,.292,.013),'orange',.017)
    for s in BOTH:
        a.box((s*(w*.5-.14),0,.136),(.131,l-.36,.052),'alloy',.022,.009)
    return a


def station(rail,far):
    w,l=(8,14) if rail else (8.8,10)
    a=base('Switchyard' if rail else 'Exchange',w,l,far)
    x=3.12 if rail else 3.6
    b=2.015 if rail else 2.485
    for s in BOTH:
        a.box((s*b,0,.145),(.12,l-.45,.027),'orange')
        if far:
            a.box((s*x,0,.51),(1.1,4,.84),'ivory')
            for j in BOTH:a.box((s*x,2*j,2.),(.27,.35,3.64),'armor')
            a.box((s*x,0,3.61),(1.51,5.38,.35),'ivory')
            continue
        for j in BOTH:
            # Empty lanes and high-contrast stop marks make both approaches legible.
            a.box((s*(b-.22),j*(l*.5-.72),.154),(.32,.105,.026),'lamp')
            for k in range(4):
                p=V((s*(b+.408),j*(l*.5-.59-k*.32),.152))
                a.prism(p,[(-.303,-.118),(-.303,.01),(.303,.224),(.303,.092)],.013,'ivory')
            island(a,s*x,j*1.012,s)
            post=V((s*x,j*1.97,0))
            a.box(post+Z*2.05,(.291,.355,3.26),'ink',.06,.013)
            for h in (1.17,1.31,3.19):
                a.box(post+Z*h,(.355,.405,.087),'orange',.055,.011)
            a.beam(post+Z*2.72,post+Y*j*.69+Z*3.44,.12,.12,'titanium')
            a.shaft(post+X*(s*.169)+Z*1.37,post+X*(s*.169)+Z*3.12,.044,'brass')
            for k in range(6):
                a.box(post+Z*(1.54+.194*k)+Y*j*.19,(.167,.035,.085),'mist',.01)
        roof=V((s*x,0,3.59))
        a.box(roof,(1.4,5.48,.284),'ink',.12,.037)
        a.box(roof+Z*.135,(1.52,5.59,.127),'orange',.145,.009)
        for i in range(5):
            a.box(roof+Y*(i-2)*1.067+Z*.221,(1.39,1.041,.11),'ivory',.082,.015)
        for j in BOTH:
            a.box(roof+X*j*.59-Z*.151,(.089,4.86,.078),'lamp',.014)
            face=roof+Y*j*2.739
            a.tag('cargow' if not rail else 'wingw',face,.79 if not rail else .18,.148,FRONT if j==1 else INSIDE)
        a.box(roof+X*s*.705,(.022,4.45,.227),'ink')
        a.tag("cargow",roof+X*s*.72,.955,.165,side(s))
        a.pipe([(s*(x+.34),.94,1.1),(s*(x+.34),.94,2.23),(s*(x+.34),-.94,2.23),(s*(x+.34),-.94,1.1)],.056,'titanium',.155)
        a.box((s*x,0,2.165),(.443,1.45,.941),'ivory',.062,.027)
        a.box((s*(x+.221),0,2.176),(.064,1.33,.76),'seal',.032,.018)
        a.tag(2 if rail else 3,(s*(x+.258),0,2.176),.718,.718,side(s))
    if not far:
        for j in BOTH:arrows(a,Y*(-j*(l*.5-1.43))+Z*.148,frame(X*j,Y*j),'ivory')
    if rail:
        # Both ends of a parked car must have rail under all of their bogies.
        for s in BOTH:
            a.box((s*.972,0,.329),(.12,12.36,.201),'ink')
            a.box((s*.972,0,.42),(.163,12.44,.04),'alloy')
        if not far:
            for i in range(-5,6):
                a.box((0,i,.195),(2.6,.299,.12),'titanium',.04,.01)
    else:
        for s in BOTH:a.box((s*1.703,0,.138),(.67,l-.368,.012),'seal')


def crane():
    a=Batch("Crane")
    a.box((0,0,3.604),(5.96,.366,.268),'titanium',.045,.02)
    for s in BOTH:
        a.box((s*2.64,0,3.672),(.66,.75,.37),'orange',.1,.021)
        a.box((s*2.78,0,3.8),(.265,.81,.19),'ink',.051,.017)
        a.box((0,.189*s,3.575),(5.11,.04,.119),'ivory')
    a.box((0,0,3.66),(1.49,.86,.453),'ivory',.129,.026)
    a.box((0,0,3.455),(1.66,.858,.126),'orange',.09,.01)
    for s in BOTH:
        a.tag('lift',(0,s*.437,3.686),.71,.19,FRONT if s==1 else INSIDE)
        for x in BOTH:
            p=V((x*.558,s*.421,3.683))
            a.shaft(p,p+Y*s*.056,.119,'black')
            a.shaft(p,p+Y*s*.059,.076,'amber')
    for i in range(-4,5):
        a.box((i*.131,0,3.906),(.054,.635,.065),'armor',.016,.004)


def pad(far):
    a=base('LaunchRing',8,8,far)
    a.shaft((0,0,.132),(0,0,.202),2.84,'ink',48)
    a.shaft((0,0,.198),(0,0,.211),2.3,'grid',48)
    if far:return
    for i in range(32):
        v=Y*cos(i*pi/16)+X*sin(i*pi/16)
        u=v.cross(Z)
        f=frame(u,v)
        a.box(v*2.573+Z*.204,(.469,.427,.063),'ivory' if i%8 else 'orange',.025,.005,f)
        a.box(v*2.59+Z*.24,(.227,.064,.039),'amber' if i%4==0 else 'titanium',.007,0,f)
        a.box(v*2.211+Z*.213,(.383,.064,.013),'orange',.004,0,f)
        if i%2==0:
            a.box(v*2.985+Z*.184,(.282,.264,.093),'ink',.064,.014,f)
            a.box(v*2.985+Z*.239,(.185,.097,.037),'lamp',.025,.005,f)
    for s in BOTH:
        a.box((s*.55,0,.226),(.226,1.87,.024),'ivory')
        for j in BOTH:
            for k in range(9):
                a.box((s*1.15,j*.76+(k-4)*.091,.225),(.54,.067,.027),'black',.01)
            p=V((s*3.03,j*3.12,0))
            a.box(p+Z*.301,(.931,.85,.331),'ink',.104,.02)
            a.box(p+Z*.51,(.893,.84,.117),'orange',.095,.01)
            a.box(p+Z*.6,(.713,.68,.147),'ivory',.093,.011)
            a.tag('fuel',p+Z*.683,.625,.173)
            a.pipe([p+X*s*.298+Z*.68,p+X*s*.298+Z*.86,p-X*s*.298+Z*.86,p-X*s*.298+Z*.68],.029,'alloy',.066)
        a.pipe([(s*3.47,-2.97,.46),(s*3.47,2.97,.46)],.065,'copper')
        a.pipe([(s*3.47,-2.97,.29),(s*3.47,2.97,.29)],.061,'alloy')
        for y in range(-2,3):
            a.box((s*3.47,y,.311),(.19,.135,.44),'armor',.029,.007)
    a.box((0,0,.226),(1.117,.264,.024),'ivory')


def signal():
    a=Batch('Semaphore')
    a.box((0,0,.386),(.671,.626,.762),'ink',.08,.023)
    a.box((0,0,.481),(.714,.643,.494),'ivory',.082,.014)
    a.box((0,0,.787),(.669,.611,.122),'orange',.077,.011)
    a.shaft((0,0,.707),(0,0,2.71),.115,'armor')
    for i in range(7):
        a.shaft((0,0,.855+i*.195),(0,0,1.007+i*.195),.122,'orange' if i%2==0 else 'ivory')
    a.box((0,0,2.784),(.724,.428,1.423),'ink',.142,.035)
    a.box((0,0,3.463),(.776,.564,.105),'orange',.112,.01)
    for s in BOTH:
        f=FRONT if s==1 else INSIDE
        for h in (2.484,3.083):
            p=V((0,s*.208,h))
            a.shaft(p,p+Y*s*.075,.264,'alloy',24)
            a.shaft(p,p+Y*s*.081,.231,'seal',24)
            a.box(p+Y*s*.15+Z*.257,(.581,.372,.049),'ink',.051,.009)
        a.box((0,s*.336,.45),(.46,.331,.033),'black',.028,.006,f)
        a.tag('power',(0,s*.359,.455),.409,.113,f)
        a.pipe([(s*.25,0,.789),(s*.25,0,1.36),(s*.131,0,1.36)],.042,'brass')
    for key,h in [('Stop',3.083),('Go',2.484)]:
        b=Batch(key)
        for s in BOTH:
            f=FRONT if s==1 else INSIDE
            p=V((0,s*.303,h))
            if key=='Stop':b.box(p,(.392,.133,.033),'lamp',.022,0,f)
            else:b.prism(p,[(-.18,-.135),(0,.044),(.18,-.135),(.18,.011),(0,.193),(-.18,.011)],.033,'lamp',f)


for far in (False,True):
    station(True,far)
    station(False,far)
    pad(far)
crane()
signal()
total=0
for part in groups:
    ob=part.finish()
    total+=sum(len(poly.vertices)-2 for poly in ob.data.polygons)
publish.NAME='infrastructure'
publish.SRC=here
publish.DEST=here.parents[1]/'assets/frontier_transit'
publish.export(groups,total)
manifest=publish.DEST/'manifest.json'
record=json.loads(manifest.read_text())
record.update(source='art/frontier_transit/infrastructure.blend',generator='art/frontier_transit/build.py',
              runtime='assets/frontier_transit/infrastructure.glb',lod='Dedicated distance meshes for rail, road and hopper platforms, plus automatic mesh LOD.')
manifest.write_text(json.dumps(record,indent=2)+'\n')
