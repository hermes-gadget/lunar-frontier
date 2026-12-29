"""Check delivered (post-export) indices, wrist and floor contacts independently.
Run python3 -B tests/crew/contact_sweep.py from the project root with NumPy.
"""
from pathlib import Path
import json
import struct
import numpy as np


class Skin:
    def __init__(self, file):
        with Path(file).open('rb') as f:
            f.seek(12)
            size = struct.unpack('<I',f.read(4))[0]
            f.seek(20)
            self.h = json.loads(f.read(size))
            f.seek(28+size)
            self.buf = f.read()
        self.nodes = self.h['nodes']
        self.ids = {v['name']:j for j,v in enumerate(self.nodes)}
        self.parents = {c:k for k,v in enumerate(self.nodes) for c in v.get('children',())}
        skin = self.h['skins'][0]
        self.joints = skin['joints']
        self.bind = self.read(skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
        self.rest = self.pose(None)
        for k,j in enumerate(self.joints):
            assert np.max(np.abs(self.rest[j]@self.bind[k]-np.eye(4))) < .00003

    def read(self,i):
        a = self.h['accessors'][i]
        v = self.h['bufferViews'][a['bufferView']]
        assert not v.get('byteStride')
        dtype = {5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
        n = {'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
        offset = v.get('byteOffset',0)+a.get('byteOffset',0)
        return np.frombuffer(self.buf,dtype,offset=offset,count=n*a['count']).reshape(-1,n)

    def pose(self,clip):
        tracks = {}
        if clip:
            action = next(a for a in self.h['animations'] if a['name']==clip)
            for c in action['channels']:
                key = c['target']
                tracks[key['node'],key['path']] = self.read(action['samplers'][c['sampler']]['output'])
        out = {}
        def global_pose(i):
            if i not in out:
                node = self.nodes[i]
                q = tracks.get((i,'rotation'),np.array([node.get('rotation',[0,0,0,1])]))
                x,y,z,w = q.T
                m = np.zeros((len(x),4,4))
                m[:,0,:3] = np.stack([1-2*y*y-2*z*z,2*x*y-2*z*w,2*x*z+2*y*w],1)
                m[:,1,:3] = np.stack([2*x*y+2*z*w,1-2*x*x-2*z*z,2*y*z-2*x*w],1)
                m[:,2,:3] = np.stack([2*x*z-2*y*w,2*y*z+2*x*w,1-2*x*x-2*y*y],1)
                m[:,:3,3] = tracks.get((i,'translation'),node.get('translation',[0,0,0]))
                m[:,3,3] = 1.
                out[i] = global_pose(self.parents[i])@m if i in self.parents else m
            return out[i]
        for i in self.joints:
            global_pose(i)
        return out

    def surface(self,name):
        node = next(k for k in self.nodes if k.get('name')==name and 'mesh' in k)
        for part in self.h['meshes'][node['mesh']]['primitives']:
            a = part['attributes']
            p,b,w = [self.read(a[key]) for key in ('POSITION','JOINTS_0','WEIGHTS_0')]
            assert np.max(self.read(part['indices'])) < len(p)
            assert b.max() < len(self.bind)
            assert np.isfinite(p).all() and np.min(w)>=0 and np.max(abs(w.sum(1)-1))<.0001
            yield p,b,w


def hands(body):
    donor = Skin('assets/crew/deck_hands.glb')
    assert [body.nodes[j]['name'] for j in body.joints]==[donor.nodes[j]['name'] for j in donor.joints]
    assert np.allclose(body.bind,donor.bind)
    p,j,w = next(donor.surface('DeckHands'))
    indices = donor.h['meshes'][0]['primitives'][0]['indices']
    tri = donor.read(indices).reshape(-1,3)
    assert len(tri)<21000
    # Collapse UV splits while checking the rest topology. A split must
    # have identical weights or crossed knuckles will open a visible seam.
    points,first,ids = np.unique(p,axis=0,return_index=True,return_inverse=True)
    ids = ids.reshape(-1)
    assert np.array_equal(j,j[first][ids]) and np.array_equal(w,w[first][ids])
    j,w = j[first],w[first]
    tri = ids[tri]
    a,b = np.unique(np.sort(np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[0,2]]]),axis=1),axis=0).T
    length = np.linalg.norm(points[a]-points[b],axis=1)
    assert length.min()>0.
    p = np.column_stack([points,np.ones(len(points))])
    echo = Skin('assets/hands/echo.glb')
    used = np.unique(j[w>0])
    assert len(used)==34 and len(echo.joints)==47
    mapping = {}
    for k in used:
        name = donor.nodes[donor.joints[k]]['name']
        mapping[k] = echo.ids[name]
        assert np.allclose(echo.rest[mapping[k]]@donor.bind[k],np.eye(4),atol=.00003)
    print(len(mapping),'weighted deck joints matched on',len(echo.joints),'Echo joints')
    for action,limit in [('Walk',.001),('OperateInez',.003),('Inspect',.014)]:
        pose = body.pose(action)
        mat = np.stack([pose[k]@body.bind[i] for i,k in enumerate(body.joints)],1)
        ratios = []
        for frame in mat[::10]:
            skin = np.einsum('vj,vjkl,vl->vk',w,frame[j,:3,:],p)
            ratios.append(np.linalg.norm(skin[a]-skin[b],axis=1)/length)
        severe = np.max(np.mean(abs(np.asarray(ratios)-1)>.35,axis=1))
        print(action,'sampled peak strain count %.4f%%, max %.3fx'%(severe*100,np.max(ratios)))
        assert severe<limit and np.max(ratios)<2.


def check():
    body = Skin('assets/crew/traverse.glb')
    hands(body)
    pose = body.pose('Inspect')
    index = pose[body.ids['RightIndex3']] @ [0,.021,0,1]
    forearm = body.ids['LeftForearm']
    tip = np.linalg.inv(pose[forearm]@np.linalg.inv(body.rest[forearm]))@index[...,None]
    gap = np.linalg.norm(tip[:,:3,0]-[-.424,1.035,.004],axis=1)
    assert .003<gap.min()<.012 and gap.max()<.035
    print('Inspect pad to dial, mm',np.round(np.percentile(gap*1000,[0,50,100]),1))
    for mesh,clip,duration in [('DeckShoes','Walk',19),('Overshoes','Lope',11)]:
        pose = body.pose(clip)
        feet = np.stack([pose[j]@body.bind[k] for k,j in enumerate(body.joints)],1)
        for side in [-1,1]:
            height = np.full(len(feet),np.inf)
            for p,b,w in body.surface(mesh):
                keep = (p[:,0]*side>0)&(p[:,1]<.035)
                if not keep.any():continue
                pts = np.column_stack([p[keep],np.ones(keep.sum())])
                for i,frame in enumerate(feet):
                    y = np.einsum('vkd,vd,vk->v',frame[b[keep],1,:],pts,w[keep])
                    height[i] = min(height[i],y.min())
            loaded = np.roll(height[:-1],0 if side==1 else -(len(feet)//2))[:duration+1]
            print(mesh,side,'support mm',np.round([loaded.min()*1000,loaded.max()*1000],1),'flight mm',round(height.max()*1000,1))
            assert height.min()>-.012 and loaded.max()<.012 and abs(height[0]-height[-1])<.0001


if __name__=='__main__':
    check()
