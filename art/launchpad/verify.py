"""Read the finished GLB buffers and test clearances in local Godot coordinates."""
from argparse import ArgumentParser
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import json,sys,tempfile,struct
import numpy as np

HERE=Path(__file__).resolve().parent
STUDY=Path(tempfile.gettempdir())/'lf-art'/'launchpad'
OUT=HERE.parents[1]/'assets'/'launchpad'
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'freight')]
from vehicles import Clearance,Vehicle
import flight
spec=spec_from_file_location('line',HERE.parent/'industry'/'verify.py')
line=module_from_spec(spec)
spec.loader.exec_module(line)


def min_radius(tris):
    """Minimum distance to any projected triangle, including its interior."""
    a=tris[:,:,[0,2]]
    b=np.roll(a,-1,axis=1)
    edge=b-a
    fraction=np.clip(-(edge*a).sum(axis=2)/np.maximum(1.e-14,(edge*edge).sum(axis=2)),0.,1.)
    distance=np.linalg.norm(a+edge*fraction[:,:,None],axis=2).min()
    cross=a[:,:,0]*b[:,:,1]-a[:,:,1]*b[:,:,0]
    if ((cross>0.).all(axis=1)|(cross<0.).all(axis=1)).any():
        return 0.
    return distance


def sweep(scene,t,displacement):
    a=t.min(axis=(0,1))+np.minimum(0,displacement)
    b=t.max(axis=(0,1))+np.maximum(0,displacement)
    scene.clear(a,b)


def elevator(geo,nodes,scene):
    x=flight.RAIL_X
    scene.clear([x-.65,1.05001,-13.1],[x+.65,2.50,13.1])
    assert np.allclose(nodes['LaunchTable'],[x,.683,0])
    table=geo['LaunchTable']-[x,0,0]
    assert np.isclose(table[:,:,1].max(),1.05)
    # Every interpolated yaw and rise lies inside this cylinder.
    radius=np.linalg.norm(table[:,:,[0,2]],axis=2).max()
    lower=table[:,:,1].min()
    upper=1.05+flight.LIFT
    limit=2.
    for key in ('LaunchRail','LiftFrame','LaunchReady','LaunchHold','LaunchFlood'):
        static=geo[key]-[x,0,0]
        band=(static[:,:,1].min(axis=1)<upper)&(static[:,:,1].max(axis=1)>lower)
        if band.any():
            r=min_radius(static[band])
            assert r>radius+.006,(key,r,radius)
            limit=min(limit,r)
    assert np.isclose(flight.LIFT+nodes['LoadPad'][1],flight.ARM_HOME[1])
    print('L01 minimum transfer-deck radial clearance %.4f m'%(limit-radius))
    # Verify that adjacent moving sleeves stay telescoped at maximum extension.
    d,_=flight.rig(lift=1.)
    for i in range(2,flight.SLEEVES+1):
        a='LiftRam%d'%(i-1)
        b='LiftRam%d'%i
        overlap=(geo[a][:,:,1].max()+d[a][1])-(geo[b][:,:,1].min()+d[b][1])
        assert overlap>.069,(i,overlap)
        outside=np.linalg.norm((geo[b]-[x,0,0])[:,:,[0,2]],axis=2).max()
        assert outside<min_radius(geo[a]-[x,0,0])
    sled,marks=line.read('sled')
    assert np.allclose(marks['LoadPad'],[0.,1.35,0.])
    envelope=max(np.linalg.norm(t[:,:,[0,2]],axis=2).max() for t in sled.values())
    assert envelope<.904
    assert np.hypot(.371,.533)<envelope
    scene.clear([x-.907,1.05001,-.907],[x+.907,5.427,.907])
    return sled


