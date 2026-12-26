"""Read S13, T01 and the two road vehicles directly from their GLB buffers."""
from argparse import ArgumentParser
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import json,sys,tempfile
import numpy as np

HERE=Path(__file__).resolve().parent
STUDY=Path(tempfile.gettempdir())/'lf-art'/'overpass'
OUT=HERE.parents[1]/'assets'/'overpass'
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'freight'),str(HERE.parent/'launchpad')]
from vehicles import Clearance,Vehicle,rig
import route
spec=spec_from_file_location('line',HERE.parent/'industry'/'verify.py')
line=module_from_spec(spec)
spec.loader.exec_module(line)


def box_bounds(box):
    centre=np.array(box['centre'])
    half=np.array(box['size'])*.5
    a,b,c=np.radians(box.get('rotation_degrees',[0.,0.,0.]))
    assert a==b==0.
    co,si=np.cos(c),np.sin(c)
    extent=np.abs([[co,-si,0],[si,co,0],[0,0,1]]) @ half
    return centre-extent,centre+extent


def profile(x):
    """Vector form of the survey, clamped to level rail beyond the couplers."""
    q=np.clip(route.END-np.abs(x),0.,route.RAMP)
    return np.where(q<=2.,1.05+.073*q*q,
           np.where(q<=16.,1.05+.292*(q-1.),5.722-.073*(18.-q)**2))


def above(t):
    """Maximum penetration of a triangle into the curved carrier corridor.

    At fixed X, maximum Y is on an edge. Each edge is linear. Its height
    above the profile can peak at an endpoint, a transition or a stationary
    point on either of the two convex quadratic portions.
    """
    a=t.reshape((-1,3))
    b=np.roll(t,-1,axis=1).reshape((-1,3))
    x,y=a[:,0],a[:,1]
    dx,dy=b[:,0]-x,b[:,1]-y
    peak=(y-profile(x)).max()
    change=np.abs(dx)>1.e-9
    x,y,dx,dy=x[change],y[change],dx[change],dy[change]
    def check(x0):
        nonlocal peak
        u=(x0-x)/dx
        valid=(u>0.)&(u<1.)
        if valid.any():
            peak=max(peak,(y+dy*u-profile(x0))[valid].max())
    for boundary in (-24.,-22.,-8.,-6.,6.,8.,22.,24.):
        check(boundary)
    tangent=dy/dx
    check(np.clip(-24.+tangent/route.GRADE,-24.,-22.))
    check(np.clip(24.+tangent/route.GRADE,22.,24.))
    return peak


def guideway(geo,nodes):
    rail_max=static_max=-10.
    for name,t in geo.items():
        near=(t[:,:,2].min(axis=1)<.65)&(t[:,:,2].max(axis=1)>-.65)
        if not near.any():
            continue
        candidate=t[near]
        rail=np.abs(np.abs(candidate[:,:,2])-route.RACK).max(axis=1)<.0791
        if rail.any():
            rail_max=max(rail_max,above(candidate[rail]))
        if not rail.all():
            static_max=max(static_max,above(candidate[~rail]))
    assert rail_max<.00031,rail_max
    assert static_max<-.031,static_max
    fixed=geo['StaticCrossing']
    pts=fixed.reshape(-1,3)
    pts=pts[abs(abs(pts[:,2])-.41)<.058]
    for seg in ('inbound','span','outbound'):
        for x in route.cuts(seg):
            h=route.height(x)
            record=pts[(abs(pts[:,0]-x)<.00001)&(abs(pts[:,1]-h)<.00001)]
            sides=np.unique(np.round(record[:,2],4))
            assert np.allclose(sides,[-.467,-.353,.353,.467]),(seg,x,sides)
    for wing in ('Inbound','Outbound'):
        p=nodes[wing+'Drum']
        drum=geo[wing+'Drum']-p
        guard=fixed-p
        radius=np.linalg.norm(drum[:,:,:2],axis=2).max()
        edge=guard[(np.abs(guard[:,:,2]).max(axis=1)>1.321)&
                   (abs(guard[:,:,0]).min(axis=1)<.504)&(abs(guard[:,:,1]).min(axis=1)<.504)]
        bore=np.linalg.norm(edge[:,:,:2],axis=2).min()
        # Account for the chord between the vertices of the 24-sided bore.
        assert bore*np.cos(np.pi/24)>radius+.025
    print('Track high error %.2f mm. In-gauge fixtures below steel %.1f mm.'%
          (rail_max*1000.,-static_max*1000.))


