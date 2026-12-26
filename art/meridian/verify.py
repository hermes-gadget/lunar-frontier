"""Independent published-mesh, socket, motion and collision checks for O11."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
import sys,tempfile,json
import numpy as np

sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
STUDY=Path(tempfile.gettempdir())/'lf-art'/'meridian'
OUT=HERE.parents[1]/'assets'/'meridian'
from gauge import measure,read,quarters
import blueprint as plan


def fits_shape(t,box):
    d=t-box['centre']
    if 'size' in box:
        return (abs(d)<=np.asarray(box['size'])*.5+1.e-6).all(axis=2)
    return ((abs(d[:,:,1])<=box['height']*.5+1.e-6)&
            (np.linalg.norm(d[:,:,[0,2]],axis=2)<=box['radius']))


def enclose(t,boxes):
    """If three corners are in the same convex volume, the entire face fits.

    Split any straddling faces into four and retry. A gap fails validation.
    """
    for _ in range(7):
        good=np.zeros(len(t),dtype=bool)
        for box in boxes:
            good|=fits_shape(t,box).all(axis=1)
        if good.all():
            return
        t=t[~good]
        assert len(t)<5000,t[0]
        t=quarters(t)
    raise AssertionError(('Surface outside collision volume',t[0]))


def receiver(geometry,nodes,info):
    data=info['measurements']
    assert info['godot_collision']==plan.COLLISION
    lo,hi=np.asarray(data['godot_aabb'])
    assert np.all(lo>=[-3.,-1.e-6,-3.]) and np.all(hi<=[3.,plan.HEIGHT,3.])
    moving=info['godot_collision'][0]
    lower=moving['centre'][1]-moving['height']*.5
    upper=moving['centre'][1]+moving['height']*.5
    assert lower<data['moving_y'][0]<=data['moving_y'][1]<upper
    assert data['moving_radius_m']<moving['radius']
    assert 0<data['vertical_bearing_gap_m']<.0002
    assert data['fork_to_head_lower_bound_m']>.012
    assert data['shaft_to_bore_lower_bound_m']>.020
    assert np.allclose(nodes['Azimuth']['translation'],[0.,plan.SLEW_Y,0.])
    assert np.allclose(nodes['Elevation']['translation'],[0.,plan.PIVOT_Y-plan.SLEW_Y,0.])
    a=np.radians(plan.PARK)*.5
    assert np.allclose(nodes['Elevation']['rotation'],[np.sin(a),0.,0.,np.cos(a)])
    assert set(info['parents'])=={'FaceMarks','GuideCamera','Sightline','Elevation','YokeMarks'}
    for key in ('FaceMarks','YokeMarks'):
        assert 'translation' not in nodes[key]
    for key,pos in plan.SOCKETS.items():
        assert np.allclose(nodes[key]['translation'],pos),key
    assert np.allclose(nodes['Sightline']['translation'],[0.,0.,-.146])
    assert np.allclose(nodes['GuideCamera']['translation'],[-1.238,1.071,-.501])
    fixed_keys={'WaitLamp','LinkLamp','SeekLamp','Pedestal','DarkMarks'}
    assert set(geometry)==fixed_keys|{'Azimuth','YokeMarks','Elevation','FaceMarks'}
    assert all('translation' not in nodes[k] for k in fixed_keys)
    fixed=np.concatenate([geometry[k] for k in sorted(fixed_keys)])
    enclose(fixed,info['godot_collision'])
    # Check both mains sockets with square 192 mm plug insertion envelopes.
    for k in ('PowerPort','DataPort'):
        p=np.array(plan.SOCKETS[k])
        a=p+[-.096,-.096,-.54]
        b=p+[.096,.096,-.0002]
        assert not ((fixed.min(axis=1)<b)&(fixed.max(axis=1)>a)).all(axis=1).any()
    stand=np.array(plan.SOCKETS['OperatorStand'])
    for k in ('PowerPort','DataPort','OperatorPanel'):
        assert np.linalg.norm(stand+[0.,1.61,0.]-plan.SOCKETS[k])<1.6
    for box in info['godot_collision']:
        delta=abs(stand-np.array(box['centre']))
        if 'radius' in box:
            distance=np.hypot(delta[0],delta[2])-box['radius']
        else:
            gap=np.maximum(delta-np.array(box['size'])*.5,0.)
            distance=np.hypot(gap[0],gap[2])
        assert distance>.7,box['name']
    print('Full sweep, radius %.4f m, height %.4f m, fork %.1f mm, spindle %.1f mm.'%
          (data['moving_radius_m'],hi[1],data['fork_to_head_lower_bound_m']*1000.,
           data['shaft_to_bore_lower_bound_m']*1000.))


def relay(geometry,nodes,info):
    data=info['measurements']
    assert set(geometry)=={'Truss','PortWing','StarboardWing','Steering'}
    assert 'translation' not in nodes['Truss']
    assert np.allclose(nodes['Steering']['translation'],[0.,0.,plan.OPTIC_Z])
    for k,s in (('PortWing',-1),('StarboardWing',1)):
        assert np.allclose(nodes[k]['translation'],[s*plan.WING_X,0.,0.])
    assert data['wing_hub_clearance_m']>0.
    assert data['socket_clearance_m']>0.
    assert data['optic_clearance_m']>0.
    assert info['mesh']['bytes']<2_000_000
    print('Orbital relay. Span %.3f m, active tile area %.3f m², steering cone %.3f°.'%
          (data['swept_box'][1][0]-data['swept_box'][0][0],
           info['solar_area_m2'],data['steering_cone_deg']))


def verify(folder,asset):
    path=folder/(asset+'.glb')
    info=json.loads(path.with_suffix('.json').read_text())
    assert info['sha256']==sha256(path.read_bytes()).hexdigest()
    geometry,nodes,doc=read(path)
    assert len(nodes)==len(doc['nodes'])
    assert set(nodes)==set(info['mesh']['nodes'])
    assert info['mesh']['triangles']==sum(len(t) for t in geometry.values())
    assert set(info['markers'])==set(nodes)-set(geometry)
    assert not any(k in doc for k in ('cameras','animations','skins'))
    assert all('bufferView' in tex for tex in doc.get('images',[]))
    assert all('baseColorFactor' in m['pbrMetallicRoughness'] for m in doc['materials'])
    assert not any({'scale','matrix'}&set(n) for n in nodes.values())
    assert {k for k,n in nodes.items() if 'rotation' in n}==({'Elevation'} if asset=='receiver' else set())
    parents={doc['nodes'][i]['name']:k for k,n in nodes.items() for i in n.get('children',[])}
    assert parents==info['parents']
    measured=measure(path,info)
    for key,value in measured.items():
        assert np.allclose(value,info['measurements'][key],atol=1.e-7),key
    print(asset,info['mesh']['triangles'],'triangles',info['mesh']['surfaces'],'surfaces')
    (receiver if asset=='receiver' else relay)(geometry,nodes,info)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--asset',nargs='+',choices=['receiver','relay'],default=['receiver','relay'])
    args=p.parse_args()
    for name in args.asset:
        verify(STUDY if args.study else OUT,name)
