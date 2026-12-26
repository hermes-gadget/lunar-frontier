"""Pack the flat S13 glTF export without recalculating corner normals or tangents."""
from collections import defaultdict
import json,struct
import numpy as np


def pack(source,controls):
    blob=source.read_bytes()
    length=struct.unpack_from('<I',blob,12)[0]
    doc=json.loads(blob[20:20+length])
    assert len(doc['scenes'])==len(doc['buffers'])==1
    assert not {'animations','skins','cameras'}.intersection(doc)
    views=doc.pop('bufferViews')
    fields=doc.pop('accessors')
    meshes=doc.pop('meshes')
    nodes=doc.pop('nodes')
    doc.update(bufferViews=[],accessors=[],meshes=[],nodes=[])
    body=bytearray()

    def read(i):
        view=views[i]
        assert 'byteStride' not in view and view['buffer']==0
        start=28+length+view.get('byteOffset',0)
        return memoryview(blob)[start:start+view['byteLength']]

    def write(data,target=None):
        view=dict(buffer=0,byteOffset=len(body),byteLength=len(data))
        if target is not None:
            view['target']=target
        doc['bufferViews'].append(view)
        body.extend(data)
        body.extend(bytes(-len(body)%4))
        return len(doc['bufferViews'])-1

    def save(field):
        doc['accessors'].append(field)
        return len(doc['accessors'])-1

    def surface(mat,parts):
        # All crossing sections share Blender's uncompressed, tightly packed layout.
        attrs={}
        for key in ('POSITION','NORMAL','TEXCOORD_0','TANGENT'):
            arrays=[fields[p['attributes'][key]] for p in parts]
            assert all(a['type']==arrays[0]['type'] and a['componentType']==5126
                       and not a.get('byteOffset') for a in arrays)
            raw=b''.join(read(a['bufferView']) for a in arrays)
            header=dict(type=arrays[0]['type'],componentType=5126,
                        count=sum(a['count'] for a in arrays),bufferView=write(raw,34962))
            if key=='POSITION':
                for name,op in [('min',min),('max',max)]:
                    header[name]=list(map(op,zip(*(a[name] for a in arrays))))
            attrs[key]=save(header)
        offset=0
        groups=[]
        for p in parts:
            ix=fields[p['indices']]
            assert ix['type']=='SCALAR' and not ix.get('byteOffset')
            encoding={5121:'u1',5123:'<u2',5125:'<u4'}[ix['componentType']]
            ids=np.frombuffer(read(ix['bufferView']),encoding,count=ix['count'])
            n=fields[p['attributes']['POSITION']]['count']
            assert ids.max()<n and len(ids)%3==0
            groups.append(ids.astype('<u4')+offset)
            offset+=n
        indices=np.concatenate(groups)
        encoding,component=('<u2',5123) if offset<65536 else ('<u4',5125)
        ix=save(dict(type='SCALAR',componentType=component,count=len(indices),
                     bufferView=write(indices.astype(encoding).tobytes(),34963)))
        return dict(material=mat,indices=ix,attributes=attrs)

    def mesh(node,parts):
        groups=defaultdict(list)
        for p in parts:
            assert set(p)=={'material','attributes','indices'}
            assert set(p['attributes'])=={'POSITION','NORMAL','TEXCOORD_0','TANGENT'}
            groups[p['material']].append(p)
        node['mesh']=len(doc['meshes'])
        doc['meshes'].append(dict(name=node['name']+'_mesh',
                                  primitives=[surface(k,v) for k,v in groups.items()]))
        doc['nodes'].append(node)

    for bitmap in doc['images']:
        bitmap['bufferView']=write(read(bitmap['bufferView']))
    fixed=[]
    for node in nodes:
        assert set(node)<={'name','mesh','translation'}
        if 'mesh' not in node:
            doc['nodes'].append(node)
            continue
        parts=meshes[node['mesh']]['primitives']
        if node['name'] in controls:
            mesh(node,parts)
        else:
            assert 'translation' not in node
            fixed.extend(parts)
    mesh(dict(name='StaticCrossing'),fixed)
    doc['scenes'][0]['nodes']=list(range(len(doc['nodes'])))
    doc['buffers'][0]['byteLength']=len(body)
    header=json.dumps(doc,separators=(',',':')).encode('utf8')
    header+=b' '*(-len(header)%4)
    return (struct.pack('<4sIII4s',b'glTF',2,28+len(header)+len(body),len(header),b'JSON')
            +header+struct.pack('<I4s',len(body),b'BIN\0')+body)