def loader(geo,nodes,scene,sled):
    d,yaw=flight.rig(1.,1.,0.,1.,1.)
    assert np.allclose(nodes['LiftTop'],flight.ARM_HOME)
    assert np.allclose(nodes['Delivery'],flight.payload(0.,1.))
    assert np.isclose(yaw,-np.pi/2.)
    # The outer bogies ride on the girders. The lower mast runs inside them.
    shuttle=geo['LaunchShuttle']
    outer=(np.abs(shuttle[:,:,2]).max(axis=1)>1.21)
    for group in (outer,~outer):
        sweep(scene,shuttle[group],d['LaunchShuttle'])
    for key in ('LaunchRack','LaunchReachA','LaunchReachB','LaunchBeam',
                'LaunchJawFront','LaunchJawRear'):
        sweep(scene,geo[key],d[key])
    # The lowest 206 mm of the two jaws must enter the end-stop gaps.
    # The mechanism is still attached to the trolley when the cargo is raised.
    host=Clearance(sled)
    host.clear([-.305,1.407,-.566],[.305,1.56,.566])
    host.clear([-.316,1.559,-.654],[.316,3.,.654])
    carry=np.array(flight.payload(1.,0.))
    for key in ('LaunchJawFront','LaunchJawRear'):
        t=geo[key]-carry
        lower=t[:,:,1].min(axis=1)<.209
        assert t[:,:,1].min()>.057
        assert np.abs(t[lower,:,0]).max()<.566
        assert np.abs(t[lower,:,2]).max()<.305
        assert np.abs(t[:,:,0]).max()<.654
        assert np.abs(t[:,:,2]).max()<.316
        # Closed shoes clear the front and back. Open shoes can traverse
        # beside the pallet left on the spacecraft floor after release.
        jaw=t[t[:,:,1].min(axis=1)<1.025]
        assert np.abs(jaw[:,:,0]).min()>.533
        assert np.abs(jaw[:,:,2]+d[key][2]).min()>.41
    for key in ('LaunchRack','LaunchReachA','LaunchReachB','LaunchBeam'):
        assert (geo[key]-carry)[:,:,1].min()>1.04
    assert 1.35+flight.RAISE>max(t[:,:,1].max() for t in sled.values())+.012
    # Clearance at the far end of the reach implies clearance for the
    # entire straight insertion. Opening the jaws does not change X or Y.
    top=flight.ARM_HOME[1]+1.45
    for key in ('LaunchRack','LaunchReachA','LaunchReachB','LaunchBeam',
                'LaunchJawFront','LaunchJawRear'):
        t=geo[key]+d[key]
        passage=t[t[:,:,0].max(axis=1)>-6.1]
        if not len(passage):
            continue
        assert np.abs(passage[:,:,2]).max()<=.711
        assert passage[:,:,1].min()>=4.4
        assert passage[:,:,1].max()+flight.RAISE<top
        assert passage[:,:,0].max()< -2.66
    scene.clear([-11.54,4.635,-.71],[-2.6,5.946,.71])
    print('L01 slide, raised cargo, both gripper strokes and hatch clear')


def release(geo,nodes,scene):
    # The launch envelope must be entirely empty when the booms are parked.
    Clearance(geo).clear([-6.1,1.202,-6.1],[6.1,19.,6.1])
    for key in ('Oxygen','Hydrogen'):
        name=key+'Boom'
        p=nodes[name]
        assert np.allclose(p-[flight.COUPLE,0,0],nodes[key+'Port'])
        assert np.isclose(geo[name][:,:,0].min(),6.6)
        assert np.max(np.linalg.norm((geo[name]-p)[:,:,[1,2]],axis=2))<.304
        face=geo[name][:,:,0]<6.6001
        radius=np.linalg.norm((geo[name]-p)[face][:,[1,2]],axis=1).max()
        assert .197<radius<.201
        hits=scene.query([4.19,p[1]-.304,-.304],[9.667,p[1]+.304,.304])
        # The rectangular broad phase sees the corners of annular parts.
        # Measure their projected bores against the moving cylinder.
        for other in hits:
            q=geo[other]-[0,p[1],0]
            overlap=(q[:,:,0].min(axis=1)<9.667)&(q[:,:,0].max(axis=1)>4.19)
            bore=min_radius(q[overlap][:,:,[1,0,2]])
            assert bore>.308,(key,other,bore)
    # The pads must be level with the spacecraft feet. The deflector stays
    # clear of the bell. The roofs of the two trenches can span the sides.
    bearing=geo['LaunchBearing']
    for key in ('FootLF','FootRF','FootLR','FootRR'):
        f=nodes[key]
        t=bearing-f
        contact=np.linalg.norm(t[:,:,[0,2]],axis=2)<.719
        assert contact.any() and abs(t[contact][:,1].max())<1.e-5
    for key in ('LaunchApron','LaunchBearing','LaunchDeflector'):
        t=geo[key]
        active=t[:,:,1].max(axis=1)>.731
        if active.any():
            assert min_radius(t[active])>1.85,key
    print('All four feet at 1.200 m. Bell and 12.2 m ascent shaft clear')


