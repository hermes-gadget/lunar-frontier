"""Finish the reduced hand donor after deck_hands.py (Python + NumPy).

Run once after each Blender export. Collapse UV and colour duplicates for
weight fitting only. Diffuse along actual edges, keeping separated digits
and disconnected nail beds isolated. Limit the final vertex groups to four.
"""
from pathlib import Path
import json
import struct
import tempfile
import numpy as np

SOURCE = Path(__file__).resolve().parents[2]/'assets/crew/deck_hands.glb'


def fit(vertices,triangles,joints,weights,colours,normals,tangent):
    points,first,ids = np.unique(vertices,axis=0,return_inverse=True,return_index=True)
    ids = ids.reshape(-1)
    faces = ids[triangles.reshape(-1,3)]
    edges = np.concatenate((faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]))
    a,b = np.unique(np.sort(edges,axis=1),axis=0).T
    length = np.linalg.norm(points[a]-points[b],axis=1)
    assert length.min()>0.
    dense = np.zeros((len(points),int(joints.max())+1),dtype='f')
    np.add.at(dense,(np.arange(len(points))[:,None],joints[first]),weights[first])
    # Short edges created by collapse are the most sensitive to sharp
    # changes near knuckles. Relax these first and anchor the interiors.
    factor = (.003/np.clip(length,.001,.008))**1.7
    mass = np.bincount(a,factor,len(points))+np.bincount(b,factor,len(points))
    # Transfer the knuckle wash across pigment islands instead of
    # exporting visibly triangular blocks of blush from the voxel master.
    # Normals share the same seam correspondence. Keep normal detail on
    # each nail and reproject tangents onto the finished surface.
    fields = np.column_stack((colours[:,:3].astype(float)/65535., normals))
    smooth = np.zeros((len(points),6))
    np.add.at(smooth,ids,fields)
    smooth /= np.bincount(ids)[:,None]
    master = smooth.copy()
    for _ in range(5):
        sums = np.zeros_like(smooth)
        np.add.at(sums,a,smooth[b]*factor[:,None])
        np.add.at(sums,b,smooth[a]*factor[:,None])
        smooth = .44*smooth + .56*sums/mass[:,None]
    rgb = .65*smooth[ids,:3] + .35*np.array([.99,.95,.92])
    colours[:,:3] = np.rint(65535*np.clip(rgb,0.,1.)).astype('uint16')
    n = .44*smooth[:,3:] + .56*master[:,3:]
    n /= np.linalg.norm(n,axis=1,keepdims=True)
    normals[:] = n[ids]
    t = tangent[:,:3]
    t -= normals*(normals*t).sum(1,keepdims=True)
    t /= np.linalg.norm(t,axis=1,keepdims=True)
    assert np.isfinite(normals).all() and np.isfinite(t).all()
    orig = dense.copy()
    for _ in range(12):
        neighbour = np.zeros_like(dense)
        np.add.at(neighbour,a,dense[b]*factor[:,None])
        np.add.at(neighbour,b,dense[a]*factor[:,None])
        dense = .39*dense+.61*(neighbour+.19*orig)/(mass[:,None]+.19)
    key = np.argsort(-dense,axis=1)[:,:4]
    reduced = np.take_along_axis(dense,key,axis=1)
    reduced[reduced<.0003]=0.
    key[reduced==0]=0
    reduced /= reduced.sum(axis=1,keepdims=True)
    assert np.isfinite(reduced).all()
    joints[:] = key[ids]
    weights[:] = reduced[ids]
    print(len(points),'unique vertices',len(a),'edges. Peak weight step on edges shorter than 2 mm',
          round(float(np.max(np.abs(dense[a[length<.002]]-dense[b[length<.002]]))),4))


def finish(path):
    data = bytearray(path.read_bytes())
    n = struct.unpack_from('<I',data,12)[0]
    h = json.loads(data[20:20+n])
    def array(k):
        a = h['accessors'][k]
        view = h['bufferViews'][a['bufferView']]
        assert 'byteStride' not in view
        offset = 28+n+view.get('byteOffset',0)+a.get('byteOffset',0)
        width = dict(SCALAR=1,VEC3=3,VEC4=4)[a['type']]
        dtype = {5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
        return np.frombuffer(data,dtype,offset=offset,count=width*a['count']).reshape(-1,width)
    face = h['meshes'][0]['primitives'][0]
    attrs = face['attributes']
    fit(array(attrs['POSITION']),array(face['indices']),array(attrs['JOINTS_0']),array(attrs['WEIGHTS_0']),
        array(attrs['COLOR_0']),array(attrs['NORMAL']),array(attrs['TANGENT']))
    with tempfile.TemporaryDirectory(dir=path.parent) as folder:
        staged = Path(folder)/path.name
        staged.write_bytes(data)
        staged.replace(path)


if __name__=='__main__':
    finish(SOURCE)
