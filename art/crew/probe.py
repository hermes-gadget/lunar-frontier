"""Performance inspection. Report IK reach, continuity and planted foot drift."""
from kinematics import *
import bpy

def preliminary(rig):
    for action,frames in CLIPS.items():
        poses=[sample(action,i/frames) for i in range(frames+1)]
        reach=max(max(p.reach.values()) for p in poses)
        step,joint,frame=max((2*acos(min(1.,abs(p.rot[k].dot(q.rot[k])))),k,i)
           for i,(p,q) in enumerate(zip(poses,poses[1:])) for k in joints)
        limits={k:round(max(p.reach[k] for p in poses),3) for k in poses[0].reach}
        print('TEST',action,limits,'rotation',round(step*180/pi,1),joint,frame,flush=True)
        for k in joints:
            assert (poses[0].points[k]-poses[-1].points[k]).length<1.e-4
            assert abs(poses[0].rot[k].dot(poses[-1].rot[k]))>.9999
        pose=present(rig,action,.135)
        for k in joints:
            assert (rig.pose.bones[k].head-pose.points[k]).length<.0001,k
        if action=='Seated':
            print('FINGER',pose.points['RightIndex3'],pose.transform('RightIndex3',end(1,'Index3')),flush=True)
    for b in rig.pose.bones:
        b.location=(0,0,0)
        b.rotation_quaternion=(1,0,0,0)
    bpy.context.view_layer.update()

class SkinProbe:
    """Skin the authored points, independent of Blender's graph and GPU."""
    def __init__(self,ob):
        import numpy as np
        self.np=np
        weights={}
        self.xyz=np.empty((len(ob.data.vertices),3),dtype='f')
        ob.data.vertices.foreach_get('co',self.xyz.ravel())
        for v in ob.data.vertices:
            assert 0<len(v.groups)<=4 and abs(sum(g.weight for g in v.groups)-1.)<.0001
            for binding in v.groups:
                assert 0.<binding.weight<=1.
                j=ob.vertex_groups[binding.group].name
                offset=joints[j].head
                rel=v.co-offset
                weights.setdefault(j,[]).append((v.index,tuple(rel),binding.weight))
        self.groups={}
        for j,points in weights.items():
            ids,p,g=zip(*points)
            self.groups[j]=(np.array(ids),np.array(p,dtype='f'),np.array(g,dtype='f')[:,None])

    def position(self,pose):
        np=self.np
        buf=np.zeros_like(self.xyz)
        for k,(idx,d,w) in self.groups.items():
            m=np.array(pose.rot[k].to_matrix(),dtype='f')
            buf[idx]+=w*(np.einsum('kj,ij->ik',m,d)+np.array(pose.points[k],dtype='f'))
        return buf

