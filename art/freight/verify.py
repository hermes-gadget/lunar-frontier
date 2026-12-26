"""Geometric acceptance checks for the published P09 and A04 GLBs."""
from argparse import ArgumentParser
from importlib.util import module_from_spec,spec_from_file_location
from pathlib import Path
import sys,json,tempfile
import numpy as np

HERE=Path(__file__).resolve().parent
OUT=HERE.parents[1]/'assets'/'freight'
STUDY=Path(tempfile.gettempdir())/'lf-art'/'freight'
sys.dont_write_bytecode=True
sys.path.insert(0,str(HERE))
import rig
from vehicles import Vehicle,Clearance
spec=spec_from_file_location('line',HERE.parent/'industry'/'verify.py')
line=module_from_spec(spec)
spec.loader.exec_module(line)


def rotational_clearance(key,geo,nodes):
    """For every axial slice, test a complete rotation against fixed triangles.

    The radius of any rotating triangle is bounded by its most distant vertex.
    Each fixed triangle is bounded on the outside of a supporting plane through
    its innermost projection and on the outside of its triangle bounding box.
    The stronger lower bound applies. Three millimetres of extra axial padding
    covers the use of short parallel guards very close to the impeller.
    """
    pivot=nodes[key]
    moving=geo[key]-pivot
    lo=moving[:,:,2].min(axis=1)
    hi=moving[:,:,2].max(axis=1)
    radius=np.hypot(moving[:,:,0],moving[:,:,1]).max(axis=1)
    nearest=.03
    for name,tris in geo.items():
        if name==key:
            continue
        t=tris-pivot
        a=t[:,:,2].min(axis=1)-.003
        b=t[:,:,2].max(axis=1)+.003
        axial=(a<=hi.max())&(b>=lo.min())
        if not axial.any():
            continue
        a,b,t=a[axial],b[axial],t[axial,:,:2]
        center=t.mean(axis=1)
        lengths=np.maximum(np.linalg.norm(center,axis=1),1e-12)
        direction=center/lengths[:,None]
        support=(t*direction[:,None,:]).sum(axis=2).min(axis=1)
        bounds=np.maximum(0,np.maximum(t.min(axis=1),-t.max(axis=1)))
        limit=np.maximum(support,np.linalg.norm(bounds,axis=1))
        for i in np.flatnonzero(limit<radius.max()+nearest):
            section=(hi>=a[i])&(lo<=b[i])
            if section.any():
                clearance=limit[i]-radius[section].max()
                assert clearance>.004,(key,name,clearance)
                nearest=min(nearest,clearance)
    print(key,'radial clearance over full turn >= %.5f m'%nearest)


def cold(geo,nodes,info):
    lo,hi=line.dimensions(geo)
    assert np.allclose([lo[0],hi[0]],[-2.5,2.5])
    assert max(abs(lo[2]),abs(hi[2]))<=2.00001
    assert np.allclose(nodes['RailLeft'],[-2.5,1.05,0])
    assert np.allclose(nodes['RailRight'],[2.5,1.05,0])
    assert np.allclose(nodes['RailStation'],[0,1.05,0])
    assert np.allclose(nodes['LoadPad'],[0,1.35,0])
    assert {'ColdHydrogen','ColdOxygen','ColdStatus','ColdPulse'}.issubset(geo)
    for name,t in geo.items():
        line.track_window(name,t)
    for box in info['godot_collision_boxes']:
        p=np.asarray(box['centre'])
        half=np.asarray(box['size'])*.5
        if p[1]+half[1]>1.05 and p[1]-half[1]<2.5:
            assert abs(p[2])-half[2]>=.65
    for key in ('ColdImpeller','ColdBooster'):
        rotational_clearance(key,geo,nodes)


