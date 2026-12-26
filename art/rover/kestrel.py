"""Build Kestrel S6. Run from Blender with the arguments in README.md."""
from pathlib import Path
import argparse
import sys
from math import pi, tau, radians, sin, cos, sqrt
import bpy

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT/'assets'/'rover'
sys.dont_write_bytecode=True
sys.path.insert(0,str(HERE))
import geometry as g
import materials
import studio
import cockpit
import mobility
import coachwork
import finishes
import release
from geometry import (V,X,Y,Z,O,empty,batch,duplicate,panel,prism,shell,bezel,
                      poly,lathe,annulus,cyl,ring,tube,beam,rod,bolt,curve,edge_loop)

parser=argparse.ArgumentParser()
parser.add_argument('--revision', type=int, default=5)
parser.add_argument('--export',action='store_true')
parser.add_argument('--shots',nargs='*',default=[])
parser.add_argument('--width',type=int,default=1000)
parser.add_argument('--samples',type=int,default=6)
parser.add_argument('--out',type=Path,default=Path('/tmp/lf-art/rover'))
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
REV=g.REV=args.revision
if args.export and REV < 3:
    raise RuntimeError("Concepts are excluded from runtime exports.")
args.out.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
g.TARGET=bpy.data.collections.new("S6 | flight article")
bpy.context.scene.collection.children.link(g.TARGET)
materials.create()
if REV >= 3:
    finishes.apply(OUT/'textures' if args.export else args.out/'textures')

ROOT_NODE=empty("KestrelS6", size=.26)
CAB=empty("Cabin",ROOT_NODE)
DOOR=empty("GullWing_L",CAB,(-1.25,.88,2.675))
CARGO=empty("CargoRack",ROOT_NODE,(0,-1.78,1.21))
MAST=empty("SensorMast",ROOT_NODE,(.65,-.40,2.86))
ANCHORS = {
    'DriverEye':(-.38,.72,2.29),
    'PassengerEye':(.38,.72,2.29),
    'Boarding':(-1.64,.875,.48),
    'Exit':(-2.32,.875,.03),
    'Hitch':(0,-2.721,.702),
    'CargoAnchor':(0,-1.78,1.229),
    'Beam_L':(-.643,2.593,1.343),
    'Beam_R':(.643,2.593,1.343),
}
for name, position in ANCHORS.items():
    empty(name,ROOT_NODE,position)
WHEEL_X=1.545
WHEEL_Y=1.810
RADIUS=.625


def glass_edges(obj):
    # Per-pane unit coordinates for the laminated edge and ceramic-dot band.
    # Keep UV0 in metres for normal import and preserve the exact aperture.
    me=obj.data
    edge=me.uv_layers.new(name='Pane_clear')
    assert len(me.uv_layers)==2
    for face in me.polygons:
        assert len(face.loop_indices)==4
        for j,li in enumerate(face.loop_indices):
            z=me.vertices[me.loops[li].vertex_index].co.z
            edge.data[li].uv=(float(j in (1,2)),float(z>face.center.z))
    me.uv_layers.active_index=0


def cross_section(z,yfront,xf=.825,side=1.19,yshoulder=1.535,rear=-.915):
    return [V((x,y,z)) for x,y in ((xf,yfront),(-xf,yfront),
             (-side,yshoulder),(-side,-.615),(-.90,rear),(.90,rear),
             (side,-.615),(side,yshoulder))]