def inspection(geo,nodes,info):
    # Check both *top* edges in Godot coordinates. A ramp can be in the
    # right place and have the correct length while its angle is reversed.
    boxes={b['name']:b for b in info['godot_collision_boxes']}
    ramp=boxes['InspectionRamp']
    tilt=ramp['rotation_degrees'][2]
    assert tilt==flight.launch_data()['inspection_ramp']['rotation_z_degrees']
    for suffix in ('-1','1'):
        assert boxes['InspectionRampRail'+suffix]['rotation_degrees'][2]==tilt
    a=np.radians(tilt)
    long=np.array([np.cos(a),np.sin(a),0.])
    normal=np.array([-np.sin(a),np.cos(a),0.])
    top=np.array(ramp['centre'])+normal*ramp['size'][1]*.5
    for sign,point in [(-1,'StepIn'),(1,'StepOut')]:
        assert np.linalg.norm(top+sign*long*ramp['size'][0]*.5-nodes[point])<1e-5,point
    c=Clearance(geo)
    # Walking path at grade, across the switchback and in front of the desk.
    c.clear([-7.77,.941,-11.23],[-2.937,3.,-10.41])
    c.clear([-3.682,.94,-11.204],[-2.896,3.,-8.464])
    c.clear([-6.211,.943,-9.423],[-2.913,3.,-8.728])
    for key in ('InspectStand','InspectConsole'):
        c.clear(nodes[key]+[-.39,.052,-.39],nodes[key]+[.39,2.07,.39])
    assert np.linalg.norm(nodes['InspectConsole']+[0.,1.5,0.]-nodes['OperatorPanel'])<1.
    print('L01 inspection ramp, standing view and terminal clear')


def launch(geo,nodes,info):
    for k,p in flight.L01.items():
        assert np.allclose(nodes[k],p),k
    lo,hi=line.dimensions(geo)
    assert np.max(np.abs([lo[0],lo[2],hi[0],hi[2]]))<=13.00001
    assert -.124<lo[1]<.001 and hi[1]<15.5
    assert set(flight.rig()[0])|{'LaunchFuelGauge','LaunchCargoGauge'}==set(info['axes'])
    scene=Clearance({k:t for k,t in geo.items() if k not in info['axes']})
    carrier=elevator(geo,nodes,scene)
    loader(geo,nodes,scene,carrier)
    release(geo,nodes,scene)
    inspection(geo,nodes,info)


