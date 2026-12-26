"""Read production GLBs directly and check the actual sockets, rollers and optical marks."""
from pathlib import Path
import hashlib
import json
import struct
import sys
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
SOURCE=Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'assets/coupler'
SHIPS=ROOT/'assets/tanker'
EPS=2.e-5


def near(a,b):
    assert np.allclose(a,b,atol=EPS,rtol=0.),(a,b)


class Package:
    def __init__(self,folder,key):
        raw=(folder/(key+'.glb')).read_bytes()
        self.header=json.loads((folder/(key+'.json')).read_text())
        assert len(raw)==self.header['bytes']
        assert hashlib.sha256(raw).hexdigest()==self.header['sha256']
        magic,version,total,n,tag=struct.unpack_from('<4sIII4s',raw,0)
        assert (magic,version,total,tag)==(b'glTF',2,len(raw),b'JSON')
        self.gl=json.loads(raw[20:20+n])
        assert raw[24+n:28+n]==b'BIN\0'
        self.data=memoryview(raw)[28+n:]
        assert not self.gl.get('animations') and not self.gl.get('cameras')
        assert not self.gl['buffers'][0].get('uri')
        assert all('bufferView' in im and not im.get('uri') for im in self.gl['images'])
        self.names={node['name']:node for node in self.gl['nodes']}
        self.nodes={node['name']:node for node in self.header['nodes']}
        assert set(self.nodes)==set(self.names)
        self.meshes={k:self.gl['meshes'][v['mesh']] for k,v in self.names.items()}

    def accessor(self,index,k):
        a=self.gl['accessors'][index]
        assert a['componentType']==5126 and a['type']=='VEC'+str(k)
        v=self.gl['bufferViews'][a['bufferView']]
        start=v.get('byteOffset',0)+a.get('byteOffset',0)
        result=np.ndarray((a['count'],k), '<f4', self.data, offset=start, strides=(v.get('byteStride',k*4),4))
        assert np.isfinite(result).all()
        return result

    def local(self,key,surface=None):
        pts=[]
        for prim in self.meshes[key]['primitives']:
            material=self.gl['materials'][prim['material']]['name']
            if surface and material!=surface:
                continue
            pts.append(self.accessor(prim['attributes']['POSITION'],3))
        return np.concatenate(pts).astype(np.float64)

    def world(self,key):
        return self.local(key)+self.nodes[key]['pivot_m']


def package(link):
    desc=link.header
    assert desc['bytes']<15*1024**2
    source=SOURCE/'port.blend' if len(sys.argv)>1 else ROOT/desc['source']
    assert source.stat().st_size==desc['source_bytes']<15*1024**2
    assert {'port','port_lathe_n','port_lathe_orm'}<=set(desc['maps'])
    assert sorted(sum(desc['mounts'].values(),[]))==sorted(link.nodes)
    assert len(desc['nodes'])==len(link.meshes)==16
    assert len(desc['lights_m'])==2
    counts=0
    total=0
    pts=[]
    for key,mesh in link.meshes.items():
        node=link.names[key]
        assert not node.get('children') and not node.get('matrix')
        near(node.get('translation',(0,0,0)),link.nodes[key]['pivot_m'])
        near(node.get('rotation',(0,0,0,1)),(0,0,0,1))
        near(node.get('scale',(1,1,1)),(1,1,1))
        for p in mesh['primitives']:
            attrs=p['attributes']
            assert {'TANGENT','POSITION','NORMAL','TEXCOORD_0'}<=set(attrs)
            length=len(link.accessor(attrs['POSITION'],3))
            for a,k in [('TANGENT',4),('NORMAL',3),('TEXCOORD_0',2)]:
                assert len(link.accessor(attrs[a],k))==length
            total+=link.gl['accessors'][p['indices']]['count']//3
            counts+=1
        # The closed collars share only the datum. None of the new stationary
        # pieces may protrude through the face at the start of the stroke.
        cloud=link.world(key)
        pts.append(cloud)
        is_incoming=key in desc['mounts']['CaptureRing']
        assert np.min(cloud[:,1]*(-1 if is_incoming else 1))>0.,key
        assert np.max(np.linalg.norm(cloud[:,[0,2]],axis=1))<.805
    pts=np.concatenate(pts)
    near(pts.min(axis=0),desc['min_xyz_m'])
    near(pts.max(axis=0),desc['max_xyz_m'])
    assert total==desc['triangles']<100000 and counts==desc['surfaces']<125
    for m in link.gl['materials']:
        pbr=m['pbrMetallicRoughness']
        if 'baseColorTexture' in pbr:
            assert 'baseColorFactor' in pbr
        if m['name']=='LF_Field_stencil':
            assert m['alphaMode']=='MASK'
        if m['name']=='LF_Port_satin':
            assert 'normalTexture' in m and 'metallicRoughnessTexture' in pbr
    print('Port 01.',len(link.nodes),'assemblies',total,'triangles',counts,'surfaces',desc['bytes'],'bytes')


