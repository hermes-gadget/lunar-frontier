"""Audit actual exported buffers, material maps, socket clearance and pad planes."""
from hashlib import sha256
from pathlib import Path
import argparse
import json
import struct
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
EPS = 5e-5


def check_glb(folder, desc, distant=False):
    path = folder / Path(desc['asset']).name
    data = path.read_bytes()
    assert len(data) == desc['bytes'] < 50*1024**2
    assert sha256(data).hexdigest() == desc['sha256']
    magic, version, length, n, kind = struct.unpack_from('<4sIII4s', data)
    assert (magic, version, length, kind) == (b'glTF', 2, len(data), b'JSON')
    doc = json.loads(data[20:20+n])
    assert len(doc['buffers']) == 1 and 'uri' not in doc['buffers'][0]
    assert doc['buffers'][0]['byteLength'] <= len(data)-28-n
    assert not doc.get('animations') and not doc.get('cameras')
    if distant:
        assert len(doc['nodes']) == len(doc['materials']) == 1 and not doc.get('images')
        assert desc['triangles'] < 3600
    else:
        assert len(doc['nodes']) == len(desc['nodes']) == desc['meshes']
        assert {t['name'] for t in doc['images']} == set(desc['maps'])
        assert all('bufferView' in t and 'uri' not in t for t in doc['images'])
        assert {'dust_grain', 'dust_n', 'helios_plates', 'sw07_blanket_n'} <= set(desc['maps'])
        for paint in doc['materials']:
            pbr = paint['pbrMetallicRoughness']
            if 'baseColorTexture' in pbr:
                assert 'baseColorFactor' in pbr
            if paint['name'] == 'LF_Field_stencil':
                assert paint['alphaMode'] == 'MASK'
        expected = {node['name']: node['pivot_m'] for node in desc['nodes']}
        assert set(expected) == {node['name'] for node in doc['nodes']}

    def read(index, columns):
        a = doc['accessors'][index]
        v = doc['bufferViews'][a['bufferView']]
        base = 28 + n + v.get('byteOffset', 0) + a.get('byteOffset', 0)
        assert a['componentType'] == 5126 and a['type'] == 'VEC'+str(columns)
        arr = np.ndarray((a['count'],columns),'<f4',data,offset=base,strides=(v.get('byteStride',columns*4),4))
        assert np.isfinite(arr).all()
        return arr

    clouds = {}
    surfaces, triangles = 0, 0
    for node in doc['nodes']:
        key = node['name']
        p = np.array(node.get('translation',[0.,0.,0.]))
        assert not node.get('matrix') and not node.get('children') and not node.get('rotation')
        assert np.allclose(node.get('scale',[1.,1.,1.]), 1.)
        if not distant:
            assert np.allclose(p, expected[key], atol=EPS)
        points = []
        for prim in doc['meshes'][node['mesh']]['primitives']:
            a = prim['attributes']
            pos = read(a['POSITION'],3)
            assert len(read(a['NORMAL'],3)) == len(pos)
            if distant:
                assert 'COLOR_0' in a
            else:
                assert len(read(a['TEXCOORD_0'],2)) == len(read(a['TANGENT'],4)) == len(pos)
            if key == 'OperatorPanel' and doc['materials'][prim['material']]['name'] == 'LF_Helios_hot':
                # Only the thermal needle can glow on a disconnected cabinet.
                assert (pos[:,1] + p[1]).min() > .865
            points.append(pos+p)
            surfaces += 1
            triangles += doc['accessors'][prim['indices']]['count']//3
        clouds[key] = np.concatenate(points)
    assert (triangles, surfaces) == (desc['triangles'], desc['surfaces'])
    xyz = np.concatenate(list(clouds.values()))
    assert np.abs(xyz[:,[0,2]]).max() < 1. and abs(xyz[:,1].min()) < EPS
    assert 1.815 <= xyz[:,1].max() <= 1.85
    if not distant:
        assert np.allclose(xyz.min(axis=0), desc['min_xyz_m'], atol=EPS)
        assert np.allclose(xyz.max(axis=0), desc['max_xyz_m'], atol=EPS)
    print(path.name, triangles, 'triangles,', surfaces, 'surfaces,', len(data), 'bytes')
    return clouds


def check(folder, source):
    desc = json.loads((folder / 'helios.json').read_text())
    assert source.stat().st_size == desc['source_bytes'] < 50*1024**2
    assert desc['footprint_xz_m'] == [2,2]
    assert set(desc['fixed_source_parts']) == {'Carrier','ThermalShell','OperatorPanel'}
    assert desc['surfaces'] <= 41
    assert len(desc['gauge']['bands']) == 7 and desc['nominal_kw'] == .35
    clouds = check_glb(folder, desc)
    profile = check_glb(folder, desc['profile'], True)
    for cloud in (clouds['OperatorPanel'],profile['HeliosRange']):
        ground = cloud[np.abs(cloud[:,1]) < EPS]
        for foot in desc['feet_m']:
            assert (np.linalg.norm(ground-foot,axis=1) < .20).sum() >= 8
    port = np.array(desc['anchors']['PowerPort'])
    assert np.allclose(port,[.24,.76,-.92])
    assert abs(clouds['PowerPort'][:,2].min()-port[2]) < EPS
    # A straight lead with an 89 mm overmould must approach without obstruction.
    for name, cloud in clouds.items():
        if name == 'PowerPort':
            continue
        delta = cloud - port
        assert not ((delta[:,2] < .079) & (np.linalg.norm(delta[:,:2],axis=1) < .091)).any(), name
    centers = np.array([clouds[key].mean(axis=0) for key in desc['gauge']['bands']])
    assert np.allclose(np.diff(centers[:,0]), -.049, atol=EPS)
    assert np.ptp(centers[:,1]) < EPS and np.ptp(centers[:,2]) < EPS
    print('Four grounded shoes, clear -Z lead, seven ordered inserts and one profile verified.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--proof', type=Path, help='Alternative staging directory containing the GLBs, manifest and compressed .blend')
    args = parser.parse_args()
    check(args.proof or ROOT / 'assets/field_generator',
          (args.proof or ROOT / 'art/field_generator') / 'helios.blend')