def cab_shape():
    with batch("PressurePan",CAB):
        shell([cross_section(.83,1.985,.70,.82),
               cross_section(.86,2.10,.76,.91),
               cross_section(1.085,2.266,.765,1.16),
               cross_section(1.19,2.299),
               cross_section(1.247,2.299)], "Graphite")
        shell([cross_section(.955,2.156,.8,1.065),
               cross_section(1.095,2.312,.834,1.174),
               cross_section(1.177,2.329,.834,1.191)],'Bone')
        # Shaped nose and sealed rear pressure bulkhead. The cabin has a real interior.
        a=cross_section(1.119,2.306)
        b=cross_section(1.211,2.381)
        c=cross_section(1.506,2.342)
        d=cross_section(1.586,2.275)
        for i in (0,1,7):
            j=(i+1)%8
            shell([(l[i],l[j]) for l in (a,b,c,d)],'Ceramic',False)
            # The dark interior liner closes the inner face even with GPU
            # backface culling active. This is visible below the quarter lights.
            inset=-Y*.015 if i==0 else X*(.015 if i==1 else -.015)
            shell([(l[j]+inset,l[i]+inset) for l in (a,b,c,d)],'Seal',False)
        for i in (3,4,5):
            j=(i+1)%8
            e=cross_section(2.674,2.03)
            shell([(l[i],l[j]) for l in (a,d,e)],'Bone',False)
            shell([(l[j]+Y*.018,l[i]+Y*.018) for l in (a,d,e)],'Fabric',False)
        for s in (-1,1):
            n=X*s
            panel((1.146*s,-.159,1.96),n,.915,1.453,.090,"Ceramic",.042,.012)
            panel((1.14*s,1.47,1.96),n,.14,1.453,.08,"Ceramic",.032,.008)
            panel((1.163*s,.85,1.274),n,1.15,.135,.066,'Graphite',.034,.006)
            panel((1.21*s,-.192,1.956),n,.659,1.213,.07,'Graphite',.105,.014)
            panel((1.256*s,-.192,1.956),n,.61,1.164,.046,'Bone',.09,.008)
            panel((1.283*s,-.19,2.15),n,.498,.523,.032,'Gunmetal',.064,.005)
            for j in range(9):
                panel((1.306*s,-.19,1.95+.05*j),n,.444,.028,.024,'Titanium',.008,.003)
            panel((1.29*s,-.19,1.673),n,.504,.248,.035,'Amber',.025,.005)
    with batch("CanopySeal",CAB):
        w0=cross_section(1.576,2.284)
        w1=cross_section(2.642,2.015,.784)
        for i in (0,1,2,7):
            beam(w0[i],w1[i],.076,.10,'Graphite',Y,.026,.009)
        for i in (0,1,7):
            j=(i+1)%8
            beam(w0[i],w0[j],.109,.085,'Graphite',Z,.022,.005)
            beam(w1[i],w1[j],.100,.107,'Graphite',Z,.022,.005)
        for s in (-1,1):
            beam((s*1.21,1.515,1.528),(s*1.21,1.515,2.665),
                 .117,.093,'Porcelain',Y,.032,.006)
        # Front edge clamps retain the pressure seals. Two paired conductors
        # end under the lower gasket, below the existing bonnet sightline.
        for side in (-1,1):
            for i in range(2):
                x=side*(.432+.162*i)
                panel((x,2.337,1.571),Y,.086,.051,.024,'Gunmetal',.012,.003)
                for k in (-1,1):
                    bolt((x+k*.026,2.353,1.57),Y,.005,'Titanium')
            panel((side*.737,2.334,1.574),Y,.056,.041,.018,'Copper',.008,.002)
            for j in (-1,1):
                panel((side*.737+j*.011,2.345,1.57),Y,.007,.026,.006,'Seal',.002,.0008)
    with batch("Windshield",CAB) as front:
        for i in (0,1,7):
            j=(i+1)%8
            poly((w0[i],w0[j],w1[j],w1[i]),'Glass')
    glass_edges(front.object)
    with batch("Sunshield",CAB):
        shell([cross_section(2.600,2.046,.817,1.227),
               cross_section(2.657,2.137,.865,1.257),
               cross_section(2.682,2.15,.865,1.257)],'Graphite')
        shell([cross_section(2.676,2.15,.865,1.257),
               cross_section(2.739,2.173,.869,1.264),
               cross_section(2.842,1.980,.765,1.178),
               cross_section(2.86,1.92,.75,1.159)],'Ceramic')
        panel((0,.585,2.876),Z,1.41,2.17,.044,'Gunmetal',.115,.010)
        for i in range(4):
            panel((0,-.207+.528*i,2.907),Z,1.343,.50,.032,'Solar',.042,.007)
        for s in (-1,1):
            panel((s*.916,.704,2.887),Z,.265,1.829,.064,'Bone',.083,.010)
            tube([(s*1.042,-.34,2.816),(s*1.042,-.25,2.98),(s*1.042,-.17,3.025),
                  (s*1.042,1.51,3.025),(s*1.042,1.61,2.99),(s*1.042,1.68,2.81)],
                  .024,'Titanium',12)
    for s in (-1,1):
        label='Port' if s==-1 else 'Starboard'
        par=DOOR if s==-1 else CAB
        n=X*s
        with batch(label+"_PressureHatch",par):
            bezel((1.179*s,.864,1.967),n,1.163,1.388,.122,'Seal',.063,.118)
            bezel((1.226*s,.864,1.960),n,1.105,1.317,.097,'Ceramic',.076,.13)
            panel((1.223*s,.864,1.552),n,1.040,.493,.101,'Ceramic',.063,.014)
            bezel((1.228*s,.864,2.143),n,1.009,.827,.105,'Graphite',.076,.138)
            panel((1.258*s,.864,1.562),n,.996,.10,.041,'Amber',.015,.005)
            panel((1.29*s,.53,1.55),n,.21,.124,.04,'Seal',.032,.009)
            panel((1.317*s,.53,1.55),n,.16,.045,.026,'Amber' if s<0 else 'Titanium',.017,.004)
        with batch(label+"_Pane",par) as pane:
            poly([V((1.24*s,y,z)) for y,z in ((.394,1.755),(1.335,1.755),
                  (1.335,2.527),(.394,2.527))],'Glass',n)
        glass_edges(pane.object)
    with batch("DescentLadder",CAB):
        for i in range(4):
            x=-1.24-.132*i
            z=1.204-.234*i
            panel((x,.900,z),Z,.237,.472,.059,'Gunmetal',.025,.005)
            panel((x-.111,.900,z+.008),-X,.446,.034,.022,'Amber',.008,.002)
        for s in (-1,1):
            beam((-1.16,.9+.218*s,1.253),(-1.656,.9+.218*s,.459),
                 .048,.055,'Titanium',Y,.008)
    coachwork.nose(CAB)
    coachwork.canopy(CAB,DOOR)