def carrier():
    sled,nodes=line.read('sled')
    assert np.allclose(nodes['TrackContact'],[0.,1.05,0.])
    assert np.allclose(nodes['LoadPad'],[0.,1.35,0.])
    for name,k in (('SledFrontRoller',1),('SledRearRoller',-1)):
        assert np.allclose(nodes[name],[0.,route.DATUM+route.TYRE,-k*route.AXLE])
        t=sled[name]-nodes[name]
        r=np.linalg.norm(t[:,:,[1,2]],axis=2)
        d=np.abs(np.abs(t[:,:,0])-route.RACK)
        assert np.isclose(r[d<.057].max(),.0951)
        assert d[r>.096].min()>.072
    body=sled['ShuttleCradle']
    assert abs(body[:,:,0]).max()<.65
    # A bound on departure from the chord uses max |h''| = 0.146.
    # The error at horizontal offset u is at most .073 * |u² − d²|,
    # with d the horizontal half wheelbase. Orthogonal carrier height
    # projects to at least that much vertical separation at fixed X.
    c=np.hypot(1.,route.SLOPE)
    for half,low,high in [(abs(body[:,:,2]).max(),body[:,:,1].min()-1.05,
                            body[:,:,1].max()-1.05),(.533,.30,1.325)]:
        limit=half+high*route.SLOPE/c
        squared=max(route.AXLE**2,limit**2-(route.AXLE/c)**2)
        assert low-.5*route.GRADE*squared>.048
    error=0.
    previous=-1.
    for x in np.linspace(-24.,24.,4801):
        pos,angle,spin=route.pose(x)
        advance=-spin*route.TYRE
        assert advance>previous
        previous=advance
        assert abs(angle)<=np.arctan(route.SLOPE)+1.e-9
        for k in (-1,1):
            t=x+k*route.AXLE*np.cos(angle)
            a=t-route.TYRE*np.sin(angle)
            y=pos[1]+(route.DATUM+route.TYRE)*np.cos(angle)+k*route.AXLE*np.sin(angle)
            m=route.grade(t)
            distance=(y-route.height(t)-m*(a-t))/np.hypot(1.,m)
            error=max(error,abs(distance-route.TYRE))
    assert error<.00024
    for x in np.linspace(-24.,24.,151):
        assert abs(route.coordinate(route.chainage(x))-x)<1.e-7
    print('T01 over %.6f m. Largest wheel-to-tangent error %.2f mm at 10 mm steps.'%
          (route.TRAVEL,error*1000.))


def pedestrian(path):
    if path is None:
        return .52
    from crew_fit import Traverse
    rig=Traverse(path)
    extent=np.zeros(3)
    for clip in ('Walk','Lope'):
        for phase in np.linspace(0,1,10,endpoint=False):
            pose=rig.pose(clip,phase)
            for part in ('Pressure','Gauntlets','Helmet','Overshoes','Rucksack',
                         'SamEVA','InezEVA','NoorEVA'):
                extent=np.maximum(extent,abs(rig.vertices(part,pose)).max(axis=0))
    print('Traverse walk and lope, 20 phases. Half width %.4f m, maximum height %.4f m.'%
          (extent[0],extent[1]))
    assert extent[0]<.55 and extent[1]<2.2
    return extent[0]


def road(geo,nodes,info,path):
    scene=Clearance(geo)
    lo=np.array([-route.ROAD,-.02,-2.06])
    hi=np.array([route.ROAD,route.HEADROOM,2.06])
    scene.clear(lo,hi)
    for box in info['godot_collision_boxes']:
        a,b=box_bounds(box)
        assert ((a>=hi)|(b<=lo)).any(),(box['name'],a,b)
    assert np.linalg.norm(nodes['OperatorPanel']-nodes['OperatorStand']-[0.,1.55,0.])<1.
    scene.clear(nodes['OperatorStand']+[-.41,.052,-.41],nodes['OperatorStand']+[.41,2.1,.41])
    floor=min(t[(abs(t[:,:,0]).min(axis=1)<route.ROAD),:,1].min()
              for t in geo.values() if abs(t[:,:,0]).min()<route.ROAD)
    edge=min(abs(t[t[:,:,1].min(axis=1)<route.HEADROOM,:,0]).min()
             for t in geo.values() if t[:,:,1].min()<route.HEADROOM)
    assert floor>=route.HEADROOM and edge>=route.ROAD
    print('S13 clear width %.4f m, overhead %.4f m.'%(2*edge,floor))
    people=pedestrian(path)
    assert route.PATH+people<route.ROAD-.26
    for rover in (False,True):
        parts,_=Vehicle(rover).pose()
        a,b=line.dimensions(parts)
        half=max(abs(a[0]-rig.LANE_X),abs(b[0]-rig.LANE_X))
        assert route.LANES[0]-half>-route.ROAD+.55
        assert route.LANES[1]-route.LANES[0]-2*half>.61
        assert route.PATH-people-route.LANES[1]-half>.32
        assert b[1]<route.HEADROOM-.85
        print('%s pair at grade. Vehicle gap %.3f m, EVA margin %.3f m, headroom margin %.3f m.'%
              ('S6' if rover else 'H8',route.LANES[1]-route.LANES[0]-2*half,
               route.PATH-people-route.LANES[1]-half,route.HEADROOM-b[1]))


def verify(folder,crew,reference=False):
    info=json.loads((folder/'overpass.json').read_text())
    geo,nodes=line.read('overpass',folder)
    a,b=line.dimensions(geo)
    assert np.allclose([a,b],info['godot_aabb'],atol=1.e-5)
    assert np.isclose(a[0],-24.) and np.isclose(b[0],24.)
    assert a[1]>=-.00001 and a[2]>=-2. and b[2]<=2.
    assert (folder/'overpass.glb').stat().st_size==info['mesh']['bytes']
    assert set(info['godot_markers'])==set(nodes)-set(geo)
    assert set(info['motion'])==set(info['axes'])=={'InboundDrum','OutboundDrum'}
    assert set(info['operating_states']).issubset(geo)
    assert all(np.allclose(nodes[k],p) for k,p in route.PORTS.items())
    kit=[k for part in info['kit'].values() for k in part['nodes']]
    assert set(nodes)-{'StaticCrossing'}<=set(kit) and len(kit)==len(set(kit))
    print('S13',info['mesh']['triangles'],'triangles',len(geo),'meshes')
    if reference:
        import compare
        compare.match(STUDY/'unjoined.glb',folder/'overpass.glb',info)
    road(geo,nodes,info,crew)
    guideway(geo,nodes)
    carrier()


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--study',action='store_true')
    parser.add_argument('--crew',type=Path)
    parser.add_argument('--reference',action='store_true')
    args=parser.parse_args()
    verify(STUDY if args.study else OUT,args.crew,args.reference)
