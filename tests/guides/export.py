"""Verify the disconnected profiles and both physical chevron faces."""
from pathlib import Path
from hashlib import sha256
import json
import struct
import sys

ROOT=Path(__file__).resolve().parents[2]
SRC=Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'assets/guides'
DATA=json.loads((SRC/'road.json').read_text())


def xyz(header,buffer,index):
    accessor=header['accessors'][index]
    view=header['bufferViews'][accessor['bufferView']]
    base=view.get('byteOffset',0)+accessor.get('byteOffset',0)
    assert accessor['componentType']==5126 and accessor['type']=='VEC3'
    for i in range(accessor['count']):
        yield struct.unpack_from('<3f',buffer,base+i*view.get('byteStride',12))


def direction(face):
    assert min(p[0] for p in face)<-.13 and max(p[0] for p in face)>.15
    tip=[y for x,y,z in face if x>.15]
    tail=[y for x,y,z in face if x<-.13]
    assert min(tail)<.93<1.06<min(tip)<max(tip)<1.14<1.26<max(tail)
    assert max(tip)-min(tip)>.059


def check():
    data=(SRC/'road.glb').read_bytes()
    assert len(data)==DATA['bytes']<2*1024**2
    assert sha256(data).hexdigest()==DATA['sha256']
    magic,version,size,n,tag=struct.unpack_from('<4sIII4s',data)
    assert (magic,version,size,tag)==(b'glTF',2,len(data),b'JSON')
    h=json.loads(data[20:20+n])
    binary=memoryview(data)[28+n:]
    assert not h.get('animations') and not h.get('textures')
    assert not h.get('images') and not h['buffers'][0].get('uri')
    assert len(h['nodes'])==len(h['meshes'])==3
    assert set(h['scenes'][0]['nodes'])=={0,1,2}
    assert {m['name'] for m in h['materials']}=={'GuideBody','GuideReturn'}
    counts={}
    for node in h['nodes']:
        assert not set(node).intersection({'matrix','translation','scale','rotation','children'})
        name=node['name']
        mesh=h['meshes'][node['mesh']]
        assert mesh['name']==name and len(mesh['primitives'])==2
        triangles=0
        bounds=[]
        seen=[]
        for prim in mesh['primitives']:
            attr=prim['attributes']
            assert {'TEXCOORD_0','NORMAL','TANGENT','POSITION'}<=set(attr)
            points=list(xyz(h,binary,attr['POSITION']))
            bounds.extend(points)
            triangles+=h['accessors'][prim['indices']]['count']//3
            material=h['materials'][prim['material']]
            assert not any(material.get('emissiveFactor',[]))
            seen.append(material['name'])
            if material['name']=='GuideBody':
                assert 'COLOR_0' in attr
                assert h['accessors'][attr['COLOR_0']]['count']==len(points)
                continue
            normals=list(xyz(h,binary,attr['NORMAL']))
            for sign in (-1,1):
                face=[p for p,n in zip(points,normals) if n[2]*sign>.997 and p[2]*sign>.079]
                direction(face)
        assert set(seen)=={'GuideBody','GuideReturn'}
        assert all(abs(x)<=.22001 and abs(z)<=.16001 and -.19001<=y<=1.4601 for x,y,z in bounds)
        assert min(p[1] for p in bounds)<-.09 and max(p[1] for p in bounds)>1.45
        assert triangles==DATA['profiles'][name]['triangles']
        counts[name]=triangles
    assert counts['StakeHorizon']<100<counts['StakeField']<900<counts['StakeNear']<7500
    source=SRC/'road.blend' if len(sys.argv)>1 else ROOT/'art/guides/road.blend'
    assert source.stat().st_size==DATA['source_bytes']<3*1024**2
    print('Passive road profiles',counts)
    print('Two-sided inward optic, grounded toe, vertex pigment, no powered material.')


if __name__=='__main__':
    check()