def metric(rig,objects):
    import numpy as np
    probes={k:SkinProbe(v) for k,v in objects.items()}
    for k in ('Walk','Lope'):
        frames=CLIPS[k]
        offsets=[]
        drift=[]
        airborne=[]
        boot=probes['DeckShoes' if k=='Walk' else 'Overshoes']
        sides={s:np.sign(boot.xyz[:,0])==s for s in SIDES}
        previous={}
        for i in range(2*frames+1):
            t=i/(frames*2)
            pose=sample(k,t)
            boots=boot.position(pose)
            boots[:,1]+=t*WALKS[k][0]*frames/RATE
            for s in SIDES:
                foot=boots[sides[s]]
                if pose.contact[s]:
                    offsets.append(foot[:,2].min())
                    if s in previous:
                        prev=previous[s]
                        mask=(foot[:,2]<.0021)&(prev[:,2]<.0021)
                        if mask.any():
                            drift.append(np.linalg.norm(foot[mask,:2]-prev[mask,:2],axis=1).max())
                    previous[s]=foot
                else:
                    airborne.append(foot[:,2].min())
                    previous.pop(s,None)
        assert min(offsets)>-.001 and max(offsets)<.0025,(k,min(offsets),max(offsets))
        assert max(drift)<.0025,(k,max(drift))
        print('CONTACT',k,'ground mm',round(min(offsets)*1000,3),round(max(offsets)*1000,3),
          'peak drift mm per half-frame',round(max(drift)*1000,3),'airborne',round(max(airborne),3),flush=True)
    peak=(-99.,'')
    seated_legs=probes['Coveralls']
    lowest=9.
    legmax=0.
    gauge_minimum=1.
    for k,n in CLIPS.items():
        wrist=(0.,-1)
        elbow=(0.,-1)
        finger=(99.,99.,-1)
        for i in range(0,n+1,2):
            pose=sample(k,i/n)
            for s in SIDES:
                a=pose.rot[name(s,'Arm')]@joints[name(s,'Arm')].axis
                b=pose.rot[name(s,'Forearm')]@joints[name(s,'Forearm')].axis
                c=pose.rot[name(s,'Hand')]@joints[name(s,'Hand')].axis
                wrist=max(wrist,(b.angle(c)*180/pi,i))
                elbow=max(elbow,(a.angle(b)*180/pi,i))
            if k=='Inspect':
                w=head(-1,'Hand')
                axis=(head(-1,'Forearm')-w).normalized()
                arm_out=V((-.998,0,.039))
                normal=(arm_out-axis*arm_out.dot(axis)).normalized()
                dial=pose.transform('LeftForearm',w.lerp(head(-1,'Forearm'),.532)+normal*.102)
                tip=pose.transform('RightIndex3',end(1,'Index3'))
                finger=min(finger,((tip-dial).length*1000,(tip-dial).dot(pose.rot['LeftForearm']@normal)*1000,i))
                glove=probes['Gauntlets']
                points=glove.position(pose)[glove.xyz[:,0]>0]
                a=pose.rot['LeftForearm']@axis
                norm=pose.rot['LeftForearm']@normal
                across=a.cross(norm)
                d=points-np.array(dial)
                active=(np.abs(d@np.array(a))<.055)&(np.abs(d@np.array(across))<.034)
                if active.any():
                    dots=d[active]@np.array(norm)
                    if dots.min()<gauge_minimum:
                        min_at=glove.xyz[glove.xyz[:,0]>0][active][dots.argmin()]
                        gauge_minimum=dots.min()
                        tip_hit=(i,min_at)
            if k=='Seated':
                pants=seated_legs.position(pose)[(seated_legs.xyz[:,2]<1.032)&(np.abs(seated_legs.xyz[:,0])<.267)]
                where=(np.abs(pants[:,0])<.215)&(np.abs(pants[:,1])<.215)
                if pants[where,2].min()<lowest:
                    lowest=pants[where,2].min()
                    low_at=pants[where][pants[where,2].argmin()]
                legmax=max(legmax,pants[pants[:,1]>.34,2].max())
                hand=probes['InnerGloves'].position(pose)
                press=hand[(hand[:,1]>.435)&(np.abs(hand[:,0])<.29)]
                hand_low=hand[(hand[:,1]>.34),2].min()
                finger=min(finger,(press[:,2].min(),hand_low,i))
            peak=max(peak,(float(probes['Helmet'].position(pose)[:,2].max()),k))
        assert wrist[0]<57. and elbow[0]<126.,(k,wrist,elbow)
        if k=='Seated': assert abs(finger[0]-.921)<.0035,finger
        print('JOINTS',k,'wrist',round(wrist[0],1),wrist[1],'elbow',round(elbow[0],1),elbow[1],
            'finger',finger if k in ('Seated','Inspect') else '',flush=True)
    assert .448<lowest<.474 and legmax<.797,(lowest,legmax)
    assert -.0005<gauge_minimum<.006,(gauge_minimum,tip_hit)
    assert peak[0]*1.033<1.95,peak
    print('SEAT',lowest,low_at,legmax,'GAUGE',gauge_minimum,tip_hit,'CEILING',peak,flush=True)
