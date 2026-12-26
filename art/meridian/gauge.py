"""Read exported buffers. Continuous bounds for full yaw and bounded elevation."""
from pathlib import Path
import json,struct
import numpy as np


def read(path):
    blob=Path(path).read_bytes()
    magic,version,size,n,tag=struct.unpack_from('<4sIII4s',blob)
    assert magic==b'glTF' and version==2 and size==len(blob) and tag==b'JSON'
    doc=json.loads(blob[20:20+n])
    def data(i):
        field=doc['accessors'][i]
        view=doc['bufferViews'][field['bufferView']]
        width={'VEC2':2,'VEC3':3,'VEC4':4,'SCALAR':1}[field['type']]
        code={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[field['componentType']]
        step=np.dtype(code).itemsize
        offset=28+n+view.get('byteOffset',0)+field.get('byteOffset',0)
        return np.ndarray((field['count'],width),code,blob,offset,
                          strides=(view.get('byteStride',step*width),step))
    nodes={item['name']:item for item in doc['nodes']}
    geo={}
    for key,obj in nodes.items():
        if 'mesh' not in obj:
            continue
        tris=[]
        for p in doc['meshes'][obj['mesh']]['primitives']:
            assert {'POSITION','TEXCOORD_0','NORMAL','TANGENT'}.issubset(p['attributes'])
            a=data(p['attributes']['POSITION'])
            tri=data(p['indices']).reshape(-1,3)
            assert tri.max()<len(a)
            tris.append(a[tri])
        geo[key]=np.concatenate(tris).astype(float)
        assert np.isfinite(geo[key]).all()
    return geo,nodes,doc


def bound(a,b,lo,hi):
    """Maximum of a cos(angle) + b sin(angle) over an interval in [-pi,pi]."""
    f=lambda t: a*np.cos(t)+b*np.sin(t)
    c=np.arctan2(b,a)
    return np.where((c>=lo)&(c<=hi),np.hypot(a,b),np.maximum(f(lo),f(hi)))


def radius(points):
    return np.hypot(points[:,0],points[:,2]).max()


def box_distance(t):
    """Per-triangle lower bound on distance from the axis or centre at the origin."""
    return np.linalg.norm(np.maximum(np.maximum(t.min(axis=1),-t.max(axis=1)),0.),axis=1)


def quarters(t):
    """Tighten conservative boxes by splitting each triangular face at its midpoints."""
    a,b,c=t[:,0],t[:,1],t[:,2]
    ab,ac,bc=(a+b)*.5,(a+c)*.5,(b+c)*.5
    return np.concatenate([np.stack(seq,axis=1) for seq in
                           ((a,ab,ac),(b,bc,ab),(c,ac,bc),(ab,bc,ac))])


def ground(geo,info):
    # Every movable family below uses local geometry directly. Origins are
    # checked against the drawing and quaternions separately by verify.py.
    elbow=np.concatenate([geo[k] for k in ('Azimuth','YokeMarks')])
    disk=np.concatenate([geo[k] for k in ('Elevation','FaceMarks')])
    fixed=np.concatenate([v for k,v in geo.items()
                          if k not in ('Azimuth','YokeMarks','Elevation','FaceMarks')])
    elbow[:,:,1]+=info['slew_y']
    p=info['pivot_y']
    base=fixed.reshape(-1,3)
    fork=elbow.reshape(-1,3)
    x,y,z=disk.reshape(-1,3).T
    lower,upper=np.radians(info['limits_degrees'])
    max_y=bound(y,-z,lower,upper)
    min_y=-bound(-y,z,lower,upper)
    abs_z=np.maximum(bound(z,y,lower,upper),bound(-z,-y,lower,upper))
    moving_r=max(radius(fork),np.hypot(x,abs_z).max())
    moving_bottom=min(fork[:,1].min(),p+min_y.min())
    top=max(fork[:,1].max(),p+max_y.max())
    low=base.min(axis=0)
    high=base.max(axis=0)
    footprint_min=np.minimum(low,[-moving_r,moving_bottom,-moving_r])
    footprint_max=np.maximum(high,[moving_r,top,moving_r])
    # The head turns within a sphere, except for two exposed spindle ends.
    # Compare with enclosing per-triangle boxes on the yoke. Each spindle
    # lives in a separate open bore, independent of yaw and elevation.
    centred=elbow-[0.,p,0.]
    shaft=np.abs(disk[:,:,0]).max(axis=1)>2.275
    outer=np.linalg.norm(disk[~shaft],axis=2).max()
    bearing_min=box_distance(centred).min()
    shaft_r=np.linalg.norm(disk[shaft,:,1:],axis=2).max()
    shaft_end=abs(disk[shaft,:,0]).max()
    within=abs(centred[:,:,0]).min(axis=1)<shaft_end+.009
    inner=box_distance(centred[within,:,1:]).min()
    metrics=dict(godot_aabb=[footprint_min.tolist(),footprint_max.tolist()],
                 moving_radius_m=moving_r,moving_y=[moving_bottom,top],
                 elevation_axis_y=[p+min_y.min(),p+max_y.max()],
                 fixed_max_y=high[1],vertical_bearing_gap_m=moving_bottom-high[1],
                 fork_to_head_lower_bound_m=bearing_min-outer,
                 shaft_to_bore_lower_bound_m=inner-shaft_r)
    return metrics


def orbit(geo,info):
    hub=geo['Truss'].reshape(-1,3)
    wings=np.concatenate([geo[k] for k in ('PortWing','StarboardWing')]).reshape(-1,3)
    wing_radius=np.linalg.norm(wings[:,1:],axis=1).max()
    pivot=info['wing_x']
    extent=pivot+np.abs(wings[:,0]).max()
    # A full X sweep leaves every wing vertex outside this pair of planes.
    wing_gap=pivot+min(geo['StarboardWing'][:,:,0].min(),-geo['PortWing'][:,:,0].max())-abs(hub[:,0]).max()
    steering=geo['Steering']
    base=-info['steering_z']
    # The steering joint is a ball within an open annulus. All other
    # optical parts remain forward of the bus for this entire steering cone.
    ball=np.linalg.norm(steering,axis=2).max(axis=1)<.432
    sphere=np.linalg.norm(steering[ball],axis=2).max()
    mount=geo['Truss']-[0.,0.,-base]
    socket=box_distance(quarters(mount)).min()
    x,y,z=steering[~ball].reshape(-1,3).T
    half_angle=np.arccos(np.cos(np.radians(22.))**2)
    minimum=base-np.hypot(x,y)*np.sin(half_angle)-z*np.cos(half_angle)
    optics=np.linalg.norm(steering,axis=2).max()
    a,b=hub.min(axis=0),hub.max(axis=0)
    forward=min(a[2],-wing_radius,-base-optics)
    low=np.minimum(a,[-extent,-wing_radius,forward])
    high=np.maximum(b,[extent,wing_radius,wing_radius])
    return dict(swept_box=[low.tolist(),high.tolist()],wing_radius_m=wing_radius,
                wing_hub_clearance_m=wing_gap,steering_cone_deg=np.degrees(half_angle),
                socket_clearance_m=socket-sphere,optic_clearance_m=minimum.min()+a[2])


def measure(path,info):
    geo,_,_=read(path)
    data=(ground if info['model']=='receiver' else orbit)(geo,info)
    return json.loads(json.dumps(data))
