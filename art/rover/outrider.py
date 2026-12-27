"""Draw the Outrider R2. Blender 4.5, metres, +Y toward the tractor.
Run blender --background --factory-startup -t 2 --python art/rover/outrider.py
from the project directory. The tyres use the Kestrel rear wheel meshes at runtime.
"""
from pathlib import Path
import sys
import bpy

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / 'art/borer'))
from workshop import Part, V, X, Y, Z, BOTH, PLAN, frame, side, prepare, atelier

AFT = frame(X, Z)
EYE = V((0, 3.42, .94))


def drawbar(a):
    for s in BOTH:
        knuckle = V((.85*s,1.08,.865))
        joint = EYE - Y*.31 + X*(s*.114)
        a.beam(knuckle,joint,.174,.167,'alloy',.014)
        a.shaft(knuckle+Z*.083,joint+Z*.084,.021,'silver',10)
        a.beam(knuckle,joint,.182,.091,'amber',.01)
        a.band(knuckle+Z*.082,Z,.078,.097,'seal')
        a.lug(knuckle+.124*Z,Z,.042)
    a.beam((-.38,2.212,.945),(.38,2.212,.945),.121,.08,'ink')
    a.box((0,2.212,1.),(.28,.2,.064),'ivory',.044,.009)
    a.stripe((0,2.212,1.033),PLAN,3,.061,.032,.14,'clay')
    a.turn(EYE,Y,[(-.57,.075,'paint'),(-.466,.075,'titanium'),(-.45,.104),
             (-.415,.104,'seal'),(-.37,.097,'silver'),(-.22,.097,'orange'),
             (-.205,.151),(-.13,.151),(-.045,.109)],'orange',20)
    a.turn(EYE,Z,[(-.134,.092,'seal'),(-.103,.131,'alloy'),(.103,.131,'paint'),
             (.11,.11,'amber'),(.15,.11)],'alloy')
    a.lug(EYE+Z*.152,Z,.058)
    # Retained service cable with real slack for the articulation.
    a.pipe([(-.58,1.27,1.),(-.58,1.68,.936),(-.298,2.55,.936),
            (-.129,2.93,.927),(-.129,3.05,.927)],.026,'copper',.12)
    for y,x in [(1.68,.58),(2.55,.298)]:
        a.box((-x,y,.942),(.091,.045,.092),'paint',.01,.003)


def tractor(a):
    # This part belongs to the Kestrel tail, with its origin at the eye.
    a.box((0,.554,.006),(1.085,.154,.264),'ink',.041,.011)
    a.box((0,.472,.008),(.975,.04,.188),'alloy',.02,.007)
    for s in BOTH:
        a.beam((s*.45,.49,0),(s*.094,.185,0),.111,.129,'armor')
        for x in [.13,.392]:a.lug(V((s*x,.446,.051)),-Y,.026)
    a.band((0,.293,0),Y,.36,.088,'carbon',16)
    a.band((0,.254,0),Y,.127,.113,'clay',16)


def chassis(a):
    # Shallow U-channel, twin crossheads, and open-web underframe.
    a.box((0,0,.88),(2.14,2.855,.208),'ink',.157,.028)
    a.box((0,.03,1.005),(2.049,2.697,.059),'titanium',.161,.009)
    for y in (-1.1,-.55,0,.55,1.1):
        a.box((0,y,1.042),(1.98,.064,.029),'carbon',.012)
        for s in BOTH:a.lug(V((.912*s,y,1.058)),Z,.014)
    for x in (-.684,0,.684):
        a.box((x,.03,1.025),(.133,2.52,.059),'armor',.011,.005)
        a.box((x,.03,1.057),(.034,2.33,.009),'silver')
    for s in BOTH:
        a.box((s*.796,0,.693),(.188,2.718,.213),'armor',.037,.015)
        a.box((s*.795,.03,.572),(.205,2.643,.048),'silver',.015,.007)
        for end in BOTH:
            a.beam((0,end*.204,.728),(s*.663,end*1.122,.676),.084,.103,'alloy')
        a.box((s*1.026,.032,1.148),(.157,2.74,.254),'pearl',.055,.017)
        a.box((s*1.026,0.,1.285),(.165,2.726,.056),'seal',.045,.006)
        for y in (-1.119,-.458,.458,1.119):
            a.box((s*1.029,y,1.215),(.184,.125,.219),'alloy',.018,.008)
            a.box((s*1.131,y,1.245),(.036,.112,.141),'clay',.014,.006)
        a.box((s*.76,0,.636),(.197,.432,.238),'carbon',.027,.014)
        for y in (-.178,.178):a.lug(V((s*.883,y,.624)),X*s,.023)
    a.box((0,1.344,1.12),(2.143,.132,.361),'ink',.051,.012)
    p = a.panel(V((0,1.404,1.109)),frame(-X,Z),1.972,.264,'ivory')
    a.label(p,frame(-X,Z),'KESTREL / R2',.11,'carbon')


def fender(a,s):
    # A three-piece fender leaves the tread visible and has 40 mm bump clearance.
    x = 1.46*s
    a.box((x,0,1.586),(.677,1.216,.11),'ivory',.091,.023)
    a.box((x,0,1.649),(.495,.831,.022),'ink',.046,.005)
    for i in range(5):
        a.box((x,(i-2)*.133,1.668),(.384,.043,.018),'alloy',.014,.004)
    for end in BOTH:
        start=V((x,end*.546,1.587))
        edge=V((x,end*.874,1.198))
        a.beam(start,edge,.658,.108,'ivory',.021)
        a.beam(start*.35+edge*.65,start*.077+edge*.923,.684,.127,'orange',.009)
        a.box((x,end*.879,1.142),(.65,.123,.156),'ink',.034,.011)
        a.beam((s*.923,end*.944,.938),(s*1.411,end*.863,1.173),.096,.104,'alloy')
        a.beam((s*1.118,end*.327,1.589),(s*1.04,end*.848,1.098),.069,.079,'titanium')
        a.pipe([(s*1.116,end*1.096,1.113),(s*1.542,end*1.096,1.113),
                (s*1.618,end*.931,1.213)],.031,'copper')
    p=a.panel(V((s*1.79,0,1.573)),side(s),1.009,.191,'clay',.027)
    a.label(p,side(s),'R2  /  900 KG',.075,'bone')


