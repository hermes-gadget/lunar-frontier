"""Check the exported D01 retrofit against the actual depot, hauler and pallets."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
import json,sys,tempfile
import numpy as np

HERE=Path(__file__).resolve().parent
ASSETS=HERE.parents[1]/'assets'
STUDY=Path(tempfile.gettempdir())/'lf-art'/'harbor'
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'meridian'),str(HERE.parent/'freight')]
from gauge import read,quarters
from vehicles import Vehicle,Clearance,overlap,rig
import kinematics as r

EPS=.00001
CARGO={
    'industry':('ore','ice','cassette'),
    'metals':('silica','ilmenite','glass','titanium','valves','lenses'),
    'volatiles':('hydrogen','oxygen','water'),
    'cargo':('dewar','cast','electronics','cable','reservoir','refractory'),
}


def bounds(t):
    return t.min(axis=(0,1)),t.max(axis=(0,1))


def inside(points,lo,hi):
    a,b=bounds(points)
    assert (a>=np.asarray(lo)-EPS).all() and (b<=np.asarray(hi)+EPS).all(),(a,b,lo,hi)


def station(path):
    geometry,nodes,doc=read(path)
    # Depot, pallets and handler use separate untranslated axes per mesh.
    assert all(not {'scale','rotation','matrix','children'}.intersection(node)
               for node in nodes.values())
    placed={k:v+np.array(nodes[k].get('translation',[0.,0.,0.])) for k,v in geometry.items()}
    return geometry,placed,nodes,doc


def empty(t,lo,hi):
    """A swept cuboid must be entirely clear. Split diagonal members if needed."""
    lo,hi=np.asarray(lo)+EPS,np.asarray(hi)-EPS
    for _ in range(4):
        q=t[overlap(t,lo,hi)]
        if not len(q):
            return
        t=quarters(q)
    raise AssertionError(('occupied',lo,hi,bounds(q)))


def envelope(geometry,placed,nodes,doc,info):
    assert info['handling']==json.loads(json.dumps(r.contract()))
    assert set(geometry)==set(info['motion'])|{'Crane','TransferLive'}
    assert set(nodes)==set(geometry)|set(r.SOCKETS)
    assert sum(len(v) for v in geometry.values())==info['mesh']['triangles']<40000
    assert len(doc['images'])>=2
    for name,p in r.SOCKETS.items():
        assert np.allclose(nodes[name]['translation'],p,atol=EPS)
    all_mesh=np.concatenate(list(placed.values()))
    assert np.allclose(bounds(all_mesh),info['godot_aabb'],atol=EPS)
    inside(all_mesh,[-2.49,1.10,-2.0],[2.49,7.,1.87])
    inside(geometry['Spreader'],[-.461,1.043,-.34],[.461,1.304,.34])
    inside(geometry['Lines'],[-.26,-r.SPAN,-.208],[.26,0.,.208])
    trolley=geometry['Trolley']
    inside(trolley,[-.361,-.112,-.435],[.361,.134,.435])
    # The two orange fascia strips flank the guide, above the slide plane.
    raised=trolley[trolley[:,:,1].max(axis=1)>.12751]
    assert np.abs(raised[:,:,2]).min()>.295 and np.abs(geometry['Beam'][:,:,2]).max()<.282
    for key in ('WestJaw','EastJaw'):
        jaw=geometry[key]
        inside(jaw,[-.573,.049,-.284],[.573,1.189,.284])
        # Rubber shoes overlap the 1.064 m pallet rails by at most 3 mm.
        shoe=jaw[jaw[:,:,1].min(axis=1)<1.0]
        assert abs(np.abs(shoe[:,:,0]).min()-r.FINGER-.529)<EPS
    assert placed['ReachA'][:,:,1].min()>placed['ReachB'][:,:,1].max()+.009
    for key in ('ReachA','ReachB'):
        arm=placed[key].copy()
        arm[:,:,0]=abs(arm[:,:,0])
        inside(arm,[1.865,6.049,-1.759],[2.205,6.554,1.704])
    inside(placed['Beam'],[-2.19,5.813,-1.659],[2.19,6.113,-1.09])
    inside(placed['Receipt'],[.229,1.16,-1.827],[1.371,1.23,-.951])
    print('D01 export',info['mesh']['triangles'],'triangles',info['mesh']['surfaces'],'surfaces')


def mounting(placed,depot):
    # StockFrontRight is the sole component removed from the base model.
    dock=Clearance(depot)
    fixed=np.concatenate([placed['Crane'],placed['TransferLive']])
    lower=fixed[fixed[:,:,1].min(axis=1)<2.83]
    upper=fixed[fixed[:,:,1].min(axis=1)>2.83]
    assert len(lower)+len(upper)==len(fixed)
    front=lower[lower[:,:,0].max(axis=1)<1.417]
    post=lower[lower[:,:,0].max(axis=1)>=1.417]
    for obj in (front,post):
        dock.clear(*bounds(obj))
    shoes=upper[upper[:,:,1].min(axis=1)<3.34]
    assert abs(shoes[:,:,1].min()-2.8405)<EPS
    # Separate the bearing faces. The mounting saddles touch two levels
    # of existing plate, spanning the roof lifting loops.
    for sign in (-1,1):
        side=shoes[(sign*shoes[:,:,0]).min(axis=1)>0.]
        sill=side[(sign*side[:,:,0]).min(axis=1)>2.315]
        roof=side[(sign*side[:,:,0]).min(axis=1)<=2.315]
        for group in (sill,roof):
            a,b=bounds(group)
            dock.clear(a+[0.,EPS,0.],b)
        for z in (-1.163,1.163):
            for x,y in [(2.378,2.8405),(2.263,2.9375)]:
                p=np.array([sign*x,y,z])
                assert dock.query(p-.001,p+.001)
    assert max(t[:,:,1].max() for t in depot.values())<3.337
    # Empty upper guide channels, fully extended to the outer truck slot.
    for x in (-1,1):
        a,b=sorted((x*1.865,x*2.205))
        empty(fixed,[a,6.049,-4.961],[b,6.554,1.704])
    empty(fixed,[-2.19,5.813,-4.86],[2.19,6.113,-1.09])
    # Transverse crossbeam stop and trolley shoe/race contact plane.
    stop=placed['Beam'][placed['Beam'][:,:,1].min(axis=1)<5.8524]
    assert np.abs(stop[:,:,0]).min()>max(abs(v) for v in r.BAYS)+.362
    # Front panel cable approach, status lamp and controls remain accessible.
    for x,y in [(-1.839,1.05),(1.839,1.05),(0.,2.692)]:
        empty(fixed,[x-.141,y-.135,-2.91],[x+.141,y+.135,-1.90])
    print('Roof saddles seated, stock frame and cable approaches clear')


def receipt(geo,placed,depot):
    fixed=placed['Crane']
    dock=Clearance(depot)
    dock.clear([.225,1.107,-3.215],[1.375,2.425,-.858])
    # The shutter is fully open before the empty tray moves. Its top return
    # occupies the space above the receiving shelf and its backstop.
    leaves=[geo['Shutter%02d'%i] for i in range(r.SLATS)]
    for item in leaves:
        inside(item,[-.565,-.048,-.012],[.565,.048,.012])
    for i,leaf in enumerate(leaves):
        for u in np.linspace(0.,1.,17):
            pos,angle=r.slat(i,u)
            c,s=np.cos(angle),np.sin(angle)
            world=leaf@np.array([[1.,0.,0.],[0.,c,s],[0.,-s,c]])+pos
            inside(world,[.235,1.107,-1.974],[1.365,2.392,-.859])
            if u==1.:
                assert world[:,:,1].min()>r.PAD_Y+1.025+.047
    empty(fixed,[.234,1.107,-1.974],[1.366,2.244,-1.944])
    empty(fixed,[.234,2.24,-1.974],[1.366,2.391,-1.77])
    empty(fixed,[.234,2.36,-1.78],[1.366,2.391,-.859])
    empty(fixed,[.267,1.197,-3.135],[1.333,2.222,-1.002])
    assert r.pose(0,1,.841)['head'][1] > r.PAD_Y+1.025+.2
    for k in ('DrawerA','DrawerB','Receipt'):
        a,b=bounds(placed[k])
        a+=r.offsets(r.pose(1,1,.82))[k]
        assert a[0]>=.229 and b[0]<=1.371 and a[1]>=1.124 and b[1]<=1.231
        assert a[2]>=-3.215 and b[2]<=-.91
    count=0
    for family,names in CARGO.items():
        for id in names:
            _,load,_,_=station(ASSETS/family/(id+'.glb'))
            t=np.concatenate(list(load.values()))
            inside(t,[-.371,0.,-.532],[.371,1.025,.532])
            assert t[:,:,1].min()<EPS and t[:,:,2].max()>.529 and t[:,:,2].min()<-.529
            count+=1
    print(count,'cargo envelopes fit the shutter, tray and spreader')


def check_arm(placed):
    # Each traverse is monotone on a straight segment. Bound whole subsegments,
    # rather than testing one point per frame, to cover the two front pillars.
    fixed=Clearance({'frame':placed['Crane']})
    for side in (-1,1):
        for slot in range(9):
            tx,_,tz=r.truck(slot,side)
            a,b,c=(np.array([x,z]) for x,z in ((r.PAD_X,r.PARK_Z),
                   (tx,tz),(r.PAD_X,r.PICK_Z)))
            for start,end in ((a,b),(b,c),(c,a)):
                points=np.linspace(start,end,9)
                for u,v in zip(points,points[1:]):
                    x0,z0=np.minimum(u,v)-[.573,.435]
                    x1,z1=np.maximum(u,v)+[.573,.435]
                    fixed.clear([x0,3.99,z0],[x1,5.861,z1])
                    assert x0>=-2.5 and x1<=2.5 and z0>=-7.85 and z1<=2.
            assert r.pose(slot,side,.236)['head'][1]>4.063
            assert r.pose(slot,side,.438)['head'][1]>=r.CRUISE-EPS
            assert r.pose(slot,side,.902)['head'][1]>3.99
            assert np.allclose(r.pose(slot,side,r.HANDOVER)['payload'],r.truck(slot,side))
            assert np.allclose(r.pose(slot,side,r.LAND)['payload'],r.PRESENT)
            assert r.pose(slot,side,.639)['table']==0.
    # The safety union covers the strip, the stowed hoist, the entire shutter
    # and both asymmetric tips outside the side of the truck.
    outer,roof,door,left,right=[(np.array(p),np.add(p,size)) for p,size in r.ZONES]
    for key,lo,hi in [(outer,[-2.41,0.,-7.8],[2.41,6.58,-1.838]),
                      (roof,[-2.41,3.99,-1.838],[2.41,6.58,1.704]),
                      (door,[.225,1.107,-1.974],[1.375,2.425,-.858]),
                      (left,[-1.9,0.,-8.8],[-1.59,1.71,-7.84]),
                      (right,[1.59,0.,-8.8],[1.90,1.71,-7.84])]:
        inside(np.asarray([[lo,hi]]),*key)
    print('Head, cable and return travel clear in both directions')


def hauler(depot):
    vehicle=Vehicle(False)
    rig.LANE_X=0.
    def pose(side,bay):
        rig.SLIDE=side*r.STROKE
        parts,pivots=vehicle.pose(bay)
        def world(t):
            return t[...,[2,1,0]]*[-side,1,side]+[0.,0.,r.DOCK_Z]
        return {k:world(v) for k,v in parts.items()},{k:world(v) for k,v in pivots.items()}
    front=min(t[:,:,2].min() for t in depot.values())
    gap=float('inf')
    for side in (-1,1):
        rest,_=pose(side,0)
        Clearance(rest).clear([.225,1.10,-3.215],[1.375,5.88,-.858])
        del rest
        for bay in (1,2,3):
            model,anchors=pose(side,bay)
            carrier=Clearance(model)
            # Horizontal drawer travel is below even a lowered H8 table.
            carrier.clear([.225,1.103,-3.215],[1.375,1.235,-.858])
            for k,t in model.items():
                if k.startswith(('JackHousing_', 'Actuator1_', 'Actuator2_', 'Pad_')):
                    x,y,z=t.reshape(-1,3).T
                    assert np.min(abs(x))>1.59 and np.max(abs(x))<1.90
                    assert min(z)>-8.8 and max(z)<-2.8 and min(y)>-EPS and max(y)<1.71
                if k.startswith(('LiftTable_','Extension_','Transfer_','CargoInterface_',
                                 'Cradle_','LockJaw_','Pod_','Manifest_')):
                    a,b=bounds(t)
                    assert a[1]>1.44 and b[1]+.268<3.4
                    assert a[0]>-2.41 and b[0]<2.41 and a[2]>-7.8
                assert t[:,:,1].max()<3.953
                gap=min(gap,front-t[:,:,2].max())
            for i in range(3*(bay-1),3*bay):
                pick=r.truck(i,side)
                x,_,z=pick
                assert np.allclose(anchors['Cargo_%02d'%(i+1)],pick,atol=EPS)
                # Leave the selected pallet socket and its locating studs in
                # place. Shoes close above those studs, beside the cassette.
                carrier.clear([x-.573,2.109,z-.389],[x+.573,5.375,z+.389],
                              ('Pod_%02d'%(i+1),'Manifest_%02d'%(i+1)))
                assert carrier.query([x-.53,2.13,z-.37],[x+.53,3.,z+.37])
            del model,carrier
    assert gap>.112
    print('18 H8 pickup corridors clear. Depot-to-carriage minimum %.1f mm'%(1000.*gap))


def verify(source):
    path=source/'handler.glb'
    info=json.loads(path.with_suffix('.json').read_text())
    assert sha256(path.read_bytes()).hexdigest()==info['sha256']
    geo,placed,nodes,doc=station(path)
    _,depot,_,_=station(ASSETS/'works'/'depot.glb')
    del depot['StockFrontRight']
    envelope(geo,placed,nodes,doc,info)
    mounting(placed,depot)
    receipt(geo,placed,depot)
    check_arm(placed)
    hauler(depot)


if __name__=='__main__':
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    args=p.parse_args()
    verify(STUDY if args.study else ASSETS/'harbor')
