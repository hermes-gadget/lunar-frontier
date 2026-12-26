"""Check the actual GLB streams, mounting datums, sign clearance and palette."""
from argparse import ArgumentParser
from importlib.util import module_from_spec,spec_from_file_location
from pathlib import Path
import sys,json,tempfile,struct
import numpy as np

HERE=Path(__file__).resolve().parent
ASSETS=HERE.parents[1]/'assets'/'cargo'
STUDY=Path(tempfile.gettempdir())/'lf-art'/'cargo'
NAMES=['cast','electronics','cable','refractory','reservoir','dewar']
sys.dont_write_bytecode=True
spec=spec_from_file_location('track',HERE.parent/'industry'/'verify.py')
track=module_from_spec(spec)
spec.loader.exec_module(track)


def pigment(path,far,metadata):
    data=path.read_bytes()
    length=struct.unpack_from('<I',data,12)[0]
    model=json.loads(data[20:20+length])
    names=[entry['name'] for entry in model['materials']]
    assert len(names)==(1 if far else 4)
    count=0
    for mesh in model['meshes']:
        for prim in mesh['primitives']:
            attr=prim['attributes']
            if mesh['name']=='ColorBand_mesh':
                assert not far and names[prim['material']]=='ColorBand'
                assert 'COLOR_0' not in attr
                rgba=model['materials'][prim['material']]['pbrMetallicRoughness']['baseColorFactor']
                rgb=np.frombuffer(bytes.fromhex(metadata['default_srgb'][1:]),dtype='u1')/255.
                assert np.allclose(np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4),
                                   rgba[:3],atol=1.e-4)
                continue
            assert 'COLOR_0' in attr and mesh['name']=='CargoBody_mesh'
            accessor=model['accessors'][attr['COLOR_0']]
            view=model['bufferViews'][accessor['bufferView']]
            start=length+28+view.get('byteOffset',0)+accessor.get('byteOffset',0)
            typ=np.dtype(track.FORMATS[accessor['componentType']])
            width=track.WIDTH[accessor['type']]
            values=np.ndarray((accessor['count'],width),dtype=typ,buffer=data,offset=start,
                strides=(view.get('byteStride',width*typ.itemsize),typ.itemsize))
            if typ.kind=='u':
                assert accessor['normalized']
                values=values.astype('float64')/np.iinfo(typ).max
            assert values.max()<=1 and values.min()>=0
            if width==4:
                assert np.allclose(values[:,3],1)
            count+=len(np.unique(np.round(values[:,:3],3),axis=0))
    assert count>=(4 if far else 9),count


def validate(name,folder):
    far=name.endswith('_far')
    geo,nodes=track.read(name,folder)
    meta=json.loads((folder/(name+'.json')).read_text())
    glb=folder/(name+'.glb')
    assert glb.stat().st_size==meta['mesh']['bytes']
    assert set(nodes)-set(geo)==set(meta['godot_markers'])
    assert set(geo)==({'CargoBody'} if far else {'CargoBody','ColorBand'})
    lo,hi=track.dimensions(geo)
    assert np.allclose(np.vstack([lo,hi]),meta['godot_aabb'],atol=1.e-5)
    assert max(abs(lo[0]),abs(hi[0]))<=.371
    assert max(abs(lo[2]),abs(hi[2]))<=.533
    assert np.isclose(lo[1],0) and .773<=hi[1]<=1.025
    assert np.allclose(nodes['Base'],[0,0,0])
    assert np.allclose(nodes['Pickup'],[0,1.025,0])
    assert np.allclose(nodes['CargoLabelLeft'],[-.369,.38,0])
    assert np.allclose(nodes['CargoLabelRight'],[.369,.38,0])
    assert np.allclose(meta['mount'],[0,1.35,0])
    for key,t in geo.items():
        # No geometry less than 3.9 mm behind the printable rectangle.
        within=((t[:,:,1].max(axis=1)>.323)&(t[:,:,1].min(axis=1)<.437)&
                (t[:,:,2].max(axis=1)>-.24)&(t[:,:,2].min(axis=1)<.24))
        assert np.abs(t[within,:,0]).max()<=.3651,(name,key)
    stats=meta['mesh']
    assert stats['surfaces']==(1 if far else 4)
    assert stats['triangles']<=(640 if far else 9000)
    assert stats['normal_mapped_materials']==(0 if far else 3)
    pigment(glb,far,meta)
    print(name,stats['triangles'],'triangles',stats['surfaces'],'surfaces',np.round(hi-lo,4))


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--study',action='store_true')
    parser.add_argument('--asset',nargs='+')
    args=parser.parse_args()
    for name in args.asset or [*NAMES,*(m+'_far' for m in NAMES)]:
        validate(name,STUDY if args.study else ASSETS)
