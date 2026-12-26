"""Read the delivered GLBs independently of Blender and verify the game contract."""
from pathlib import Path
from hashlib import sha256
import argparse, json, math, struct
import numpy as np

ROOT=Path(__file__).resolve().parent
FILES=ROOT.parents[1]/'assets/power'
SIZES={'cell':[5.,4.],'fission':[12.,12.],'pylon':[4.,4.]}
SWEEPS={
 'cell':{'StackSwitch':('z',77.),'Circulation':('z',360.)},
 'pylon':{'HVSwitch':('z',-67.)},
 'fission':{'SailLeftFront':('z',-51.7),'SailLeftRear':('z',-34.2),
            'SailRightFront':('z',51.7),'SailRightRear':('z',34.2)}}
LINKS={
 'cell':{'RailLeft':(-2.5,1.05,0.),'RailRight':(2.5,1.05,0.),
         'PowerPort':(-1.839,1.05,-1.993),'DataPort':(1.839,1.05,-1.993)},
 'pylon':{'FeederPort':(0.,7.026,0.),'FeederLeft':(-1.893,6.291,0.),'FeederRight':(1.893,6.291,0.),
          'PowerPort':(-1.071,1.05,-1.964),'DataPort':(1.071,1.05,-1.964)},
 'fission':{'PowerPort':(-1.071,1.05,-2.898),'DataPort':(1.071,1.05,-2.898)}}

def z_arc_bounds(local,pivot,angle):
    """Analytic extrema of every vertex, over signed continuous local Z travel."""
    low,high=sorted((0.,angle))
    points=[]
    for a in (low,high):
        c,s=math.cos(a),math.sin(a)
        points.append(local@np.array(((c,s,0.),(-s,c,0.),(0.,0.,1.))))
    joined=np.concatenate(points)
    lo=joined.min(axis=0)
    hi=joined.max(axis=0)
    r=np.hypot(local[:,0],local[:,1])
    theta=np.arctan2(local[:,1],local[:,0])
    for i in (0,1):
        first_max=(i*math.pi/2-theta-low)%(2*math.pi)
        first_min=(first_max+math.pi)%(2*math.pi)
        valid=r[first_min<=high-low+1e-10]
        if valid.size: lo[i]=min(lo[i],-valid.max())
        valid=r[first_max<=high-low+1e-10]
        if valid.size: hi[i]=max(hi[i],valid.max())
    return np.array([lo,hi])+pivot

