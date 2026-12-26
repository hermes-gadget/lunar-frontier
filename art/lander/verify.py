"""Geometry checks on the authored, triangulated Blender meshes, independent of physics."""
from mathutils.bvhtree import BVHTree
from tooling import *

MOVING={'CargoA','CargoB','CraneYaw','CraneBoom','CraneJib','HoistCable','HoistHead','HatchL','HatchR'}
ANCHOR=V((3.56,-.105,5.5))
EYE=V((0.,1.87,.645))
JIB_REACH=acos(-.448/EYE.length)-atan2(.645,1.87)

def cargo(name,angle,lift):
    p=V((3.56,-2.175 if name=='CargoA' else -4.493,2.707+lift))
    return ANCHOR+Matrix.Rotation(angle,3,'Z')@(p-ANCHOR)

def pose(hatches=0.,yaw=0.,arm=0.,line=1.902,transfer=None,lift=0.,a_down=False):
    nodes=bpy.data.objects
    nodes['HatchL'].location.x=-.59-hatches*1.28
    nodes['HatchR'].location.x=.59+hatches*1.28
    nodes['CraneYaw'].rotation_euler.z=yaw
    nodes['CraneJib'].rotation_euler.x=arm
    nodes['HoistCable'].scale.z=line/1.902
    nodes['HoistCable'].rotation_euler.x=-arm
    nodes['HoistHead'].location=EYE-Matrix.Rotation(-arm,3,'X')@Z*line
    nodes['HoistHead'].rotation_euler.x=-arm
    for name in ('CargoA','CargoB'):
        az=pi*.5 if name=='CargoA' and a_down else (yaw if transfer==name else 0)
        dz=-2.706 if name=='CargoA' and a_down else (lift if transfer==name else 0.)
        nodes[name].location=cargo(name,az,dz)
        nodes[name].rotation_euler.z=az
    bpy.context.view_layer.update()

def geometry(g):
    mesh=g.obj.data
    mesh.calc_loop_triangles()
    return [v.co.copy() for v in mesh.vertices],[tuple(t.vertices) for t in mesh.loop_triangles]

def check():
    nodes=bpy.data.objects
    pose()
    specs={g.name:geometry(g) for g in groups}
    def tree(name):
        verts,tri=specs[name]
        mat=nodes[name].matrix_world
        return BVHTree.FromPolygons([mat@v for v in verts],tri,all_triangles=True)
    cached={name:tree(name) for name in specs}
    fixed={k:v for k,v in cached.items() if k not in MOVING}
    errors={}
    def unique(a,b,tag,ta,tb):
        if (a,b) in errors: return
        hits=ta.overlap(tb)
        if hits:
            index=hits[0][0]
            verts,tri=specs[a]
            p=nodes[a].matrix_world@verts[tri[index][0]]
            errors[a,b]=(tag,len(hits),tuple(round(x,4) for x in p))
    def test(tag,movers,targets):
        dynamic={k:tree(k) for k in movers}
        for name,current in dynamic.items():
            for k,other in targets.items():
                if (k=='CranePedestal' and name=='CraneYaw'): continue
                unique(name,k,tag,current,other)
        for k in ('HoistCable','HoistHead'):
            if k in movers and 'CraneBoom' in movers:
                unique(k,'CraneBoom',tag,dynamic[k],dynamic['CraneBoom'])
    for i in range(9):
        pose(hatches=i/8)
        test('door-'+str(i),['HatchL','HatchR'],fixed)
    movers=['CraneYaw','CraneBoom','CraneJib','HoistCable','HoistHead']
    # A stays clear of the underside of the boom with a conservative 52 cm lift.
    for i in range(13):
        lift=0. if i==0 else .52
        yaw=max(0,i-1)*pi/22
        pose(yaw=yaw,transfer='CargoA',lift=lift,line=1.902-lift)
        test('A-yaw-'+str(i),movers+['CargoA'],dict(fixed,CargoB=cached['CargoB']))
    for i in range(9):
        lift=.52-(3.226*i/8)
        pose(yaw=pi/2,transfer='CargoA',lift=lift,line=1.902-lift)
        test('A-lower-'+str(i),movers+['CargoA'],fixed)
    # B can be retrieved after reeling in and extending the jib with no load.
    pose(a_down=True)
    ground_a=tree('CargoA')
    for i in range(10):
        pose(arm=JIB_REACH*i/9,line=.544,a_down=True)
        test('B-extend-'+str(i),movers,dict(fixed,CargoA=ground_a,CargoB=cached['CargoB']))
    second=6.246+(Matrix.Rotation(JIB_REACH,3,'X')@EYE).z-4.989
    for i in range(13):
        lift=0. if i==0 else .52
        yaw=max(0,i-1)*pi/22
        pose(yaw=yaw,arm=JIB_REACH,line=second-lift,transfer='CargoB',lift=lift,a_down=True)
        test('B-yaw-'+str(i),movers+['CargoB'],dict(fixed,CargoA=ground_a))
    for i in range(9):
        lift=.52-(3.226*i/8)
        pose(yaw=pi/2,arm=JIB_REACH,line=second-lift,transfer='CargoB',lift=lift,a_down=True)
        test('B-lower-'+str(i),movers+['CargoB'],dict(fixed,CargoA=ground_a))
    print('MECHANICS',len(errors),'possible overlaps across 63 mechanism poses',flush=True)
    for k,v in errors.items(): print('PENETRATION',k,v,flush=True)
    print('JIB_REACH',JIB_REACH,'B_HOIST',second,flush=True)
    pose()
    if errors: raise AssertionError('Inspect the articulated mesh overlaps above')
