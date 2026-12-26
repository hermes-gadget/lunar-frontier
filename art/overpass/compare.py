"""Confirm that export batching preserved every rendered S13 triangle."""
from collections import defaultdict
from hashlib import sha256
import json,struct
import numpy as np


def measure(path,separate):
    blob=path.read_bytes()
    length=struct.unpack_from('<I',blob,12)[0]
    doc=json.loads(blob[20:20+length])
    def view(index):
        item=doc['bufferViews'][index]
        begin=28+length+item.get('byteOffset',0)
        return item,memoryview(blob)[begin:begin+item['byteLength']]
    def values(index):
        field=doc['accessors'][index]
        header,raw=view(field['bufferView'])
        width={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[field['type']]
        code={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[field['componentType']]
        stride=np.dtype(code).itemsize
        return np.ndarray((field['count'],width),code,raw,field.get('byteOffset',0),
                          strides=(header.get('byteStride',width*stride),stride))
    def material(item):
        # A re-export can reorder the image, texture and sampler tables.
        if isinstance(item,dict):
            if 'index' in item:
                texture=doc['textures'][item['index']]
                image=doc['images'][texture['source']]
                item=dict(item)
                item['index']=sha256(view(image['bufferView'])[1]).hexdigest()
                if 'sampler' in texture:
                    item['sampler']=doc['samplers'][texture['sampler']]
            return {k:material(v) for k,v in item.items()}
        return item
    mats={m['name']:material(m) for m in doc['materials']}
    groups=defaultdict(list)
    surfaces=0
    for node in doc['nodes']:
        if 'mesh' not in node:
            continue
        assert not {'rotation','scale','matrix'}.intersection(node)
        key=node['name'] if node['name'] in separate else 'static'
        for primitive in doc['meshes'][node['mesh']]['primitives']:
            surfaces+=1
            idx=values(primitive['indices']).reshape(-1,3)
            data=[values(primitive['attributes'][attr])[idx] for attr in
                  ('POSITION','NORMAL','TEXCOORD_0','TANGENT')]
            data[0]+=node.get('translation',[0,0,0])
            mat=doc['materials'][primitive['material']]['name']
            groups[key,mat].append(np.concatenate(data,axis=2))
    signatures={}
    for key,buffers in groups.items():
        t=np.concatenate(buffers)
        t[t==0]=0.
        # Cyclic vertex shifts leave a triangle's orientation unchanged.
        first=np.lexsort((t[:,:,2],t[:,:,1],t[:,:,0]))[:,0]
        offset=(first[:,None]+np.arange(3))%3
        t=np.ascontiguousarray(t[np.arange(len(t))[:,None],offset])
        triangles=t.reshape(len(t),-1).view('V'+str(t.dtype.itemsize*t.shape[1]*t.shape[2])).reshape(-1)
        triangles.sort()
        signatures[key]=(len(t),sha256(triangles).hexdigest())
    return mats,signatures,surfaces


def match(raw,combined,info):
    separate=set(info['axes'])|set(info['operating_states'])
    before,original,from_count=measure(raw,separate)
    after,batches,to_count=measure(combined,separate)
    assert before==after,'PBR settings or embedded textures changed'
    assert original==batches,[k for k in original if original[k]!=batches.get(k)]
    assert to_count<60
    print('%d to %d surfaces, identical per-material triangle positions, normals, UVs and tangents.'%
          (from_count,to_count))
