"""Independent Python audit of both packaged meshes, incl. moving contact planes."""
import argparse,json,struct
from hashlib import sha256
from pathlib import Path
import numpy as np

HERE=Path(__file__).resolve().parent
ASSETS=HERE.parents[1]/'assets/tanker'
EPS=2.e-5
ZERO=(0.,0.,0.)
ATTACH={
    'tanker':{'BellExit':(0,.84,0),'CargoLip':(-4.2,3.2,0),'LoadPad':(-3.39,3.2,0),
        'HydrogenPort':(4.2,9.08,0),'OxygenPort':(4.2,5.54,0),'CaptureRing':(0,14.38,0)},
    'halcyon':{'DockRing':ZERO}}
for x,i in [('L',-1),('R',1)]:
    for z,j in [('F',-1),('R',1)]:
        ATTACH['tanker']['Foot'+x+z]=(3.72*i,0.,3.72*j)

def close(a,b):
    return np.allclose(a,b,atol=EPS,rtol=0.)

def bounds(cloud):
    return cloud.min(axis=0),cloud.max(axis=0)

def inspect(folder,key):
    meta=json.loads((folder/(key+'.json')).read_text())
    raw=(folder/(key+'.glb')).read_bytes()
    assert len(raw)==meta['bytes']<50*1024**2
    assert meta['sha256']==sha256(raw).hexdigest()
    source=(HERE if folder.resolve()==ASSETS.resolve() else folder)/Path(meta['source']).name
    assert source.stat().st_size==meta['source_bytes']<50*1024**2
    magic,version,size,n,kind=struct.unpack_from('<4sIII4s',raw)
    assert (magic,version,size,kind)==(b'glTF',2,len(raw),b'JSON')
    gl=json.loads(raw[20:20+n])
    assert struct.unpack_from('<4s',raw,24+n)[0]==b'BIN\x00'
    assert len(gl['buffers'])==1 and 'uri' not in gl['buffers'][0]
    assert gl['buffers'][0]['byteLength']<=len(raw)-28-n
    assert all('bufferView' in i and 'uri' not in i for i in gl['images'])
    assert 'insignia' in meta['maps'] and {i['name'] for i in gl['images']}==set(meta['maps'])
    def vector(index,k):
        a=gl['accessors'][index]
        assert a['type']=='VEC'+str(k) and a['componentType']==5126
        view=gl['bufferViews'][a['bufferView']]
        start=n+28+view.get('byteOffset',0)+a.get('byteOffset',0)
        result=np.ndarray((a['count'],k),'<f4',raw,offset=start,strides=(view.get('byteStride',4*k),4))
        assert np.isfinite(result).all()
        return result
    names={n['name']:n for n in gl['nodes']}
    data={n['name']:n for n in meta['nodes']}
    assert len(names)==len(gl['nodes'])==meta['meshes'] and set(names)==set(data)
    stages=meta['stages']
    assert sorted(sum(stages.values(),[]))==sorted(names)
    for _,view in meta['cameras'].items():
        obs=data[view['mount']]
        assert obs['socket']['kind']=='camera'
        assert close(view['position_m'],obs['pivot_m'])
        direction=np.array(view['aim_m'])-np.array(view['position_m'])
        assert close(direction/np.linalg.norm(direction),obs['socket']['outward'])
        assert 0.<view['near_m']<.1 and 30.<view['vertical_fov_deg']<85.
    for m in gl['materials']:
        pbr=m['pbrMetallicRoughness']
        if 'baseColorTexture' in pbr: assert 'baseColorFactor' in pbr
        if m['name']=='LF_Field_stencil': assert m['alphaMode']=='MASK'
    positions={}
    tri=0
    surfaces=0
    for name,node in names.items():
        item=data[name]
        assert not node.get('children') and item['parent'] is None and not node.get('matrix')
        assert close(node.get('rotation',(0.,0.,0.,1.)),(0.,0.,0.,1.))
        assert close(node.get('scale',(1.,1.,1.)),(1.,1.,1.))
        pivot=np.array(node.get('translation',ZERO))
        assert close(pivot,item['position_local_m']) and close(pivot,item['pivot_m'])
        if name in ATTACH[key]:
            datum=ATTACH[key][name]
            assert close(pivot,datum) and close(item['socket']['position_m'],datum),(name,pivot)
        points=[]
        for p in gl['meshes'][node['mesh']]['primitives']:
            a=p['attributes']
            assert p.get('mode',4)==4
            assert len(vector(a['NORMAL'],3))==len(vector(a['TANGENT'],4))==len(vector(a['TEXCOORD_0'],2))
            points.append(vector(a['POSITION'],3))
            tri+=gl['accessors'][p['indices']]['count']//3
            surfaces+=1
        positions[name]=np.concatenate(points)+pivot
    assert set(ATTACH[key])<=set(names)
    assert tri==meta['triangles'] and surfaces==meta['surfaces']
    lo,hi=bounds(np.concatenate(list(positions.values())))
    assert close(lo,meta['min_xyz_m']) and close(hi,meta['max_xyz_m'])
    assert abs(lo[1])<EPS
    drives={n:v['drive'] for n,v in data.items() if 'drive' in v}
    if key=='tanker':
        assert close((lo[0],lo[2],hi[0],hi[1],hi[2]),(-4.32,-4.32,4.32,14.38,4.32))
        assert set(stages)=={'Keel','Engine','OxygenTank','HydrogenTank','Guidance','Transfer','Adapter'}
        assert len(drives)==8
        for j in range(1,7):
            vane=drives['EngineVane%02d'%j]
            assert vane['rotation_axis']=='x' and vane['end_deg']==(58 if j<=3 else -58)
        assert drives['CargoShutter']=={'travel_m':[0.,1.6,0.]}
        assert drives['CaptureRing']=={'travel_m':[0.,.22,0.]}
        for name in ATTACH['tanker']:
            cloud=positions[name]
            if name.startswith('Foot'):
                assert abs(cloud[:,1].min())<EPS
                xy=cloud[cloud[:,1]<.1][:,[0,2]]
                x,_,z=ATTACH['tanker'][name]
                assert abs(np.linalg.norm(xy-[x,z],axis=1).max()-.6)<EPS
        for s in ('Oxygen','Hydrogen'):
            for j in range(1,9):
                name=s+'%02d'%j
                assert name in stages[s+'Tank']
                assert data[name]['gauge']=={'resource':s.lower(),'index':j,'threshold_units':3*j}
            cloud=positions[s+'Port']
            assert abs(cloud[:,0].max()-4.2)<EPS
            face=cloud[cloud[:,0]>4.2-EPS]
            center=ATTACH['tanker'][s+'Port']
            assert abs(np.linalg.norm(face-center,axis=1).max()-.2)<EPS
        assert abs(positions['LoadPad'][:,1].max()-3.2)<EPS
        opened=positions['CargoShutter']+drives['CargoShutter']['travel_m']
        assert opened[:,1].min()>4.75 and opened[:,0].min()>-4.2
        for name,cloud in positions.items():
            if name=='CargoShutter': cloud=opened
            inside=((cloud[:,0]<-2.60)&(cloud[:,1]>3.2+EPS)&(cloud[:,1]<4.75)&(np.abs(cloud[:,2])<.9))
            assert not inside.any(),name
        plane=positions['CaptureRing']+drives['CaptureRing']['travel_m']
        assert abs(plane[:,1].max()-14.6)<EPS
        ring=positions['CaptureRing']-[0.,14.38,0.]
    else:
        assert close((lo[2],hi[2]),(-42.,42.))
        assert max(abs(lo[0]),abs(hi[0]))<40.
        assert len(drives)==4
        assert {'EngineLeft','EngineRight','EngineTrim','CruiseHot','DockLights','CabinLights'} <= set(names)
        for j in range(1,5):
            name='CaptureLatch%02d'%j
            opened=positions[name]
            delta=np.array(drives[name]['travel_m'])
            closed=opened+delta
            assert abs(np.linalg.norm(delta[[0,2]])-.825)<EPS
            assert abs(delta[1]+.277)<EPS
            assert opened[:,1].min()>0. and closed[:,1].min()>-.247
            assert np.linalg.norm(opened[:,[0,2]],axis=1).max()<2.31
            assert np.linalg.norm(closed[:,[0,2]],axis=1).min()<1.035
        ring=positions['DockRing']
        assert abs(ring[:,1].min())<EPS
    print(key,len(names),'nodes',surfaces,'surfaces',tri,'triangles',len(raw),'bytes')
    return ring

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--asset',nargs='+',choices=tuple(ATTACH),default=list(ATTACH))
    parser.add_argument('--folder',type=Path,default=ASSETS)
    args=parser.parse_args()
    parts={key:inspect(args.folder,key) for key in args.asset}
    if set(parts)==set(ATTACH):
        rims=[]
        for key,p in parts.items():
            face=p[np.abs(p[:,1])<EPS][:,[0,2]]
            assert face.size
            rims.append(np.unique(np.round(np.linalg.norm(face,axis=1),4)))
        assert close(*rims)
        print('Collar face radii agree',rims[0].tolist())
    print('PASS')

if __name__=='__main__': main()