def lobby(geo,nodes,info):
    """Test each pocket, then each occupied pressure zone with one side closed."""
    access=info['access']
    floor=access['floor']
    letters=('GalleryInner','GalleryOuter')
    expected={k+s for k in letters for s in ('Left','Right')}
    assert set(info['axes'])==expected|{'CutoffGuard','CutoffButton'}
    boxes={b['name']:b for b in info['godot_collision_boxes']}
    drivers={b['driver'] for b in boxes.values() if b.get('driver')}
    assert drivers==expected
    offsets={}
    for gate in letters:
        z=nodes['OuterEntry' if gate.endswith('Outer') else 'InnerEntry'][2]
        for side,sign in [('Left',-1),('Right',1)]:
            name=gate+side
            delta=sign*access['door_shift']
            assert info['axes'][name]['range']==sorted([delta,0.])
            assert np.allclose(nodes[name],boxes[name]['centre'])
            offsets[name]=[delta,0.,0.]
            panel=geo[name]+offsets[name]
            assert abs(panel[:,:,2]-z).max()<.119
            assert abs(panel[:,:,2]-z).max()<=access['door_half_depth']
            assert abs(geo[name][:,:,0]).max()<=access['door_half_width']+.001
            assert (panel[:,:,0]*sign).min()>.906
            assert abs(panel[:,:,0]).max()<2.15
            assert (geo[name][:,:,0]*sign).min()<.002
        for suffix in ('Inside','Outside'):
            p=nodes[gate+suffix]
            assert (0.<p[2]-z<1.1) if suffix=='Inside' else (0.<z-p[2]<1.1)
            assert np.linalg.norm(p-nodes['LockCentre']-[0.,1.51,0.])<1.21 or (
                np.linalg.norm(p-[np.sign(p[0])*.39,floor+1.51,p[2]])<1.29)
    lock=access['pressure_z']['lock']
    assert access['pressure_z']['outdoor_below']<nodes['OuterEntry'][2]<lock[0]
    assert lock[0]<nodes['LockCentre'][2]<lock[1]
    assert lock[1]<nodes['InnerEntry'][2]<access['pressure_z']['cabin_above']
    path=access['tested_walk_box']
    for gate,z0,z1 in [(letters[1],path['start_z'],-1.663),(letters[0],-2.751,path['end_z'])]:
        parts={k:t+offsets[k] if k in expected and k.startswith(gate) else t for k,t in geo.items()}
        low=np.array([-path['half_width'],floor+.064,z0])
        high=np.array([path['half_width'],floor+path['height'],z1])
        Clearance(parts).clear(low,high)
        for name,b in boxes.items():
            if b.get('rotation_degrees'):
                continue
            point=np.asarray(b['centre'])+(offsets[name] if name in expected and name.startswith(gate) else 0.)
            radius=.5*np.asarray(b['size'])
            assert ((point+radius<=low)|(point-radius>=high)).any(),name
    # Both apertures shut with a standing player in the lock.
    state=Clearance(geo)
    for marker in ('LockCentre','GallerySpawn','ScopeStand','CutoffStand',
                   'ApproachSight','ApproachRelay'):
        a,b=nodes[marker]+[-.405,.044,-.405],nodes[marker]+[.405,2.11,.405]
        state.clear(a,b)
        for name,box in boxes.items():
            p,r=np.asarray(box['centre']),.5*np.asarray(box['size'])
            if not box.get('rotation_degrees'):
                assert ((p+r<=a)|(p-r>=b)).any(),(marker,name)
    ramp=boxes['GalleryRamp']
    angle=np.radians(ramp['rotation_degrees'][0])
    assert angle<0.
    normal=np.array([0.,np.cos(angle),np.sin(angle)])
    direction=np.array([0.,-np.sin(angle),np.cos(angle)])
    for key,sign in [('StepIn',-1),('StepOut',1)]:
        top=ramp['centre']+.5*(ramp['size'][1]*normal+sign*ramp['size'][2]*direction)
        assert np.allclose(top,nodes[key],atol=1.e-6)
    print('G01 slab and ramp meet, clear path through both doors on separate cycles')


def gallery(geo,nodes,info):
    for key,p in flight.G01.items():
        assert np.allclose(nodes[key],p),key
    access=info['access']
    low,high=line.dimensions(geo)
    assert max(-low[0],high[0])<=6.5 and -low[2]<=7.03 and high[2]<=5.5
    assert -.13<low[1]<.001 and np.isclose(high[1],access['roof_outside_y'],atol=.001)
    assert np.isclose(geo['GalleryGuide'][:,:,1].min(),access['lock_lamp_underside_y'])
    assert np.isclose(geo['GalleryLight'][:,:,1].min(),access['lamp_underside_y'])
    assert np.allclose(geo['GalleryGlass'][:,:,2],access['window_z'])
    assert np.linalg.norm(nodes['ScopeStand']+[0.,1.55,0.]-nodes['OperatorPanel'])<1.1
    assert np.linalg.norm(nodes['CutoffStand']+[0.,1.55,0.]-nodes['CutoffPanel'])<1.1
    # The safety cage opens toward the operator and clears the plunger over
    # its full rotation. A broad-phase test uses all triangles in both parts.
    tip=geo['CutoffButton']
    base=nodes['CutoffGuard']
    cage=geo['CutoffGuard']-base
    a,b=tip.min(axis=(0,1)),tip.max(axis=(0,1))
    box=next(v for v in info['godot_collision_boxes'] if v['name']=='CutoffBox')
    for ang in np.linspace(0.,-1.72,24):
        c,s=np.cos(ang),np.sin(ang)
        points=cage@np.array([[1,0,0],[0,c,s],[0,-s,c]])+base
        Clearance({'guard':points}).clear(a,b)
        assert (np.abs(points-box['centre']).max(axis=(0,1))<.5*np.asarray(box['size'])).all()
    lobby(geo,nodes,info)
    scene=Clearance({k:t for k,t in geo.items() if k!='GalleryGlass'})
    # A real sightline through the central scope ring and both seated positions.
    scene.clear([-.174,2.139,3.17],[.174,2.47,5.61])
    for role in ('Sight','Relay'):
        x,y,z=nodes['Eye'+role]
        assert np.isclose(y,access['seated_eye_height'])
        assert np.allclose(nodes['Seat'+role],[x,1.106,z])
        assert np.allclose(nodes['Work'+role]-nodes['Seat'+role],[0.,.454,.501])
        scene.clear([x-.344,access['floor']+.035,z+.341],
                    [x+.344,access['floor']+.655,z+.683])
        scene.clear([x-.413,y-.203,z],[x+.413,y+.382,5.61])
    print('G01 physical optic and seated sightlines clear')


