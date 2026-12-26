"""Find unmodified terrain patches with a clear walk-in from a surveyed route.

Uses the actual binary16 polar surface and rounded survey centre lines.
An optional rock list comes from tests/relics/boulders.gd in a Godot test copy.
"""
from pathlib import Path
from math import atan2,hypot
import argparse,ast,json,zlib
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
TERRAIN=ROOT/'art/terrain'
SPECS={
    'hopper':('Cold Cut',0,(5.,5.),2.11),
    'crawler':('Far Spur',4,(4.,4.),1.63),
    'array':('Switchback Pass',1,(9.,6.),3.77)}
SITES={k.replace('_',' '):np.array([x,z],float) for k,(x,_,z) in
       json.loads((TERRAIN/'relief.json').read_text())['sites'].items()}
def relief():
    return np.concatenate([np.frombuffer(zlib.decompress((ROOT/'assets/terrain'/f'polar_{j}.lfh').read_bytes()),
          dtype='<f2').reshape((-1,6145)) for j in range(4)])
def ground(h,p):
    x,z=np.moveaxis(p,-1,0)+3072.
    i=x.astype(int)
    j=z.astype(int)
    a=x-i
    b=z-j
    return (h[j,i]*(1-a)+h[j,i+1]*a)*(1-b)+(h[j+1,i]*(1-a)+h[j+1,i+1]*a)*b
def routes():
    tree=ast.parse((TERRAIN/'region.py').read_text())
    table=next(node.value for node in ast.walk(tree) if isinstance(node,ast.Assign)
           and any(isinstance(t,ast.Name) and t.id=='corridors' for t in node.targets))
    result=[]
    for line in ast.literal_eval(table):
        pts=np.array([line[0],*line,line[-1]],float)[:,:2]
        curve=[]
        for a,b,c,d in zip(pts,pts[1:],pts[2:],pts[3:]):
            for t in np.arange(9)/9.:
                curve.append(b+.5*t*((c-a)+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a))))
        result.append(np.array([*curve,pts[-1]]))
    return result

def nearest(points,line,seed):
    best=np.full(len(points),1.e8)
    hit=np.zeros_like(points)
    for a,b in zip(line,line[1:]):
        v=b-a
        if np.linalg.norm(seed-a)>440.+np.linalg.norm(v): continue
        projected=a+np.clip((points-a)@v/(v@v),0.,1.)[:,None]*v
        distance=np.linalg.norm(points-projected,axis=1)
        closer=distance<best
        hit[closer]=projected[closer]
        best[closer]=distance[closer]
    return best,hit

def options(h,kind,stones,count):
    name,incoming,(w,d),beacon=SPECS[kind]
    paths=routes()
    origin=SITES[name]
    direction=(paths[2][5] if kind=='array' else paths[incoming][-5])-origin
    direction/=np.linalg.norm(direction)
    offset=np.mgrid[-140:141,-140:141].reshape(2,-1).T
    distance=np.linalg.norm(offset,axis=1)
    points=offset[(distance>=91)&(distance<=139)&((offset@direction)>(0 if kind=='array' else 45))]+origin
    # Keep the wide switchback and every branch open all the way to its edge.
    margin=np.full(len(points),1.e8)
    for j,line in enumerate(paths):
        dist,foot=nearest(points,line,origin)
        margin=np.minimum(margin,dist-(44. if j==2 else 26.))
        if j==incoming: approach=foot
        if j==2 and kind=='array':
            close=dist<np.linalg.norm(approach-points,axis=1)
            approach[close]=foot[close]
    # Also leave direct approaches between neighbouring fields clear.
    for site in ['Landing Bench','Cold Cut','Switchback Pass','Far Spur','Glass Flats']:
        if site!=name:
            dist,_=nearest(points,[origin,SITES[site]],origin)
            margin=np.minimum(margin,dist-14.)
    good=margin>17.+hypot(w,d)*.5
    if len(stones):
        for start in range(0,len(stones),32):
            data=stones[start:start+32]
            delta=points[:,None,:]-data[None,:,:2]
            good&=(np.linalg.norm(delta,axis=2)-data[None,:,2]).min(axis=1)>hypot(w,d)*.5+3.7
    points=points[good]
    approach=approach[good]
    margin=margin[good]
    if not len(points): return []
    vec=approach-points
    length=np.linalg.norm(vec,axis=1)
    forward=vec/length[:,None]
    right=np.stack((-forward[:,1],forward[:,0]),axis=1)
    # Fit the local plane using the whole support footprint, measuring the
    # worst residual in millimetres to favour believable shoe and tread contact.
    u,v=np.meshgrid(np.linspace(-w*.431,w*.431,6),np.linspace(-d*.43,d*.43,5))
    u,v=u.ravel(),v.ravel()
    q=points[:,None,:]+u[None,:,None]*right[:,None,:]+v[None,:,None]*forward[:,None,:]
    height=ground(h,q)
    coeff=np.column_stack([u,v,np.ones_like(v)])
    planes=height@np.linalg.pinv(coeff).T
    error=np.abs(planes@coeff.T-height).max(axis=1)
    grade=np.linalg.norm(planes[:,:2],axis=1)
    walk=np.linspace(0.,1.,58)[None,:]
    along=points[:,None,:]+vec[:,None,:]*walk[:,:,None]
    land=ground(h,along)
    line=(land[:,0:1]+beacon)*(1.-walk)+(land[:,-1:]+1.68)*walk
    clearance=(line-land).min(axis=1)
    slope=np.abs(np.diff(land,axis=1)).max(axis=1)*57./length
    daylight=forward@np.array([.953717,.300706])
    costs=error*24+grade*2.2+slope*2.7+np.abs(length-63.)*.002-daylight*.28
    ranked=np.argsort(costs)
    chosen=[]
    for i in ranked:
        if clearance[i]<.61 or slope[i]>.364 or grade[i]>.225: continue
        p=points[i]
        if any(np.linalg.norm(p-q['xz'])<12 for q in chosen): continue
        if len(stones):
            v=vec[i]
            k=np.clip((stones[:,:2]-p)@v/(v@v),0.,1.)
            offset=np.linalg.norm(stones[:,:2]-(p+k[:,None]*v),axis=1)-stones[:,2]
            if offset.min()<1.48: continue
        yaw=atan2(-forward[i,0],-forward[i,1])
        chosen.append({'xz':p.tolist(),'yaw':round(yaw,6),'height':round(float(land[i,0]),3),
            'field':name,'range_m':round(float(np.linalg.norm(p-origin)),2),'walk_from':np.round(approach[i],2).tolist(),
            'walk_length_m':round(float(length[i]),1),'route_edge_m':round(float(margin[i]),1),
            'slope':round(float(grade[i]),4),'walk_peak':round(float(slope[i]),4),
            'max_residual_mm':round(float(error[i]*1000),1),'sightline_m':round(float(clearance[i]),3)})
        if len(chosen)>=count: break
    return chosen

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--rocks',type=Path)
    parser.add_argument('--count',type=int,default=3)
    args=parser.parse_args()
    stones=json.loads(args.rocks.read_text()) if args.rocks else {}
    h=relief()
    for key,(name,*parts) in SPECS.items():
        print(key)
        for option in options(h,key,np.array(stones.get(name,[])),args.count):
            print(json.dumps(option))
