"""Inspect the animated wrist poses, tool fit and final first-person framing."""
import numpy as np
from mathutils.bvhtree import BVHTree
from handkit import *
from gestures import sample,present
from probe import SkinProbe
import pilot_grip

def mesh_test(objects,probes,pose):
    geometry={}
    clouds={}
    for k in ('Gauntlets','Reader','Needle'):
        vertices=probes[k].position(pose)
        clouds[k]=vertices
        data=objects[k].data
        data.calc_loop_triangles()
        polys=[tuple(t.vertices) for t in data.loop_triangles]
        geometry[k]=(BVHTree.FromPolygons(vertices,polys,all_triangles=True),polys)
    for a,b in [('Reader','Gauntlets'),('Needle','Reader')]:
        hits=geometry[a][0].overlap(geometry[b][0])
        keys=defaultdict(int)
        for i,j in hits:
            tri=geometry[b][1][j]
            v=objects[b].data.vertices[tri[0]]
            key=objects[b].vertex_groups[max(v.groups,key=lambda g:g.weight).group].name
            keys[key]+=1
        if a=='Needle':
            assert not hits,'sweep catches the bezel'
            continue
        # The resilient grip and compressed glove intentionally touch.
        # Test the local depth and reject clipping through the knuckles.
        depth=0.
        contact=100.
        for i,j in hits:
            for idx in geometry[a][1][i]:
                p=V(clouds[a][idx])
                q,n,face,d=geometry[b][0].find_nearest(p)
                if n.dot(p-q)<0: depth=max(depth,d)
        for i,v in enumerate(objects[a].data.vertices):
            group=objects[a].vertex_groups[v.groups[0].group].name
            if group=='Key':
                _,_,_,d=geometry[b][0].find_nearest(V(clouds[a][i]))
                contact=min(contact,d)
        print('GRIP',len(hits),'contact triangles',dict(keys),'compression mm',round(depth*1e3,3),
              'rocker gap mm',round(contact*1e3,3),flush=True)
        assert depth<.0016 and contact<.00055,(depth,contact)
        assert set(keys)<=set(['LeftHand','LeftThumb3','LeftLittle3','LeftMiddle3','LeftIndex1'])

def audit(rig):
    probes={k:SkinProbe(v) for k,v in objects.items()}
    tangent=tan(radians(VFOV*.5))
    def project(p):
        depth=np.maximum(p[:,1],.0001)
        return np.stack((.5+.5*p[:,0]/(depth*tangent*FRAME_WIDTH),.5-.5*p[:,2]/(depth*tangent)),axis=1)
    for clip,count in FRAMES.items():
        reach=0.
        wrist=0.
        peak=0.
        reader_bounds=[]
        intrusions=[]
        near=10.
        radius=0.
        scaled_radius=0.
        poses=[sample(clip,i/count) for i in range(count+1)]
        if clip in LOOPS:
            for key in joints:
                assert (poses[0].points[key]-poses[-1].points[key]).length<.00001,(key,clip)
                assert abs(poses[0].rot[key].dot(poses[-1].rot[key]))>.9999,(key,clip)
        for i,p in enumerate(poses):
            reach=max(reach,max(p.reach.values()))
            for s in SIDES:
                f=name(s,'Forearm')
                h=name(s,'Hand')
                u=p.rot[f]@joints[f].axis
                v=p.rot[h]@joints[h].axis
                wrist=max(wrist,u.angle(v)*180/pi)
            if i:
                peak=max(peak,max(2*acos(min(1.,abs(p.rot[k].dot(poses[i-1].rot[k]))))*180/pi for k in joints))
            if clip in pilot_grip.DRIVING: continue
            if i%3 and i!=count: continue
            for k,probe in probes.items():
                if k=='SeatHarness': continue
                pts=probe.position(p)
                positive=pts[pts[:,1]>0]
                screen=project(positive)
                vis=(screen[:,0]>=0)&(screen[:,0]<=1)&(screen[:,1]>=0)&(screen[:,1]<=1)
                if not vis.any(): continue
                near=min(near,positive[vis,1].min())
                radius=max(radius,float(np.linalg.norm(positive[vis],axis=1).max()))
                spread=tan(radians(98/2))/tangent
                projected=positive[vis]*np.array([spread*1.08,1.,spread])*.31
                scaled_radius=max(scaled_radius,float(np.linalg.norm(projected,axis=1).max()))
                in_view=screen[vis]
                if k=='Reader':
                    reader_bounds.append([*in_view.min(axis=0),*in_view.max(axis=0)])
                dist=np.abs(screen-.5)
                center=(dist[:,0]<.035)&(dist[:,1]<.055)
                guide=(dist[:,0]<.15)&(screen[:,1]>=.58)&(screen[:,1]<=1.)
                if center.any() or (clip in ('Build','Place','Lift') and guide.any()):
                    intrusions.append((i,k,int(center.sum()),int(guide.sum())))
        if clip in pilot_grip.DRIVING:
            print('STEERING',clip,'reach',round(reach,3),'wrist',round(wrist,1),'peak',round(peak,1),flush=True)
            assert reach<.985 and wrist<32. and peak<33.,clip
            continue
        if reader_bounds:
            a=np.min(reader_bounds,axis=0)
            b=np.max(reader_bounds,axis=0)
            print(clip,'SCOPE min',a[:2].round(3),'max',b[2:].round(3))
        print('METRIC',clip,'reach',round(reach,3),'wrist',round(wrist,1),
              'peak',round(peak,1),'eye',round(float(near),3),'radius',round(radius,3),'wide_radius',round(scaled_radius,3),'intrusions',intrusions[:4],flush=True)
        assert reach<.985 and wrist<32. and peak<33., clip
        assert near>.16 and radius<.779 and scaled_radius<.341 and not intrusions,(clip,intrusions)
        p=present(rig,clip,.5)
        for k in joints:
            assert (rig.pose.bones[k].head-p.points[k]).length<.00011,(clip,k)
        if clip=='Reach':
            tip=p.transform('RightIndex3',end(1,'Index3'))
            print('PANEL',tuple(tip),flush=True)
            assert (tip-V((.149,.584,-.073))).length<.00002
    for u in (.0,.26,.33,.5):
        mesh_test(objects,probes,sample('Survey',u))
    import cockpit
    control=cockpit.mock()
    cockpit.inspect(control)
    mesh=control.data
    materials=list(mesh.materials)
    bpy.data.objects.remove(control,do_unlink=True)
    bpy.data.meshes.remove(mesh)
    for material in materials:
        bpy.data.materials.remove(material)
    for b in rig.pose.bones:
        b.location=(0,0,0)
        b.rotation_quaternion=(1,0,0,0)
    bpy.context.view_layer.update()