def collars(link):
    fixed=Package(SHIPS,'halcyon')
    flying=Package(SHIPS,'tanker')
    near(fixed.nodes['DockRing']['pivot_m'],(0,0,0))
    near(np.array(flying.nodes['CaptureRing']['pivot_m'])+flying.nodes['CaptureRing']['drive']['travel_m'],
         (0,14.6,0))
    for sign,name in ((-1,'Hydrogen'),(1,'Oxygen')):
        d=link.header['ports'][name]
        datum=np.array(d['datum_m'])
        near(datum,(sign*.373,0,0))
        assert d['capacity_units']==24
        planes=[]
        for craft,key,s in [(fixed,'DockRing',1),(flying,'CaptureRing',-1)]:
            p=craft.local(key)-datum
            radii=np.linalg.norm(p[:,[0,2]],axis=1)
            rim=p[(np.abs(radii-.146)<EPS)&(np.abs(p[:,1]-.041*s)<EPS)]
            assert len(rim)>=24
            near(rim[:,1].mean(),s*.041)
            planes.append(rim[:,1].mean())
        near(planes[0]-planes[1],link.header['gap_m'])
        # Verify the real cylinder overlap through the stroke. Check the
        # polished sleeve clearance in both extension and final lock.
        angles=[]
        intervals=[]
        shapes=[]
        for index in (1,2,3):
            key=name+'Stage'+str(index)
            drive=link.nodes[key]['drive']
            near(link.nodes[key]['pivot_m'],datum)
            stroke=np.array(drive['travel_m'])
            near(stroke,(0.,-.082*index/3.,0.))
            cloud=link.local(key)
            near(cloud[:,1].min(),.041)
            near(cloud[:,1].max(),.077)
            radii=np.linalg.norm(cloud[:,[0,2]],axis=1)
            shapes.append((radii.min(),radii.max()))
            closed=cloud+stroke
            intervals.append((closed[:,1].min(),closed[:,1].max()))
            angles.append(drive.get('end_deg',0.))
        near(angles,[0.,43*sign,0.])
        for i in range(2):
            assert shapes[i][0]>shapes[i+1][1]
            assert intervals[i+1][1]-intervals[i][0]>.0086
        near(intervals[2][0],planes[1])
        # The two keyed marks must converge on the same radial bearing as
        # the fixed triangles, regardless of the direction of their turn.
        pts=link.local(name+'Stage2','LF_Field_orange')
        p=pts.mean(axis=0)[[0,2]]
        p/=np.linalg.norm(p)
        a=np.deg2rad(sign*43.)
        rotation=np.array([[np.cos(a),np.sin(a)],[-np.sin(a),np.cos(a)]])
        desired=np.array(link.header['cameras']['ports']['position_m'])-datum
        desired=desired[[0,2]]/np.linalg.norm(desired[[0,2]])
        assert np.dot(rotation@p,desired)>.99996
        # Decimal wheel faces are on ten different radial bearings.
        for suffix in ('Tens','Ones'):
            wheel=name+suffix
            ink=link.local(wheel,'LF_Field_stencil')
            assert len(ink)==40
            angle=np.arctan2(ink[:,1],ink[:,2])
            population=np.bincount((np.round(5*angle/np.pi).astype(int))%10,minlength=10)
            near(population,4)
            r=np.linalg.norm(ink[:,[1,2]],axis=1)
            assert r.max()<.034
        bar=link.local(name+'Scale')
        near([bar[:,0].min(),bar[:,0].max()],[0.,.108])
    print('Twin 82 mm strokes. All register faces, overlap, rotational index and seat contacts pass.')


def cameras(link):
    lenses=link.header['cameras']
    assert set(lenses)=={'approach','ports','oxygen','hydrogen'}
    for key,meta in lenses.items():
        eye=np.array(meta['position_m'])
        d=np.array(meta['aim_m'])-eye
        d/=np.linalg.norm(d)
        up=np.array(meta['up'])
        assert abs(np.dot(up,d))<.04
        assert 0.<meta['near_m']<=.005
        if key=='approach':
            near(d,(0.,-1.,0.))
        else:
            near(eye,lenses['ports']['position_m'])
    print('No baked cameras. Four optical cuts verified.')


if __name__=='__main__':
    link=Package(SOURCE,'coupler')
    package(link)
    collars(link)
    cameras(link)
