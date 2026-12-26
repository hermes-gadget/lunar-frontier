"""Inspect the actual weighted suit mesh against the fixture floors and cabin radius."""
import os, sys, subprocess, struct, json, math
from pathlib import Path
os.environ['OPENBLAS_NUM_THREADS']='1'
import numpy as np
ROOT=Path(__file__).resolve().parents[2]
packet=(ROOT/'assets/hands/boots.glb').read_bytes()
size=struct.unpack_from('<I',packet,12)[0]
head=json.loads(packet[20:size+20])
buf=packet[28+size:]
keys=[head['nodes'][i]['name'] for i in head['skins'][0]['joints']]


def values(i):
    a=head['accessors'][i]
    view=head['bufferViews'][a['bufferView']]
    width={'VEC3':3,'VEC4':4}[a['type']]
    fmt={5121:'<B',5123:'<H',5126:'<f4'}[a['componentType']]
    offset=view['byteOffset']+a.get('byteOffset',0)
    v=np.frombuffer(buf,fmt,a['count']*width,offset=offset).reshape((-1,width))
    return v/np.iinfo(v.dtype).max if a.get('normalized') else v


def attributes(k):
    return np.concatenate([values(p['attributes'][k]) for p in head['meshes'][0]['primitives']])


def describe(p):
    return str(tuple(round(float(v),4) for v in p))


def inspect(output):
    xyz=attributes('POSITION')
    xyzw=np.concatenate([xyz,np.ones((len(xyz),1),dtype=np.float32)],axis=1)
    skin=attributes('JOINTS_0')
    w=attributes('WEIGHTS_0')
    rows=[]
    for i,k in enumerate(keys):
        points,idx=np.where((skin==i)&(w>0.))
        rows.append((k,points,(xyzw[points]*w[points,idx,None]).astype(np.float32)))
    lo=10.
    hi=0.
    count=0
    first=180.
    spans={'boots':(0.,.29),'shin':(.29,.412),'guard':(.412,.632),'lap':(.632,.947),'belt':(.947,1.6)}
    subset={k:np.flatnonzero((xyz[:,1]>=a)&(xyz[:,1]<b)) for k,(a,b) in spans.items()}
    by_zone={k:(0.,'') for k in spans}
    widest={}
    deepest={}
    for line in output.splitlines():
        if not line.startswith('SKIN '): continue
        count+=1
        state,pose=json.loads(line[5:])
        dx,dy,dz,yaw,stride,air,eye,slope=state
        points=np.zeros_like(xyz)
        for key,idx,local in rows:
            mat=np.asarray(pose[key],dtype=np.float32).reshape((4,3))
            points[idx]+=local@mat
        x,y,z=points.T
        radial=np.sqrt(x*x+z*z)
        first=min(first,float(np.rad2deg(np.arctan2(eye-y,-z)).min()))
        w_z=dz+z*math.cos(yaw)-x*math.sin(yaw)
        floor=0.
        if abs(dx)<1.: floor=np.clip((w_z+12.6)/3.,0.,2.4)
        elif abs(dx-23.)<1.: floor=.9
        elif dx>28.: floor=3.+(w_z+5.)*slope
        gap=y+dy-floor
        top=float(radial.max())
        foot=float(gap.min())
        for k,indices in subset.items():
            j=int(indices[np.argmax(radial[indices])])
            if radial[j]>by_zone[k][0]: by_zone[k]=(round(float(radial[j]),5),describe(xyz[j]),describe(points[j]),describe(state))
        if top>hi:
            j=int(radial.argmax())
            widest={'at':describe(state),'posed':describe(points[j]),'rest':describe(xyz[j])}
            hi=top
        if foot<lo:
            j=int(gap.argmin())
            deepest={'at':describe(state),'posed':describe(points[j]),'rest':describe(xyz[j])}
            lo=foot
    print(len(xyz),'weighted vertices',count,'poses')
    print('Maximum radial extent in mm', {k:round(row[0]*1000,1) for k,row in by_zone.items()})
    print('Widest point %.2f mm / 341 mm capsule'%(hi*1000))
    print('First appears at %.2f° down'%first)
    print('Minimum floor gap %.2f mm'%(lo*1000))
    assert count>(1500 if '--dense' in sys.argv else 200)
    assert hi<=.341,widest
    assert lo>=-.0001,deepest
    assert first>59.,'Activation must precede the first visible triangle'


result=subprocess.run([str(ROOT/'tools/lf'),'--headless','--fixed-fps','60','--single-threaded-scene',
    '--disable-render-loop','--quit-after','2400','-s','tests/boots/surface.gd','--',*sys.argv[1:]],cwd=ROOT,timeout=60,text=True,capture_output=True)
if result.returncode:
    print(result.stderr[-950:],file=sys.stderr)
    raise SystemExit(result.returncode)
inspect(result.stdout)
