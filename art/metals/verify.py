"""Measure loaded turntable, moving tools and rail joints in the exported GLBs."""
from argparse import ArgumentParser
from importlib.util import module_from_spec,spec_from_file_location
from pathlib import Path
import numpy as np
import json,sys,tempfile

HERE=Path(__file__).resolve().parent
EXPORT=HERE.parents[1]/'assets'/'metals'
STUDY=Path(tempfile.gettempdir())/'lf-art'/'metals'
sys.dont_write_bytecode=True
spec=spec_from_file_location('line',HERE.parent/'industry'/'verify.py')
line=module_from_spec(spec)
spec.loader.exec_module(line)
PAYLOADS=('silica','ilmenite','titanium','glass','valves','lenses')
DEVICES=('smelter','assembler','junction')


def envelope(name,geo,nodes,manifest):
    lo,hi=line.dimensions(geo)
    assert np.isclose(lo[1],0)
    assert max(abs(lo[0]),abs(hi[0]))<=.371
    assert max(abs(lo[2]),abs(hi[2]))<=.533
    assert .774<hi[1]<=1.025
    assert np.array_equal(nodes['Base'],[0,0,0])
    assert np.allclose(nodes['Pickup'],[0,1.025,0])
    assert np.allclose(manifest['mount'],[0,1.35,0])
    if name.endswith('_far'):
        assert sum(map(len,geo.values()))<=760
        assert manifest['mesh']['surfaces']==1
        assert not manifest['mesh']['embedded_1024_png']
    else:
        assert len(manifest['mesh']['embedded_1024_png'])>=4


def device(name,geo,nodes,manifest):
    lo,hi=line.dimensions(geo)
    assert np.isclose(lo[1],0)
    assert np.allclose([lo[0],hi[0]],[-2.5,2.5])
    assert max(abs(hi[2]),abs(lo[2]))<=(2.50001 if name=='junction' else 2.00001)
    assert np.allclose(nodes['RailLeft'],[-2.5,1.05,0])
    assert np.allclose(nodes['RailRight'],[2.5,1.05,0])
    assert np.allclose(nodes['RailStation'],[0,1.05,0])
    assert np.allclose(nodes['LoadPad'],[0,1.35,0])
    assert {'PowerPort','OperatorPanel','StatusLamp'}.issubset(nodes)
    assert set(manifest['motion'])==set(manifest['axes'])
    assert set(manifest['operating_states']).issubset(geo)
    assert set(manifest['axes']).issubset(geo)
    for n,t in geo.items():
        line.track_window(n,t)
    for box in manifest['godot_collision_boxes']:
        centre=np.asarray(box['centre'])
        half=np.asarray(box['size'])*.5
        if centre[1]+half[1]>1.05 and centre[1]-half[1]<2.5:
            assert abs(centre[2])-half[2]>=.65,(name,box)
            if name=='junction' and centre[2]+half[2]>0:
                assert abs(centre[0])-half[0]>=.65,(name,box)


def turnout(geo,nodes):
    assert np.allclose(nodes['RailBranch'],[0,1.05,2.5])
    assert np.allclose(nodes['Turntable'],[0,.693,0])
    assert {'BranchIn','BranchOut','RouteBranch','RouteThrough','RouteLeft'}.issubset(geo)
    for route,axis,sign in [('RouteThrough',0,1),('RouteBranch',2,1),('RouteLeft',0,-1)]:
        points=geo[route].reshape(-1,3)
        assert np.min(points[:,axis]*sign)>1.14
        strips=points[points[:,1]>1.18]
        assert np.min(strips[:,axis]*sign)>1.84
        assert np.min(strips[:,2-axis])<-1 and np.max(strips[:,2-axis])>1
    for name,t in geo.items():
        low=t.min(axis=1)
        high=t.max(axis=1)
        active=((low[:,1]<2.49999)&(high[:,1]>1.05001))
        branch=((low[:,0]<.65)&(high[:,0]>-.65)&(high[:,2]>0))
        assert not np.any(active&branch),(name,'side branch obstructed')
        # Distance from center to each triangle bounding box. The conservative
        # empty cylinder contains a complete rotation at any intermediate angle.
        gap=np.maximum(0,np.maximum(low,-high))
        minimum=np.hypot(gap[:,0],gap[:,2])
        assert not np.any(active&(minimum<1.01)),(name,'rotation obstructed')
    sled,_=line.read('sled')
    xyz=np.concatenate(list(sled.values())).reshape(-1,3)
    radius=np.hypot(xyz[:,0],xyz[:,2]).max()
    assert radius<1.01
    assert np.hypot(.371,.533)<radius
    assert 1.35+1.025<2.50
    rotating=geo['Turntable'].reshape(-1,3)
    assert np.hypot(rotating[:,0],rotating[:,2]).max()<1.383
    fixed=geo['JunctionSaddle'].reshape(-1,3)
    gaps=[]
    for axis,sign in [(0,-1),(0,1),(2,1)]:
        for side in [-1,1]:
            for edge in [-.057,.057]:
                cross=.41*side+edge
                if axis==2:
                    rotor=rotating[:,[2,1,0]]*[-1,1,1]
                else:
                    rotor=rotating
                cuts=[]
                for pts in (rotor,fixed):
                    mask=(np.isclose(pts[:,1],1.05,atol=1.e-6)&
                          np.isclose(pts[:,2-axis],cross,atol=1.e-6)&(pts[:,axis]*sign>0))
                    cuts.append(pts[mask,axis]*sign)
                assert np.isclose(cuts[1].max(),2.5)
                gaps.append(cuts[1].min()-cuts[0].max())
    assert .0119<min(gaps) and max(gaps)<.014,gaps
    print('J01 swept sled radius %.4f m, 12 tread gaps %.5f to %.5f m' %
          (radius,min(gaps),max(gaps)))