def rear(a):
    # Backup optics live above the rear sill at Godot (0,1.39,1.555).
    a.box((0,-1.329,.913),(2.828,.261,.503),'ink',.135,.017)
    p=a.panel(V((0,-1.459,.98)),AFT,1.742,.332,'ivory',.046)
    a.label(p,AFT,'OUTRIDER  R2',.151,'paint')
    a.box((0,-1.487,.699),(2.376,.102,.099),'silver',.022,.009)
    a.box((0,-1.355,1.275),(1.887,.156,.13),'ivory',.029,.005)
    a.box((0,-1.366,1.383),(.384,.164,.213),'seal',.039,.011)
    a.turn((0,-1.44,1.39),-Y,[(0,.078,'alloy'),(.053,.078,'paint'),(.079,.067,'teal'),
            (.082,.046,'ink'),(.091,.036)],'black',24)
    for s in BOTH:
        a.box((s*.543,-1.448,1.279),(.644,.013,.076),'amber')
        a.stripe((s*.543,-1.456,1.279),AFT,5,.117,.059,.075)
        a.box((s*1.111,-1.459,1.007),(.43,.083,.319),'seal',.044,.009)
        a.box((s*1.111,-1.506,1.007),(.398,.031,.252),'armor',.033,.009)
        for x in (.932,1.286):
            a.lug(V((s*x,-1.538,1.01)),-Y,.015)
        a.pipe([(s*.881,-1.37,1.205),(s*.881,-1.37,1.435),
                (s*1.128,-1.37,1.435),(s*1.128,-1.37,1.169)],.033,'orange',.047)
        a.beam((s*.723,-1.263,.755),(s*1.42,-1.14,.708),.093,.084,'titanium')
        a.box((s*1.32,-1.185,.627),(.404,.135,.146),'clay',.038,.004)
        a.box((s*1.32,-1.27,.615),(.179,.062,.064),'seal',.017)


def arm(a,s):
    for end in BOTH:
        a.beam((0,end*.178,0),(s*.631,end*.045,0),.089,.103,'silver')
    a.band((s*.45,0,0),s*X,.559,.082,'armor')
    a.band((s*.37,0,0),s*X,.14,.108,'copper')
    a.band((s*.555,0,0),s*X,.14,.089,'seal')


def pod(a):
    # One sealed pallet is repeated under the second pair of buckles at 450 kg.
    a.box((0,0,.066),(1.786,2.335,.111),'paint',.115,.014)
    a.box((0,0,.245),(1.744,2.312,.339),'copper',.134,.021)
    a.box((0,0,.284),(1.774,2.268,.162),'ash',.16,.009)
    a.box((0,0,.457),(1.805,2.361,.103),'bone',.15,.018)
    a.box((0,0,.509),(1.445,2.04,.023),'mist',.137,.009)
    for y in (-.753,0,.753):
        a.box((0,y,.534),(1.55,.1,.026),'orange',.019,.004)
        for s in BOTH:
            a.box((s*.885,y,.286),(.066,.094,.483),'clay',.012)
            a.box((s*.92,y,.29),(.052,.166,.181),'paint',.016)
            a.box((s*.947,y,.313),(.036,.112,.052),'alloy')
    for s in BOTH:
        a.box((s*.569,0,.549),(.106,2.383,.03),'paint',.021,.004)
        for end in BOTH:
            a.box((s*.569,end*1.18,.303),(.106,.055,.491),'paint',.009,.004)
            a.box((s*.57,end*1.215,.282),(.149,.038,.154),'amber',.014)
    p=a.panel(V((0,-1.134,.269)),AFT,.705,.196,'ivory',.024)
    a.label(p,AFT,'R2 / LS',.096,'seal')


def draw(tier):
    prepare(tier)
    for group,finish in atelier.FINISH.items():
        finish.name='Outrider'+group
    frame_mesh=Part('R2Frame')
    chassis(frame_mesh)
    drawbar(frame_mesh)
    rear(frame_mesh)
    parts=[frame_mesh]
    for name,fn in [('Tractor',tractor),('FreightPod',pod)]:
        piece=Part(name)
        fn(piece)
        parts.append(piece)
    lenses=Part('TailLenses')
    for s in BOTH:
        fender(frame_mesh,s)
        label='L' if s<0 else 'R'
        piece=Part('Link'+label,(s*.781,0,.625))
        arm(piece,s)
        parts.append(piece)
        for z in (.96,1.066):
            lenses.box((s*1.111,-1.538,z),(.306,.045,.075),'red',.016,.008)
    parts.append(lenses)
    for part in parts:
        part.end()
    bpy.context.view_layer.update()
    path=ROOT/'assets/rover'/('outrider_low.glb' if tier=='low' else 'outrider.glb')
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_apply=True,
        export_materials='EXPORT',export_vertex_color='ACTIVE',export_all_vertex_colors=False,
        export_texcoords=True,export_normals=True,export_tangents=False,export_yup=True,
        export_animations=False,export_lights=False,export_cameras=False)
    if 'FINISHED' not in result:
        raise RuntimeError('Outrider export failed')
    print(tier,'Outrider written to',path)


for level in ['high','low']:
    draw(level)
