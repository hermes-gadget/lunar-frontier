"""Independent checks on the exported GLBs, contact positions and motion bounds."""
from pathlib import Path
from hashlib import sha256
import json,struct
import numpy as np
from sites import SITES

HERE=Path(__file__).resolve().parent
ASSETS=HERE.parents[1]/'assets/relics'
EPS=.00006

def same(a,b):
    assert np.allclose(a,b,rtol=0.,atol=EPS),(a,b)

def model(desc,far=False):
    data=(ASSETS/Path(desc['asset']).name).read_bytes()
    assert len(data)==desc['bytes']<50*1024**2 and sha256(data).hexdigest()==desc['sha256']
    header,version,size,n,magic=struct.unpack_from('<4sIII4s',data)
    assert (header,version,size,magic)==(b'glTF',2,len(data),b'JSON')
    gl=json.loads(data[20:20+n])
    assert len(gl['buffers'])==1 and 'uri' not in gl['buffers'][0]
    assert gl['buffers'][0]['byteLength']<=len(data)-28-n
    if far:
        assert not gl.get('images') and len(gl['nodes'])==len(gl['materials'])==1
    else:
        assert {i['name'] for i in gl['images']}==set(desc['maps'])
        assert {'marks','dust_grain','dust_n','dust_orm'}<=set(desc['maps'])
        assert all('bufferView' in i and 'uri' not in i for i in gl['images'])
        for mat in gl['materials']:
            pbr=mat['pbrMetallicRoughness']
            if 'baseColorTexture' in pbr: assert 'baseColorFactor' in pbr
            if mat['name']=='LF_Field_stencil': assert mat['alphaMode']=='MASK'
        names={entry['name']:entry for entry in desc['nodes']}
        assert len(names)==len(gl['nodes']) and set(names)=={node['name'] for node in gl['nodes']}
    def floats(i,k):
        a=gl['accessors'][i]
        view=gl['bufferViews'][a['bufferView']]
        assert a['componentType']==5126 and a['type']=='VEC'+str(k)
        off=28+n+view.get('byteOffset',0)+a.get('byteOffset',0)
        result=np.ndarray((a['count'],k),'<f4',data,offset=off,strides=(view.get('byteStride',4*k),4))
        assert np.isfinite(result).all()
        return result
    surfaces=0
    triangles=0
    points={}
    for node in gl['nodes']:
        key=node['name']
        pivot=np.array(node.get('translation',(0.,0.,0.)))
        assert not node.get('children') and not node.get('matrix')
        if not far:
            same(pivot,names[key]['pivot_m'])
        same(node.get('scale',(1.,)*3),(1.,)*3)
        coords=[]
        for batch in gl['meshes'][node['mesh']]['primitives']:
            a=batch['attributes']
            cloud=floats(a['POSITION'],3)
            assert len(floats(a['NORMAL'],3))==len(cloud)
            if far: assert 'COLOR_0' in a
            else: assert len(floats(a['TANGENT'],4))==len(floats(a['TEXCOORD_0'],2))==len(cloud)
            coords.append(cloud)
            triangles+=gl['accessors'][batch['indices']]['count']//3
            surfaces+=1
        v=np.concatenate(coords)
        if 'rotation' in node:
            q=np.array(node['rotation'])
            qv=2.*np.cross(q[:3],v)
            v=v+q[3]*qv+np.cross(q[:3],qv)
        points[key]=v+pivot
    assert (triangles,surfaces)==(desc['triangles'],desc['surfaces'])
    return points

def verify(key):
    meta=json.loads((ASSETS/(key+'.json')).read_text())
    assert meta['site']==SITES[key]
    source=HERE/Path(meta['source']).name
    assert source.stat().st_size==meta['source_bytes']<50*1024**2
    assert meta['sweep_samples']>=65
    near=model(meta)
    far=model(meta['profile'],True)
    assert meta['profile']['surfaces']==1
    assert meta['profile']['triangles']<meta['triangles']*.06
    assert {'Archive','ServiceHatch','SampleCassette','Indicator'}<=set(near)
    assert set(meta['anchors'])=={'Survey','Recorder','Indicator','Sample','Stand'}
    assert 0.8<=meta['anchors']['Recorder'][1]<=1.3
    assert meta['anchors']['Indicator'][1]>meta['anchors']['Recorder'][1]+.7
    x,z,w,d=meta['keepout_xz_m']
    assert [x,z]==[0.,0.] and [w,d]==meta['footprint_xz_m']
    def fits(cloud):
        assert abs(cloud[:,0]).max()<w*.5 and abs(cloud[:,2]).max()<d*.5
    vertices=np.concatenate(list(near.values()))
    low=np.concatenate(list(far.values()))
    fits(vertices)
    fits(low)
    same(vertices.min(axis=0),meta['min_xyz_m'])
    same(vertices.max(axis=0),meta['max_xyz_m'])
    assert np.abs(vertices.max(axis=0)-low.max(axis=0)).max()<.199
    assert np.abs(vertices.min(axis=0)-low.min(axis=0)).max()<.199
    for c in meta['contacts']:
        p=near[c['node']]
        assert -.001<p[:,1].min()<.001
        x,y,z=c['position_m']
        grounded=p[p[:,1]<.024][:,[0,2]]
        assert np.linalg.norm(grounded-[x,z],axis=1).min()<=.5*c['span_m']
    origin={item['name']:np.array(item['pivot_m']) for item in meta['nodes']}
    for name,drive in meta['drives'].items():
        if 'travel_m' in drive:
            fits(near[name]+drive['travel_m'])
        else:
            assert drive['rotation_axis']=='x'
            pivot=origin[name]
            cloud=near[name]-pivot
            for theta in np.linspace(0,np.deg2rad(drive['end_deg']),65):
                c,s=np.cos(theta),np.sin(theta)
                fits(cloud@np.array([[1,0,0],[0,c,s],[0,-s,c]])+pivot)
    assert meta['drives']['ServiceHatch']['end_deg']==-110.
    assert meta['drives']['SampleCassette']['travel_m']==[0.,0.,-.399]
    assert ('DishWest' in near and 'DishEast' in near)==(key=='array')
    print('PASS',key,meta['triangles'],'near /',meta['profile']['triangles'],'approach,',
        len(meta['contacts']),'contacts,',len(meta['collision']),'hull members')
if __name__=='__main__':
    for key in SITES: verify(key)