def vehicle_check(rover):
    """Confirm stowed lane clearance and cargo access for each presented table."""
    model=Vehicle(rover)
    stowed,anchors=model.pose()
    low,high=line.dimensions(stowed)
    assert low[0]>-3.39 and high[0]<.99
    assert high[1]<4.16
    print(model.path.stem,'stowed',np.round(low,4),np.round(high,4))
    del stowed
    for row in ([0] if rover else [1,2,3]):
        first=(row-1)*3
        skip=range(first+1,first+4)
        posed,anchors=model.pose(row,skip)
        scene=Clearance(posed)
        if rover:
            cargo=[(anchors['CargoAnchor'],rig.ROVER)]
        else:
            assert max(t[:,:,0].max() for t in posed.values())<=4.082
            assert min(t[:,:,0].min() for t in posed.values())>=-4.186
            cargo=[(anchors['Cargo_%02d'%i],rig.TRUCK_SLOTS[i-1]) for i in skip]
        for p,declared in cargo:
            assert np.allclose(p,declared),(p,declared)
            # The truck has locating pegs at the corners, 31.2 mm above the
            # nominal underside. Check the entire cargo envelope above them.
            scene.clear(p+[-.371,.032,-.533],p+[.371,5,.533])
            # The reusable cargo skids clear the pegs on both sides.
            for k in [-1,1]:
                scene.clear(p+[.232*k-.0895,.0001,-.519],p+[.232*k+.0895,.041,.519])
            # Check the broad guard and the thinner short-end jaws separately.
            scene.clear(p+[-.405,.211,-.645],p+[.405,5,.645])
            scene.clear(p+[-.308,.058,-.566],p+[.308,.212,.566])
        print('Clear vertical pickup',row,len(cargo),'positions')


def rig_check(geo,nodes):
    home=np.array(rig.HOME)
    for key in ('DispatchFront','DispatchRear','DispatchSpreader'):
        assert np.allclose(nodes[key],home)
    lines=geo['DispatchLines']
    assert np.isclose(lines[:,:,1].min(),rig.CABLE_BASE)
    assert np.isclose(lines[:,:,1].max(),rig.CABLE_TOP)
    assert np.isclose(nodes['DispatchLines'][1],rig.CABLE_TOP)
    assert np.min(geo['DispatchSpreader'][:,:,1])-home[1]>1.033
    # Verify vertical alignment and the extremal states of the sliding shoes.
    for target in [rig.HOME,rig.RAIL,rig.ROVER,*rig.TRUCK_SLOTS]:
        for grip in [0.,1.]:
            offsets,scale=rig.pose(target,grip)
            end=rig.CABLE_TOP-(rig.CABLE_TOP-lines[:,:,1].min())*scale
            assert np.isclose(end,target[1]+1.295)
            delta=np.asarray(target)-home
            assert np.allclose(offsets['DispatchSpreader'],delta)
            assert np.allclose(offsets['DispatchLines'],[delta[0],0,delta[2]])
            assert np.allclose(offsets['DispatchBridge'],[0,0,delta[2]])
            for key in ('DispatchFront','DispatchRear'):
                t=geo[key]+offsets[key]-target
                mask=t[:,:,1].min(axis=1)<=1.025
                assert np.min(np.abs(t[mask,:,2]))>=.533,(key,'skid contact')
                low=t[:,:,1].min(axis=1)<.211
                assert np.max(np.abs(t[low,:,0]))<.308,(key,'sled guide')
                assert np.max(np.abs(t[low,:,2]))<.566,(key,'sled stop')
                assert np.max(np.abs(t[:,:,0]))<.405
                assert np.max(np.abs(t[:,:,2]))<.645
    # Side by side with a sealed Tern pod 0.771 m wide.
    assert .405+.771*.5<.873
    print('A04 spreader and reeving clear at rail, cruise, nine H8 slots and S6')