def smelter(geo,nodes,manifest):
    centre=nodes['SmelterRotor']
    assert np.allclose(centre,nodes['SmelterBell'])
    ring=geo['SmelterRotor']-centre
    bell=geo['SmelterBell']-centre
    # Project onto the horizontal plane, bounding the bell by its largest radius
    # and the rotor by the nearest box containing each projected triangle.
    gap=np.maximum(0,np.maximum(ring.min(axis=1),-ring.max(axis=1)))
    aperture=np.hypot(gap[:,0],gap[:,2]).min()
    plug=np.hypot(bell[:,:,0],bell[:,:,2]).max()
    # For diagonal facets, a box can extend inside a good circular bore. Bound
    # each triangle instead by its closest point along its central radial axis.
    middle=ring[:,:,[0,2]].mean(axis=1)
    direction=middle/np.linalg.norm(middle,axis=1)[:,None]
    radial=np.sum(ring[:,:,[0,2]]*direction[:,None,:],axis=2).min()
    assert radial>=aperture and radial-plug>.021
    assert manifest['axes']['SmelterBell']['range']==[0,.228]
    print('F01 rotary feed bore minimum radial clearance %.4f m, bell raised to %.4f m' %
          (radial-plug,geo['SmelterBell'][:,:,1].max()+.228))


def lathe(geo,nodes,manifest):
    """Check every cutter position against every chuck and stock phase analytically."""
    centre=nodes['AssemblerSpindle']
    assert np.allclose(centre,nodes['AssemblerBlank'])
    cutter=geo['AssemblerCarriage']-centre
    gap=np.maximum(0,np.maximum(cutter.min(axis=1),-cutter.max(axis=1)))
    radial=np.hypot(gap[:,1],gap[:,2])
    limits=manifest['axes']['AssemblerCarriage']['range']
    assert limits==[-.474,.474]
    lo=cutter[:,:,0].min(axis=1)+limits[0]
    hi=cutter[:,:,0].max(axis=1)+limits[1]
    clearances=[]
    for key in ('AssemblerBlank','AssemblerSpindle'):
        work=geo[key]-centre
        xmin=work[:,:,0].min(axis=1)
        xmax=work[:,:,0].max(axis=1)
        radius=np.hypot(work[:,:,1],work[:,:,2]).max(axis=1)
        margins=[]
        for a,b,c in zip(lo,hi,radial):
            overlap=(xmin<=b)&(xmax>=a)
            if overlap.any():
                margins.append(c-radius[overlap].max())
        assert min(margins)>.008,(key,min(margins))
        clearances.append(min(margins))
    scan=geo['AssemblerScanner'].reshape(-1,3)
    limits=manifest['axes']['AssemblerScanner']['range']
    assert limits==[-1.01,1.01]
    assert np.min(scan[:,1])>2.85
    assert np.max(np.abs(scan[:,0]))+limits[1]<1.35
    print('A02 full cutter sweep minimum stock and chuck gaps %.4f and %.4f m' %
          tuple(clearances))


def validate(model,directory):
    geo,nodes=line.read(model,directory)
    manifest=json.loads((directory/(model+'.json')).read_text())
    assert (directory/(model+'.glb')).stat().st_size==manifest['mesh']['bytes']
    assert set(nodes)==set(manifest['mesh']['nodes'])
    assert set(manifest['godot_markers'])==set(nodes)-set(geo)
    lo,hi=line.dimensions(geo)
    assert np.allclose(np.vstack([lo,hi]),manifest['godot_aabb'],atol=1e-5)
    print(model,manifest['mesh']['triangles'],'triangles',np.round(lo,4),np.round(hi,4))
    if model.removesuffix('_far') in PAYLOADS:
        envelope(model,geo,nodes,manifest)
        return
    device(model,geo,nodes,manifest)
    if model=='junction':
        turnout(geo,nodes)
    elif model=='smelter':
        smelter(geo,nodes,manifest)
    elif model=='assembler':
        lathe(geo,nodes,manifest)


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--asset',nargs='+')
    parser.add_argument('--study',action='store_true')
    args=parser.parse_args()
    models=args.asset or [*PAYLOADS,*(m+'_far' for m in PAYLOADS),*DEVICES]
    for model in models:
        validate(model,STUDY if args.study else EXPORT)
