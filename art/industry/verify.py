"""Read the actual exported buffers and check physical interfaces in Godot space."""
from pathlib import Path
from argparse import ArgumentParser
import sys,json,struct,tempfile
import numpy as np

HERE=Path(__file__).resolve().parent
TEMP=Path(tempfile.gettempdir())/'lf-art'/'industry'
OUTPUT=HERE.parents[1]/'assets'/'industry'
FORMATS={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}
WIDTH={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}


def read(model,folder=OUTPUT):
    file=folder/(model+'.glb')
    raw=file.read_bytes()
    magic,version,size,length,fmt=struct.unpack_from('<4sIII4s',raw)
    assert magic==b'glTF' and version==2 and size==len(raw) and fmt==b'JSON'
    glb=json.loads(raw[20:20+length])
    m=json.loads(file.with_suffix('.json').read_text())
    blen,tag=struct.unpack_from('<I4s',raw,20+length)
    assert tag==b'BIN\0' and blen+length+28==size
    payload=memoryview(raw)[length+28:]
    def view(i):
        v=glb['bufferViews'][i]
        start=v.get('byteOffset',0)
        return v,payload[start:start+v['byteLength']]
    def data(i):
        a=glb['accessors'][i]
        v,b=view(a['bufferView'])
        dtype=np.dtype(FORMATS[a['componentType']])
        count=WIDTH[a['type']]
        return np.ndarray((a['count'],count),dtype=dtype,buffer=b,offset=a.get('byteOffset',0),
                          strides=(v.get('byteStride',dtype.itemsize*count),dtype.itemsize))
    for image in glb.get('images',[]):
        v,b=view(image['bufferView'])
        assert b[:8]==b'\x89PNG\r\n\x1a\n'
        assert struct.unpack_from('>II',b,16)==(1024,1024)
    distant=model.endswith('_far')
    if distant:
        assert len(glb['materials'])==1
    else:
        assert all('baseColorFactor' in mat['pbrMetallicRoughness'] for mat in glb['materials'])
    geo={}
    pivots={}
    collapsed=0
    for node in glb['nodes']:
        assert not {'matrix','rotation','scale','children'}.intersection(node)
        name=node['name']
        pos=np.asarray(node.get('translation',[0,0,0]),dtype='float64')
        pivots[name]=pos
        assert np.allclose(m['mesh']['nodes'][name],pos,atol=1e-5)
        if 'mesh' not in node:
            continue
        chunks=[]
        for p in glb['meshes'][node['mesh']]['primitives']:
            idx=data(p['indices']).reshape(-1,3)
            attr=p['attributes']
            assert {'POSITION','NORMAL','TEXCOORD_0','TANGENT'}.issubset(attr.keys())
            assert not distant or 'COLOR_0' in attr
            for a in attr.values():
                assert np.isfinite(data(a)).all(),(model,name)
            pts=data(attr['POSITION'])[idx]+pos
            a,b,c=pts.transpose(1,0,2)
            area=np.linalg.norm(np.cross(b-a,c-a),axis=1)
            assert np.min(area)>1e-11,(model,name,'triangle area',np.min(area))
            v0,v1,v2=data(attr['TEXCOORD_0'])[idx].transpose(1,0,2)
            u,v=v1-v0,v2-v0
            collapsed+=np.count_nonzero(np.abs(u[:,0]*v[:,1]-u[:,1]*v[:,0])<1e-12)
            chunks.append(pts)
        geo[name]=np.concatenate(chunks)
    assert not collapsed,(model,'collapsed UVs',collapsed)
    assert sum(map(len,geo.values()))==m['mesh']['triangles']
    return geo,pivots


def dimensions(geo):
    pts=np.concatenate(list(geo.values())).reshape(-1,3)
    return pts.min(axis=0),pts.max(axis=0)


def track_window(name,t):
    # Test a conservative open box around the full swept profile of a loaded
    # vehicle. Triangle AABBs give a stronger check than isolated vertex samples.
    low=t.min(axis=1)
    high=t.max(axis=1)
    blocked=((low[:,1]<2.49999)&(high[:,1]>1.05001)&(low[:,2]<.64999)&(high[:,2]>-.64999))
    assert not blocked.any(),(name,int(blocked.sum()),t[blocked][0])


def validate(model,folder):
    geo,piv=read(model,folder)
    lo,hi=dimensions(geo)
    count=sum(map(len,geo.values()))
    print(model,count,'triangles',np.round(lo,4),np.round(hi,4))
    if model in ('digger','press'):
        length=2.5 if model=='digger' else 2.0
        assert max(abs(lo[2]),abs(hi[2]))<=length+1e-5,(model,'footprint')
        assert np.isclose(lo[0],-2.5) and np.isclose(hi[0],2.5)
        assert np.allclose(piv['RailLeft'],[-2.5,1.05,0])
        assert np.allclose(piv['RailRight'],[2.5,1.05,0])
        for name,tris in geo.items():
            track_window(name,tris)
        if model=='digger':
            rotor=(geo['CutterWheel']-piv['CutterWheel']).reshape(-1,3)
            angles=np.arange(0,360,.5)*np.pi/180
            tips=rotor[np.linalg.norm(rotor[:,:2],axis=1)>.87]
            values=[np.min(np.sin(a)*tips[:,0]+np.cos(a)*tips[:,1])+piv['CutterWheel'][1] for a in angles]
            print('Cutter grade range',np.round([min(values),max(values)],4))
            assert -.132<min(values)<max(values)<0
            assert -.145<geo['Auger'][:,:,1].min()<0
        else:
            die=geo['PressBlank'][:,:,1].max()
            clearance=geo['Platen'][:,:,1].min()-.479-die
            print('Peak travel clearance',round(clearance,4))
            assert .001<clearance<.021
    elif model in ('rail','rail_far'):
        assert np.isclose(hi[1],1.05) and np.isclose(lo[1],0)
        assert np.allclose(piv['RailSupport'],(0,.746,0))
        assert np.allclose(piv['RailStart'],(0,1.05,1)) and np.allclose(piv['RailEnd'],(0,1.05,-1))
    elif model in ('sled','sled_far'):
        assert np.allclose(piv['LoadPad'],(0,1.35,0))
        assert max(abs(lo[0]),abs(hi[0]))<.649
        assert 1.02<lo[1]<=1.051
    elif model.startswith(('ore','cassette','ice')):
        assert np.isclose(lo[1],0)
        assert max(abs(lo[0]),abs(hi[0]))<=.371
        assert max(abs(lo[2]),abs(hi[2]))<=.533
        assert .78<hi[1]<=1.025
    if model.endswith('_far'):
        assert count<1000


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--asset',nargs='+')
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else sys.argv[1:])
    folder=TEMP if args.study else OUTPUT
    models=args.asset or [file.stem for file in sorted(folder.glob('*.glb'))]
    if not models:
        p.error('No matching exports')
    for model in models:
        validate(model,folder)
