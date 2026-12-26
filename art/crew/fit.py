"""Measured skin fit checks for the three portrait layers."""
from mathutils.bvhtree import BVHTree
from suitkit import *
from kinematics import present,sample,CLIPS
from portrait_data import CAST

def blink(rig):
    for role,m in CAST.items():
        ob=objects['Face'+role]
        test='Idle'+role
        mark={'Inez':91,'Sam':52,'Noor':77}[role]
        for frame in (1,mark):
            pose=present(rig,test,frame/CLIPS[test])
            target=ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
            geom=target.data
            basis=pose.rot['Head'].inverted()
            p0=joints['Head'].head
            points=[p0+basis@(v.co-pose.points['Head']) for v in geom.vertices]
            tree=BVHTree.FromPolygons(points,[p.vertices[:] for p in geom.polygons])
            def label(x,z):
                hit=tree.ray_cast(V((x*.001,.22,z*.001)),-Y)
                if not hit[0]: return '?'
                k=geom.materials[geom.polygons[hit[2]].material_index].name[8:]
                return {'Cornea':'o','Complexion':' ','Lash':'x','Catchlight':'+','TearLine':'-'}.get(k,'|')
            for s in SIDES:
                lines=[''.join(label(s*m['centre']+dx,m['z']+dz/2) for dx in range(-17,18)) for dz in range(20,-19,-1)]
                exposed=''.join(lines).count('o')
                print('BLINK',role,frame,s,exposed,flush=True)
                if frame==1:
                    assert 250<exposed<500,(role,s,exposed)
                else:
                    assert exposed==0,(role,s,exposed,[(i-18,line) for i,line in enumerate(lines) if 'o' in line])
    for b in rig.pose.bones:
        b.location=(0,0,0)
        b.rotation_quaternion=(1,0,0,0)
    bpy.context.view_layer.update()