def dispatch(geo,nodes,info):
    lo,hi=line.dimensions(geo)
    assert lo[0]>=-4.50001 and hi[0]<=4.50001
    assert np.allclose([lo[2],hi[2]],[-6,6])
    for key,p in rig.SOCKETS.items():
        assert np.allclose(nodes[key],p),key
    assert {'DispatchGuide','DispatchActive','DispatchStatus'}.issubset(geo)
    assert set(info['axes'])==set(rig.pose()[0])
    scene=Clearance({key:t for key,t in geo.items() if key not in info['axes']})
    # 16 mm excludes the visual hardstanding and paint. Both vehicles drive
    # along the full length of this rectangle with the table and jacks stowed.
    scene.clear([-3.39,.016,-6.1],[.99,4.16,6.1])
    scene.clear([2.83,1.05001,-6.1],[4.13,2.5,6.1])
    scene.clear([-4.188,.016,-2.04],[1.84,1.75,2.04])
    scene.clear([.926,1.721,-2.421],[4.10,3.38,2.421])
    scene.clear([-3.912,.019,-1.436],[-3.20,2.11,-.419])
    # The complete rectangular work area is clear at transfer height.
    scene.clear([-1.606,4.22,-5.126],[3.886,5.562,2.426])
    # RoverCargo and TransitBase are the opposite corners of the work area.
    # Include the upper carriage, the bridge running on the outside rails and
    # the full height of the telescoping cable runs at every intermediate X/Z.
    offsets,_=rig.pose(rig.ROVER)
    for name in ('DispatchBridge','DispatchHoist','DispatchSpreader','DispatchLines'):
        t=geo[name]
        a=t.min(axis=(0,1))+np.minimum(0,offsets[name])
        b=t.max(axis=(0,1))+np.maximum(0,offsets[name])
        if name=='DispatchLines':
            a[1]=rig.ROVER[1]+1.295
        scene.clear(a,b)
    for target in (rig.RAIL,rig.ROVER,*rig.TRUCK_SLOTS):
        p=np.array(target)
        scene.clear(p+[-.405,.057,-.645],p+[.405,5.56-p[1],.645])
    for box in info['godot_collision_boxes']:
        p=np.asarray(box['centre'])
        half=np.asarray(box['size'])*.5
        if p[1]-half[1]<4.16:
            assert p[0]+half[0]<=-3.39 or p[0]-half[0]>=.99,box
    sled,_=line.read('sled')
    host=Clearance(sled)
    # The sled has contact pads and raised registration marks up to 3 mm
    # above LoadPad. This is the compliant pallet interface.
    host.clear([-.371,1.3531,-.533],[.371,3.2,.533])
    host.clear([-.308,1.408,-.566],[.308,2.3,.566])
    host.clear([-.405,1.561,-.645],[.405,2.3,.645])
    rig_check(geo,nodes)
    vehicle_check(True)
    vehicle_check(False)


def validate(model,folder):
    geo,nodes=line.read(model,folder)
    info=json.loads((folder/(model+'.json')).read_text())
    assert (folder/(model+'.glb')).stat().st_size==info['mesh']['bytes']
    assert set(nodes)==set(info['mesh']['nodes'])
    assert set(info['godot_markers'])==set(nodes)-set(geo)
    assert set(info['motion'])==set(info['axes'])
    assert set(info['axes']).issubset(geo)
    assert set(info['operating_states']).issubset(geo)
    assert {'PowerPort','OperatorPanel','StatusLamp'}.issubset(nodes)
    lo,hi=line.dimensions(geo)
    assert np.isclose(lo[1],0)
    assert np.allclose(np.vstack([lo,hi]),info['godot_aabb'],atol=1e-5)
    print(model,info['mesh']['triangles'],'triangles',np.round(lo,4),np.round(hi,4))
    if model=='cold':
        cold(geo,nodes,info)
    else:
        dispatch(geo,nodes,info)


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--study',action='store_true')
    parser.add_argument('--asset',choices=['cold','dispatch'],nargs='+',default=['cold','dispatch'])
    args=parser.parse_args()
    for name in args.asset:
        validate(name,STUDY if args.study else OUT)
