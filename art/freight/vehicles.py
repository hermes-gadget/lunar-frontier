"""Sample the published exchange vehicle geometry without importing the game."""
from pathlib import Path
import json,struct
import numpy as np
import rig

ASSETS=Path(__file__).resolve().parents[2]/'assets'
TYPES={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}


class Vehicle:
    def __init__(self,rover=False):
        self.rover=rover
        self.path=ASSETS/('rover/kestrel_s6.glb' if rover else 'hauler/tern_h8.glb')
        self.raw=self.path.read_bytes()
        length=struct.unpack_from('<I',self.raw,12)[0]
        self.doc=json.loads(self.raw[20:20+length])
        self.start=28+length
        self.cache={}

    def buffer(self,index):
        a=self.doc['accessors'][index]
        v=self.doc['bufferViews'][a['bufferView']]
        width=3 if a['type']=='VEC3' else 1
        typ=np.dtype(TYPES[a['componentType']])
        offset=self.start+v.get('byteOffset',0)+a.get('byteOffset',0)
        return np.ndarray((a['count'],width),typ,self.raw,offset=offset,
                          strides=(v.get('byteStride',width*typ.itemsize),typ.itemsize))

    def mesh(self,index):
        if index not in self.cache:
            chunks=[]
            for p in self.doc['meshes'][index]['primitives']:
                points=self.buffer(p['attributes']['POSITION'])
                faces=self.buffer(p['indices']).reshape(-1,3)
                chunks.append(points[faces])
            self.cache[index]=np.concatenate(chunks)
        return self.cache[index]

    def pose(self,bay=0,missing=()):
        """Level vehicle, wheels straight. H8 presentation to starboard at end stop."""
        parts={}
        anchors={}
        def add(index,offset,rotation):
            node=self.doc['nodes'][index]
            key=node['name']
            if key.startswith(('Pod_','Manifest_')) and int(key[-2:]) in missing:
                return
            if key.startswith('SampleCase_'):
                return
            assert 'matrix' not in node and 'scale' not in node
            # Only the two unmeshed Kestrel HUD anchors use authored rotations.
            if 'rotation' in node:
                assert 'mesh' not in node and not node.get('children')
            p=np.asarray(node.get('translation',[0,0,0]),dtype='float32')
            orientation=rotation
            if bay:
                suffix=str(bay)
                if key in ('StageA_'+suffix,'StageB_'+suffix):
                    p[0]+=rig.SLIDE*.5
                if key.startswith('Lock_'+suffix):
                    s=1 if key[-1]=='F' else -1
                    orientation=rotation@np.array([[1,0,0],[0,0,-s],[0,s,0]],dtype='float32')
                if key.startswith('Outrigger_'):
                    p[0]=2.779 if key.endswith('R') else -2.779
                if key.startswith('Ram1_'):
                    p[1]=-.578
                if key.startswith('Ram2_'):
                    p[1]=-.912
                if key.startswith('Shoe_'):
                    p[1]=-1.435
            world=offset+rotation@p
            anchors[key]=world
            if 'mesh' in node:
                pts=self.mesh(node['mesh'])
                if not np.array_equal(orientation,identity):
                    pts=pts@orientation.T
                parts[key]=pts+world
            for child in node.get('children',[]):
                add(child,world,orientation)
        identity=np.eye(3,dtype='float32')
        for index in self.doc['scenes'][0]['nodes']:
            add(index,np.array([rig.LANE_X,0,0],dtype='float32'),identity)
        return parts,anchors


def overlap(t,lo,hi):
    """Broad phase using a conservative triangle box against an open cuboid."""
    return ((t.min(axis=1)<hi)&(t.max(axis=1)>lo)).all(axis=1)


class Clearance:
    """Cached triangle bounds for repeated swept-box queries on a vehicle or dock."""
    def __init__(self,geo):
        self.bounds={}
        for key,t in geo.items():
            lo=t.min(axis=1)
            hi=t.max(axis=1)
            self.bounds[key]=(lo.min(axis=0),hi.max(axis=0),lo,hi)

    def query(self,lo,hi,omit=()):
        lo=np.asarray(lo)
        hi=np.asarray(hi)
        hits={}
        for key,(a,b,ta,tb) in self.bounds.items():
            if key in omit or (a>=hi).any() or (b<=lo).any():
                continue
            hit=((ta<hi)&(tb>lo)).all(axis=1)
            if hit.any():
                hits[key]=int(hit.sum())
        return hits

    def clear(self,lo,hi,omit=()):
        hits=self.query(lo,hi,omit)
        assert not hits, (lo,hi,hits)
