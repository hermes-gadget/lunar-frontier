"""Sample the published Traverse skin, independently of Blender and the game."""
import json,struct
import numpy as np


class Traverse:
    def __init__(self,path):
        self.blob=path.read_bytes()
        n=struct.unpack_from('<I',self.blob,12)[0]
        self.doc=json.loads(self.blob[20:20+n])
        self.offset=28+n

    def accessor(self,index):
        a=self.doc['accessors'][index]
        v=self.doc['bufferViews'][a['bufferView']]
        t={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
        k={'VEC3':3,'VEC4':4,'SCALAR':1,'MAT4':16}[a['type']]
        stride=np.dtype(t).itemsize
        offset=self.offset+a.get('byteOffset',0)+v.get('byteOffset',0)
        data=np.ndarray((a['count'],k),t,self.blob,offset,
                        strides=(v.get('byteStride',k*stride),stride))
        return data/np.iinfo(data.dtype).max if a.get('normalized') else data

    def pose(self,name,phase):
        """Evaluate one authored keyframe. The clip uses one common frame rate."""
        nodes=[dict(o) for o in self.doc['nodes']]
        clip=next(j for j in self.doc['animations'] if j['name']==name)
        assert len({s['input'] for s in clip['samplers']})==1
        for channel in clip['channels']:
            target=channel['target']
            values=self.accessor(clip['samplers'][channel['sampler']]['output'])
            nodes[target['node']][target['path']]=values[round((len(values)-1)*phase)]
        transforms={}
        def walk(index,parent):
            node=nodes[index]
            assert 'matrix' not in node
            m=np.eye(4)
            x,y,z,w=node.get('rotation',[0.,0.,0.,1.])
            m[:3,:3]=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],
                               [2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],
                               [2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])*node.get('scale',[1,1,1])
            m[:3,3]=node.get('translation',[0.,0.,0.])
            transforms[index]=parent@m
            for child in node.get('children',[]):
                walk(child,transforms[index])
        for key in self.doc['scenes'][0]['nodes']:
            walk(key,np.eye(4))
        skin=self.doc['skins'][0]
        bind=self.accessor(skin['inverseBindMatrices']).reshape((-1,4,4)).transpose(0,2,1)
        return np.array([transforms[j] for j in skin['joints']])@bind

    def vertices(self,mesh,pose):
        node=next(nd for nd in self.doc['nodes'] if nd['name']==mesh)
        points=[]
        for primitive in self.doc['meshes'][node['mesh']]['primitives']:
            a=primitive['attributes']
            x=self.accessor(a['POSITION'])
            v=np.concatenate((x,np.ones((len(x),1))),axis=1)
            tr=np.einsum('nk,nkij->nij',self.accessor(a['WEIGHTS_0']),pose[self.accessor(a['JOINTS_0'])])
            points.append(np.einsum('nij,nj->ni',tr,v)[:,:3])
        return np.concatenate(points)


def seated(path,geo,nodes):
    """Compare the leg envelope and leaned torso to the actual openings."""
    rig=Traverse(path)
    thigh=back=0.
    glove=2.
    for phase in np.linspace(0.,1.,13,endpoint=False):
        pose=rig.pose('Seated',phase)
        for layer in ('Coveralls','InezStation','NoorStation','SamStation'):
            x,y,z=rig.vertices(layer,pose).T
            legs=y[(z<-.34)&(y<.815)]
            if len(legs):
                thigh=max(thigh,legs.max())
            torso=(abs(x)<.252)&(y>.453)&(y<1.076)
            back=max(back,(z[torso]-.141*(y[torso]-.725)).max())
        hands=rig.vertices('InnerGloves',pose)
        glove=min(glove,hands[hands[:,2]<-.396,1].min())
    assert thigh<.655
    assert .918<glove<=.937
    for role in ('Sight','Relay'):
        x,y,z=nodes['Seat'+role]
        floor=nodes['Approach'+role][1]
        # Local forward is world +Z at both desks. The padded back leans 0.141 m per metre.
        pts=geo['RangeSeats'].reshape(-1,3)
        behind=(abs(pts[:,0]-x)<.252)&(pts[:,1]>floor+.52)&(pts[:,1]<floor+1.06)&(pts[:,2]<z-.129)
        limit=(z-pts[behind,2]-.141*(pts[behind,1]-floor-.725)).min()
        assert limit>back,(role,back,limit)
        key_y=nodes['Work'+role][1]-floor
        assert -.002<glove-key_y<.018
    print('Traverse at both desks, 13 phases. Thigh %.4f m, back margin %.4f m, key gap %.4f m'%
          (thigh,limit-back,glove-key_y))