def wheel(s):
    center = V((s*WHEEL_X,0,RADIUS))
    with batch("Tire",None,center) as tire:
        mobility.spring_wheel(center,s)
    with batch("Cowl",None,center) as shield:
        mobility.fender(center,s)
    return tire.object,shield.object


def bogies():
    for s, tag in ((-1,'L'),(1,'R')):
        tire, shield = wheel(s)
        for y, idx in ((WHEEL_Y,'F'),(0,'M'),(-WHEEL_Y,'R')):
            key=idx+tag
            pos=V((s*WHEEL_X,y,RADIUS))
            link=empty('Suspension_'+key,ROOT_NODE,pos,.09)
            steer=empty('Steer_'+key,link,pos,.115)
            duplicate(tire,steer,pos,'Wheel_'+key)
            duplicate(shield,steer,pos,'Fender_'+key)
        bpy.data.objects.remove(tire,do_unlink=True)
        bpy.data.objects.remove(shield,do_unlink=True)


def cargo():
    with batch("StowageDeck",CARGO):
        panel((0,-1.799,1.106),Z,2.343,1.648,.167,'Bone',.121,.021)
        panel((0,-1.799,1.201),Z,2.137,1.506,.052,'Gunmetal',.102,.01)
        for s in (-1,1):
            p=V((s*.945,-1.776,1.602))
            lathe(p,Y,[(-.764,.084),(-.70,.182),(-.606,.221),(.60,.221),
                      (.70,.182),(.764,.084)],'MLI',40)
            for j in (-1,1):
                cyl(p+Y*.49*j,Y,.238,.086,'Graphite',36)
                panel((s*.954,-1.776+.49*j,1.43),Z,.48,.14,.37,'Bone',.025,.007)
            panel((s*1.193,-1.796,1.641),s*X,1.496,.221,.063,'Ceramic',.041,.009)
            panel((s*.733,-2.641,1.08),-Y,.54,.142,.069,'Graphite',.04,.006)
            panel((s*.813,-2.681,1.08),-Y,.283,.081,.038,'Alert',.018,.004)
        for i,s in enumerate((-1,1)):
            with batch("SampleCase_"+str(i),CARGO):
                p=V((s*.335,-1.77,1.524))
                panel(p,Z,.617,1.248,.576,'Copper',.071,.021)
                panel(p+Z*.315,Z,.637,1.265,.114,'Bone',.071,.017)
                coachwork.case(p,s)
    with batch("Uplink",MAST):
        for ht,r,l,material in ((2.939,.18,.146,'Graphite'),(3.045,.119,.131,'Amber'),
                   (3.244,.062,.364,'Nickel'),(3.405,.109,.081,'Gunmetal')):
            cyl((.65,-.40,ht),Z,r,l,material)
        panel((.65,-.40,3.57),Y,.71,.242,.297,'Ceramic',.058,.015)
        panel((.65,-.239,3.565),Y,.634,.188,.086,'Graphite',.038,.009)
        for s in (-1,1):
            cyl((.65+.225*s,-.152,3.575),Y,.079,.103,'Titanium')
            cyl((.65+.225*s,-.089,3.575),Y,.067,.026,'Optic')
        panel((.65,-.19,3.559),Y,.169,.048,.023,'Aqua',.014,.002)
    with batch("Whip",CAB):
        cyl((-.87,-.547,2.935),Z,.062,.244,'Graphite')
        rod((-.87,-.547,3.0),(-.87,-.660,3.802),.009,'Titanium')


def build():
    mobility.chassis(ROOT_NODE,WHEEL_X,WHEEL_Y,RADIUS)
    cab_shape()
    bogies()
    cargo()
    coachwork.array(CAB,MAST)
    coachwork.rack(CARGO,CAB)
    cockpit.cabin(CAB,DOOR)


build()
print("K6 geometry built",len(bpy.data.objects),flush=True)
if args.export:
    release.save(HERE,OUT,REV,ROOT_NODE)
if args.shots:
    studio.start(args.samples,args.width)
    for shot in args.shots:
        DOOR.rotation_euler.y = radians(102) if shot=='boarding' else 0
        studio.capture(args.out / f"r{REV}_{shot}.png",shot)