class Tanker(Vehicle):
    """Use the original game GLB to check the mating planes, including shutter travel."""
    def __init__(self,path):
        self.raw=path.read_bytes()
        length=struct.unpack_from('<I',self.raw,12)[0]
        self.start=28+length
        self.doc=json.loads(self.raw[20:20+length])
        self.cache={}

    def presented(self,origin):
        geometry={}
        markers={}
        def walk(index,offset):
            data=self.doc['nodes'][index]
            key=data['name']
            assert not {'matrix','rotation','scale'}.intersection(data),key
            p=offset+data.get('translation',[0.,0.,0.])
            if key=='CargoShutter':
                p=p+[0.,1.6,0.]
            if 'mesh' in data:
                geometry[key]=self.mesh(data['mesh'])+p
            markers[key]=p
            for sub in data.get('children',[]):
                walk(sub,p)
        for index in self.doc['scenes'][0]['nodes']:
            walk(index,origin)
        return geometry,markers


def tanker_check(path,nodes):
    geometry,markers=Tanker(path).presented(nodes['TankerRoot'])
    for k in ('FootLF','FootRF','FootLR','FootRR','BellExit','CargoLip','OxygenPort','HydrogenPort','LoadPad'):
        target=nodes['Delivery' if k=='LoadPad' else k]
        assert np.allclose(markers[k],target),(k,markers[k],target)
    limit=Clearance(geometry)
    assert np.isclose(geometry['LoadPad'][:,:,1].max(),4.4)
    assert geometry['CargoShutter'][:,:,1].min()>5.94
    limit.clear([-6.1,4.40001,-.71],[-2.66,5.85,.71])
    for h in (flight.OXYGEN,flight.HYDROGEN):
        limit.clear([4.20001,h-.305,-.305],[6.6,h+.305,.305])
    a,b=line.dimensions(geometry)
    assert np.max(np.abs([a[0],a[2],b[0],b[2]]))<=6.
    assert np.isclose(a[1],flight.DECK)
    print('Harrier sockets match L01. Transfer opening and boom approach clear')


def verify(model,folder):
    geo,nodes=line.read(model,folder)
    info=json.loads((folder/(model+'.json')).read_text())
    bounds=line.dimensions(geo)
    assert np.allclose(bounds,info['godot_aabb'],atol=1e-5)
    assert (folder/(model+'.glb')).stat().st_size==info['mesh']['bytes']
    assert set(info['godot_markers'])==set(nodes)-set(geo)
    assert set(info['motion'])==set(info['axes'])
    assert set(info['axes']).issubset(geo)
    assert set(info['operating_states']).issubset(geo)
    for key,data in info['lights'].items():
        assert np.allclose(nodes[key],data['position'])
    for box in info['godot_collision_boxes']:
        assert min(box['size'])>0
        if box.get('driver'):
            assert box['driver'] in info['axes']
    print(model,info['mesh']['triangles'],'triangles',np.round(bounds,4))
    if model=='launch':
        launch(geo,nodes,info)
    else:
        with (folder/'gallery.glb').open('rb') as f:
            length=struct.unpack_from('<I',f.read(20),12)[0]
            gltf=json.loads(f.read(length))
        glass=next(m for m in gltf['materials'] if m['name']=='LFI_optics')
        assert glass['alphaMode']=='BLEND' and glass['doubleSided']
        assert np.isclose(glass['pbrMetallicRoughness']['baseColorFactor'][3],.115)
        gallery(geo,nodes,info)
    return geo,nodes


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--study',action='store_true')
    parser.add_argument('--tanker',type=Path)
    parser.add_argument('--crew',type=Path)
    parser.add_argument('--asset',choices=['launch','gallery'],nargs='+',default=['launch','gallery'])
    args=parser.parse_args()
    for key in args.asset:
        geo,nodes=verify(key,STUDY if args.study else OUT)
        if key=='launch' and args.tanker:
            tanker_check(args.tanker,nodes)
        if key=='gallery' and args.crew:
            import crew_fit
            crew_fit.seated(args.crew,geo,nodes)
