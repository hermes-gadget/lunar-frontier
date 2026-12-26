"""Check the exported GLBs in runtime coordinates. Needs numpy or Blender's Python.

A small GLB 2 reader shares no spatial code with the authoring tools. Tests use
the actual indexed vertices and unparented nodes in the exported binary. No
engine is launched or imported here. All geometry checks are metre based.
"""
from pathlib import Path
from argparse import ArgumentParser
import sys, json, struct, tempfile
import numpy as np

HERE=Path(__file__).resolve().parent
TEMP=Path(tempfile.gettempdir())/'lf-art'/'habitat'
RUNTIME=HERE.parents[1]/'assets'/'habitat'
COMPONENTS={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
FORMATS={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}


def glb(path):
    raw=path.read_bytes()
    magic,version,size,length,fmt=struct.unpack_from('<4sIII4s',raw)
    assert magic==b'glTF' and version==2 and len(raw)==size and fmt==b'JSON'
    doc=json.loads(raw[20:20+length])
    blen,fmt=struct.unpack_from('<I4s',raw,20+length)
    assert fmt==b'BIN\0' and blen+28+length==size
    payload=memoryview(raw)[length+28:]
    def view(index):
        v=doc['bufferViews'][index]
        start=v.get('byteOffset',0)
        return v,payload[start:start+v['byteLength']]
    def data(index):
        a=doc['accessors'][index]
        v,b=view(a['bufferView'])
        dtype=np.dtype(FORMATS[a['componentType']])
        n=COMPONENTS[a['type']]
        return np.ndarray((a['count'],n),dtype=dtype,buffer=b,offset=a.get('byteOffset',0),
                          strides=(v.get('byteStride',n*dtype.itemsize),dtype.itemsize))
    manifest=json.loads(path.with_suffix('.json').read_text())
    assert size==manifest['mesh']['bytes']
    for item in doc['images']:
        v,b=view(item['bufferView'])
        assert b[:8]==b'\x89PNG\r\n\x1a\n'
        assert struct.unpack_from('>II',b,16)==(1024,1024)
    assert len(doc['images'])==8
    colors={}
    for m in doc['materials']:
        name=m['name']
        pbr=m['pbrMetallicRoughness']
        rgba=pbr['baseColorFactor']
        assert all(0<=c<=1 for c in rgba) and min(rgba[:3])<1
        colors[name]=rgba
        if 'normalTexture' in m:
            assert 'metallicRoughnessTexture' in pbr
        if name=='Hearth_pane':
            assert m['alphaMode']=='BLEND' and m['doubleSided'] and .1<rgba[3]<.3
    assert colors['Hearth_shell'][0]>.5 and colors['Hearth_graphite'][0]<.1
    assert colors['Hearth_bay'][0]>.6 and colors['Hearth_bay'][2]<.1
    atlas={}
    trinum=0
    invalid=0
    unwrapped=0
    for obj in doc['nodes']:
        assert not {'scale','rotation','matrix','children'}.intersection(obj)
        name=obj['name']
        xyz=np.asarray(obj.get('translation',[0,0,0]),dtype=np.float32)
        if 'mesh' not in obj:
            assert np.allclose(manifest['godot_markers'][name],xyz)
            continue
        triangles=[]
        for batch in doc['meshes'][obj['mesh']]['primitives']:
            attr=batch['attributes']
            pts=data(attr['POSITION'])
            normal=data(attr['NORMAL'])
            tangent=data(attr['TANGENT'])
            uv=data(attr['TEXCOORD_0'])
            for channel in (pts,normal,tangent,uv):
                assert len(channel)==len(pts) and np.isfinite(channel).all()
            assert np.allclose(np.linalg.norm(normal,axis=1),1.,atol=1e-3),name
            assert np.allclose(np.abs(tangent[:,3]),1.,atol=1e-4)
            idx=data(batch['indices']).reshape(-1,3)
            tris=pts[idx]+xyz
            a,b,c=tris.transpose(1,0,2)
            invalid+=np.count_nonzero(np.linalg.norm(np.cross(b-a,c-a),axis=1)<1e-11)
            u,v,w=uv[idx].transpose(1,0,2)
            area=(w[:,0]-u[:,0])*(v[:,1]-u[:,1])-(w[:,1]-u[:,1])*(v[:,0]-u[:,0])
            unwrapped+=np.count_nonzero(np.abs(area)<1e-12)
            trinum+=len(tris)
            if doc['materials'][batch['material']]['name']!='Hearth_pane':
                triangles.append(tris)
        atlas[name]=np.concatenate(triangles)
        for end in ('HabFront','HabRear','LockOuter'):
            if name in (end+'L',end+'R'):
                sign=-1 if name.endswith('L') else 1
                z={'HabFront':-4.748,'HabRear':4.748,'LockOuter':-1.551}[end]
                assert np.allclose(xyz,(sign*.472,2.035,z))
    assert trinum==manifest['mesh']['triangles']
    assert not invalid and not unwrapped,(invalid,unwrapped)
    print(path.name,trinum,'triangles,',invalid,'zero areas,',unwrapped,'collapsed UVs')
    return atlas


class Model:
    def __init__(self,directory):
        self.meshes=glb(directory/'habitat.glb')
        self.meshes.update({name:tris-np.array([0,0,6.8],dtype=np.float32)
                            for name,tris in glb(directory/'airlock.glb').items()})
        for name in ('LockerInez','LockerSam','LockerNoor','HabSurveyDisplay'):
            assert name in self.meshes,name
        for door in ('HabFront','HabRear','LockOuter'):
            for suffix in ('L','R','DialInside','DialOutside'):
                assert door+suffix in self.meshes
        self.parts={}

    def pose(self,opened):
        self.parts.clear()
        for name,tris in self.meshes.items():
            if opened and name[:-1] in ('HabFront','HabRear','LockOuter'):
                tris=tris.copy()
                tris[:,:,0]+=(-1 if name[-1]=='L' else 1)
            self.parts[name]=(tris,tris.min(axis=1),tris.max(axis=1))

    def cast(self,x,y,z,axis,lo,hi):
        """Finite two-sided ray along one positive axis. Glass is filtered above."""
        pos=(x,y,z)
        i,j=(axis+1)%3,(axis+2)%3
        hits=[]
        for name,(tris,mn,mx) in self.parts.items():
            mask=((mn[:,i]<=pos[i])&(mx[:,i]>=pos[i])&(mn[:,j]<=pos[j])&(mx[:,j]>=pos[j])
                  &(mn[:,axis]<=hi)&(mx[:,axis]>=lo))
            if not np.any(mask):
                continue
            a,b,c=tris[mask].astype('float64').transpose(1,0,2)
            b,c=b-a,c-a
            dx,dy=pos[i]-a[:,i],pos[j]-a[:,j]
            den=b[:,i]*c[:,j]-b[:,j]*c[:,i]
            good=abs(den)>1e-12
            den=np.where(good,den,1)
            u=(dx*c[:,j]-dy*c[:,i])/den
            v=(b[:,i]*dy-b[:,j]*dx)/den
            t=a[:,axis]+u*b[:,axis]+v*c[:,axis]
            hit=good&(u>=-1e-5)&(v>=-1e-5)&(u+v<=1.00001)&(t>=lo)&(t<=hi)
            if hit.any():
                hits.append((name,float(t[hit].max())))
        return hits

    def inspect(self):
        self.pose(False)
        for x,leaf in [(-.32,'L'),(.32,'R')]:
            hits=self.cast(x,1.66,0,2,-8.75,5.18)
            assert all(any(name==door+leaf for name,d in hits)
                       for door in ('HabFront','HabRear','LockOuter')),hits
        self.pose(True)
        for x in (-.777,-.51,0,.51,.777):
            for y in (.958,1.181,1.96,2.475,3.017):
                hits=self.cast(x,y,0,2,-8.65,5.13)
                assert not hits,(x,y,'open aisle blocked',hits)
        for s in [-1,1]:
            for z in (-1.17,1.17,-6.8+.151+.27*s):
                hits=self.cast(0,2.447,z,0,*sorted((0,s*3.91)))
                assert not hits,('sightline blocked',s,z,hits)
        error=0
        for z in (-12.43,-11.91,-11.1,-10.26,-9.57,-8.72):
            y=(12.60+z)*.225
            for x in (-.62,.012,.62):
                hits=self.cast(x,0,z,1,-.2,2.1)
                floor=max(d for name,d in hits if name=='LockRamp')
                error=max(error,abs(floor-y))
        assert error<.043,error
        print('Verified six closed leaf intersections and 25 open corridor rays.')
        print('Verified six window sightlines and 18 ramp samples. Peak ramp error %.4f m'%error)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    command=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else sys.argv[1:]
    args=p.parse_args(command)
    Model(TEMP if args.study else RUNTIME).inspect()
