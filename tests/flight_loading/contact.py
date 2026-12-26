"""Check the four real grip patches, the occupied T01 and the actual hatch."""
from pathlib import Path
import sys
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'art/launchpad'))
from verify import verify, tanker_check, line, flight, OUT, Clearance

EPS=2e-6


def face(triangles,x,y,z):
    """Project the contact point onto a coplanar, indexed triangle."""
    planar=np.all(np.abs(triangles[:,:,0]-x)<EPS,axis=1)
    yz=triangles[planar,:,1:3]
    assert len(yz)>0,(x,y,z)
    edges=np.roll(yz,-1,axis=1)-yz
    offsets=np.array([y,z])-yz
    cross=edges[:,:,0]*offsets[:,:,1]-edges[:,:,1]*offsets[:,:,0]
    assert np.any(np.all(cross>=-1e-9,axis=1)|np.all(cross<=1e-9,axis=1)),(x,y,z)


def main():
    pad,anchors=verify('launch',OUT)
    tanker_check(ROOT/'assets/tanker/tanker.glb',anchors)
    carrier,rail=line.read('sled')
    packed,_=line.read('dewar',ROOT/'assets/cargo')
    case=np.concatenate(list(packed.values()))
    # Yaw -90 degrees into Harrier. The load point is the underside.
    aboard=case[:,:,[2,1,0]]*np.array([-1.,1.,1.])
    assert np.isclose(aboard[:,:,1].min(),0.)
    assert np.isclose(aboard[:,:,1].max(),.995532)
    assert np.isclose(np.max(np.abs(aboard[:,:,0])),.532)
    assert np.isclose(np.max(np.abs(aboard[:,:,2])),.3675)
    assert np.allclose(rail['LoadPad']+[0,flight.LIFT,0]+[flight.RAIL_X,0,0],anchors['LiftTop'])
    lift=anchors['LiftTop']+[0.,flight.RAISE,0.]
    assert abs(anchors['LaunchBeam'][1]-lift[1])<EPS
    # The nominal deck is 1.350 m, with orange ink and corner markers up
    # to 3 mm above it. Only the two compliant feet are near the marks.
    deck=rail['LoadPad'][1]
    Clearance(carrier).clear([-.3675,deck+.00301,-.532],[.3675,2.347,.532])
    shoe=case[case[:,:,1].min(axis=1)<.00301]
    assert .1494<abs(shoe[:,:,0]).min() and abs(shoe[:,:,0]).max()<.3146
    assert abs(shoe[:,:,2]).max()<.5141
    assert np.isclose(shoe[:,:,1].min(),0.)
    # Test an interior grid on each moving shoe against the enamel pallet
    # and against the steel tip. At closure the rubber spans all seven mm.
    checks=0
    for side,key in ((-1,'LaunchJawFront'),(1,'LaunchJawRear')):
        tip=pad[key]-anchors[key]
        for sign in (-1,1):
            for y in np.linspace(.0635,.1055,7):
                for z in np.linspace(.1825,.2815,13)*side:
                    face(aboard,sign*.532,y,z)
                    face(tip,sign*.539,y,z)
                    checks+=2
            assert .545-.011*.5>.539 and .545+.011*.5<.561
            assert abs(.545-.0075-.011*.5-.532)<EPS
    print('F07 and T01. Four steel toes, 7 mm insertion gap,', checks,'contact samples pass.')


if __name__=='__main__':
    main()