def verify(folder,key,meta):
    path=folder/(key+'.glb')
    raw=path.read_bytes()
    assert sha256(raw).hexdigest()==meta['sha256'] and len(raw)==meta['bytes']<50*1024**2
    magic,version,size,length,kind=struct.unpack_from('<4sIII4s',raw)
    assert (magic,version,size,kind)==(b'glTF',2,len(raw),b'JSON')
    gl=json.loads(raw[20:20+length])
    assert 'uri' not in gl['buffers'][0] and all('bufferView' in i for i in gl['images'])
    assert struct.unpack_from('<4s',raw,24+length)[0]==b'BIN\x00'
    assert gl['buffers'][0]['byteLength']<=len(raw)-28-length
    def xyz(index):
        a=gl['accessors'][index]
        assert a['type']=='VEC3' and a['componentType']==5126
        view=gl['bufferViews'][a['bufferView']]
        offset=28+length+view.get('byteOffset',0)+a.get('byteOffset',0)
        data=np.ndarray((a['count'],3),'<f4',raw,offset=offset,strides=(view.get('byteStride',12),4))
        assert np.isfinite(data).all()
        return data
    assert meta['footprint_xz_m']==SIZES[key]
    nodes={n['name']:n for n in gl['nodes']}
    targets={n['name']:n for n in meta['nodes']}
    assert len(nodes)==len(gl['nodes'])==meta['meshes'] and set(nodes)==set(targets)
    assert {'StatusLamp','PowerPort','DataPort'}<=set(nodes)
    assert set(SWEEPS[key])=={n for n in targets if 'drive' in targets[n]}
    if key=='cell':
        for res in ('Hydrogen','Oxygen','Water'):
            for i in range(1,9):
                g=targets[res+f'{i:02}']['gauge']
                assert g=={'resource':res.lower(),'index':i,'count':8}
    for tag,p in LINKS[key].items():
        assert np.allclose(nodes[tag].get('translation',(0,0,0)),p,atol=1.e-5),(tag,p)
        assert np.allclose(targets[tag]['socket']['position_m'],p,atol=1.e-5)
    for m in gl['materials']:
        props=m['pbrMetallicRoughness']
        if 'baseColorTexture' in props: assert 'baseColorFactor' in props
        if m['name']=='LF_Field_stencil': assert m.get('alphaMode')=='MASK'
    triangles=0
    coords=[]
    extent=np.array([[meta['swept_bounds_m'][s][k] for s in 'xyz'] for k in (0,1)])
    parents={gl['nodes'][c]['name']:node['name'] for node in gl['nodes'] for c in node.get('children',[])}
    expected={s.replace('Sail','Heat'):s for s in SWEEPS['fission']} if key=='fission' else {}
    assert parents==expected
    limits=[]
    for tag,node in nodes.items():
        assert 'matrix' not in node and parents.get(tag)==targets[tag]['parent']
        assert np.allclose(node.get('rotation',[0,0,0,1]),[0,0,0,1],atol=1.e-6)
        assert np.allclose(node.get('scale',[1,1,1]),[1,1,1],atol=1.e-6)
        p=np.array(node.get('translation',[0,0,0]))
        assert np.allclose(p,targets[tag]['position_local_m'],atol=1.e-5)
        root=parents.get(tag,tag)
        world=p.copy()
        if root!=tag:
            world+=np.array(nodes[root]['translation'])
            assert targets[tag]['lamp']=={'material':'LF_Power_heat','max_energy':3.82,'signal':'rejection'}
        assert np.allclose(world,targets[tag]['pivot_m'],atol=1.e-5)
        mesh=gl['meshes'][node['mesh']]
        local=[]
        for sub in mesh['primitives']:
            attrs=sub['attributes']
            assert {'POSITION','NORMAL','TANGENT','TEXCOORD_0'}<=set(attrs)
            triangles+=gl['accessors'][sub['indices']]['count']//3
            local.append(xyz(attrs['POSITION']).astype('float64'))
            if root!=tag:
                lamp=gl['materials'][sub['material']]
                assert lamp['name']=='LF_Power_heat' and lamp['emissiveFactor'][0]>.95
        v=np.concatenate(local)
        coords.append(v+world)
        if root in SWEEPS[key]:
            axis,limit=SWEEPS[key][root]
            action=targets[root]['drive']
            if root!=tag:
                v+=p
                p=world-p
            limits.append(z_arc_bounds(v,p,math.radians(limit)))
            assert (action['rotation_axis'],action['end_deg'])==(axis,limit)
            assert action['published_deg']==0.
            for rot in np.linspace(0.,math.radians(limit),81):
                c,s=math.cos(rot),math.sin(rot)
                w=v@np.array(((c,s,0.),(-s,c,0.),(0.,0.,1.)))+p
                assert np.all(w.min(axis=0)>=extent[0]-.004) and np.all(w.max(axis=0)<=extent[1]+.004),(tag,rot)
                if key=='cell':
                    assert not ((np.abs(w[:,2])<.65)&(w[:,1]>1.051)&(w[:,1]<2.50)).any()
        else:
            limits.append(np.array([v.min(axis=0),v.max(axis=0)])+p)
    pts=np.concatenate(coords)
    corners=np.concatenate(limits)
    low,high=corners.min(axis=0),corners.max(axis=0)
    assert np.allclose([low,high],extent,atol=1.e-5), (key,low,high,extent)
    assert np.all(np.maximum(-low,high)[[0,2]]<=np.array(SIZES[key])*.5+1e-6)
    assert low[1]>=-1e-6,(key,low)
    print('FULL MOTION',key,low.round(6),high.round(6))
    assert triangles==meta['triangles']
    assert np.allclose(pts.min(axis=0),meta['min_xyz_m'],atol=1.e-5)
    assert np.allclose(pts.max(axis=0),meta['max_xyz_m'],atol=1.e-5)
    if key=='cell':
        assert not ((np.abs(pts[:,2])<.65)&(pts[:,1]>1.051)&(pts[:,1]<2.50)).any()
    print('PASS',key,triangles,'triangles,',len(nodes),'nodes,',len(SWEEPS[key]),'drives')

if __name__=='__main__':
    ap=argparse.ArgumentParser()
    ap.add_argument('--proof',action='store_true')
    folder=Path('/tmp/lf-art/power/proof') if ap.parse_args().proof else FILES
    items=json.loads((folder/'manifest.json').read_text())
    if folder==FILES:
        assert set(items['models'])==set(SIZES)
        assert (ROOT/'night_grid.blend').stat().st_size==items['source_bytes']<50*1024**2
    for key,entry in items['models'].items(): verify(folder,key,entry)
