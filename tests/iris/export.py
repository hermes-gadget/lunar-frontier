"""Inspect both binary deliveries without Blender, Godot or third party modules."""
from collections import defaultdict
from hashlib import sha256
from math import atan2, dist, hypot, pi, sqrt
from pathlib import Path
import json
import struct
import sys

ROOT=Path(__file__).resolve().parents[2]
SRC=Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'assets/iris'
DATA=json.loads((SRC/'iris.json').read_text())


def components(h,bin_data,key):
    a=h['accessors'][key]
    view=h['bufferViews'][a['bufferView']]
    start=view.get('byteOffset',0)+a.get('byteOffset',0)
    assert a['type']=='VEC3' and a['componentType']==5126
    step=view.get('byteStride',12)
    for i in range(a['count']):
        yield struct.unpack_from('<3f',bin_data,start+i*step)


def normal_key(n):
    # Quantize the optical normal onto its actual ring and azimuth.
    x,y,z=n
    assert z<-.83
    angle=round((atan2(-y,-x) % (2*pi))*48/(2*pi)-.5) % 48
    slope=hypot(x,y)/(-z)
    band=min(range(5),key=lambda i: abs(slope-[.1138,.211,.312,.416,.521][i]))
    return angle,band


def focus(planes,profile):
    assert len(planes)==240
    worst=0.
    aim=DATA['aperture']['focus_from_pivot_m'][2]
    for key,samples in planes.items():
        assert len(samples)==(4 if profile else 8), (key,len(samples))
        center=[sum(p[i] for p,n in samples)/len(samples) for i in range(3)]
        normal=[sum(n[i] for p,n in samples)/len(samples) for i in range(3)]
        # Allow 0.006 degrees of packed custom normal quantisation.
        assert max(dist(n,normal) for p,n in samples)<.0001
        # Parallel rays from local -Z. Measure the chief ray of each
        # flat, not the blur across the finite width of a real mirror.
        x,y,z=normal
        reflected=(-2*x*z,-2*y*z,1.-2*z*z)
        assert reflected[2]<0.
        t=(aim-center[2])/reflected[2]
        hit=hypot(center[0]+t*reflected[0],center[1]+t*reflected[1])
        worst=max(worst,hit)
    print('Chief ray worst radial miss %.2f mm'%(worst*1000))
    assert worst<.02


def validate(summary,profile):
    file=SRC/Path(summary['asset']).name
    data=file.read_bytes()
    assert len(data)==summary['bytes']<50*1024**2
    assert sha256(data).hexdigest()==summary['sha256']
    magic,version,size,l,tag=struct.unpack_from('<4sIII4s',data)
    assert (magic,version,size,tag)==(b'glTF',2,len(data),b'JSON')
    h=json.loads(data[20:20+l])
    payload=memoryview(data)[28+l:]
    assert not h['buffers'][0].get('uri') and not h.get('animations')
    assert all('bufferView' in image for image in h.get('images',[]))
    nodes={n['name']:n for n in h['nodes']}
    assert len(nodes)==(3 if profile else 9)
    axis='AzimuthRange' if profile else 'Azimuth'
    head='ElevationRange' if profile else 'Elevation'
    foot='FootprintRange' if profile else 'Footplate'
    assert nodes[head] in [h['nodes'][j] for j in nodes[axis]['children']]
    assert dist(nodes[head]['translation'],(0.,1.48,0.))<.00001
    assert dist(nodes[axis]['translation'],(0.,5.38,0.))<.00001
    if not profile:
        assert dist(nodes['FocusLens']['translation'],(0.,0.,-4.86))<.00001
        assert all(v in nodes for v in DATA['gauges'].values() if isinstance(v,str))
    triangles=surfaces=0
    extent=[999.,0.,0.]
    contact=[]
    planes=defaultdict(list)
    for name,node in nodes.items():
        for prim in h['meshes'][node['mesh']]['primitives']:
            attr=prim['attributes']
            surfaces+=1
            triangles+=h['accessors'][prim['indices']]['count']//3
            assert ('COLOR_0' in attr if profile else {'TANGENT','TEXCOORD_0'}<=set(attr))
            material=h['materials'][prim['material']]
            mirror=material['name'].startswith('LF_Iris_mirror')
            if mirror:
                assert name==head and material['pbrMetallicRoughness']['metallicFactor']>.64
            if name in ('HeatBar','PowerBar'):
                assert material.get('emissiveFactor')
            points=components(h,payload,attr['POSITION'])
            normals=components(h,payload,attr['NORMAL'])
            for p,n in zip(points,normals):
                x,y,z=p
                if mirror: planes[normal_key(n)].append((p,n))
                if name in ('HeatBar','PowerBar'):
                    assert -.7721<=x<=.0001 and abs(y)<.029
                if name==foot:
                    assert max(abs(x),abs(z))<=6. and -.00001<=y<3.6
                    if abs(y)<.00001: contact.append((x,z))
                    if hypot(x-.62,y-.87)<.1:
                        assert z>=-4.84002, 'Socket clearance'
                if name not in (head,'FocusLens'): continue
                if name=='FocusLens': z-=4.86
                # y cos(a) - z sin(a) is altitude relative to the pivot.
                lo,hi=min(y,-z),max(y,-z)
                if y>0. and z<0.: hi=hypot(y,z)
                if y<0. and z>0.: lo=-hypot(y,z)
                max_r=sqrt(x*x+y*y+z*z-(min(y*y,z*z) if y*z<0. else 0.))
                extent=[min(extent[0],6.86+lo),max(extent[1],6.86+hi),max(extent[2],max_r)]
    assert surfaces==summary['surfaces'] and triangles==summary['triangles']
    assert extent[0]>=2.2 and extent[1]<=11.8 and extent[2]<=4.926
    if not profile:
        manifest=[DATA['sweep'][k] for k in ('low_m','high_m','radius_m')]
        assert dist(manifest,extent)<.00002
    assert len(DATA['feet_m'])==12
    assert all(min(dist((p[0],p[2]),q) for q in contact)<.435 for p in DATA['feet_m'])
    print(file.name,triangles,'triangles',surfaces,'surfaces, sweep',*[round(x,4) for x in extent])
    focus(planes,profile)


if __name__=='__main__':
    validate(DATA,False)
    validate(DATA['profile'],True)
    blend=SRC/'iris.blend' if len(sys.argv)>1 else ROOT/'art/iris/iris.blend'
    assert blend.stat().st_size==DATA['source_bytes']<50*1024**2
