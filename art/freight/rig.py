"""A04 in local Godot metres. This module is shared by generation, proofs and QA."""
LANE_X=-1.20
RAIL_X=3.48
STATION_Z=-4.48
TRAVEL_Y=4.22
CABLE_TOP=5.821
CABLE_BASE=TRAVEL_Y+1.295
CABLE_SPAN=CABLE_TOP-CABLE_BASE
HOME=(RAIL_X,TRAVEL_Y,STATION_Z)
SLIDE=3.692
LIFT=.268
TRUCK_AXES=(-1.032,.367,1.766)
TRUCK_SLOTS=tuple((round(LANE_X+SLIDE+col*.873,3),2.065,z)
                  for z in TRUCK_AXES for col in (-1,0,1))
ROVER=(LANE_X,1.229,1.78)
RAIL=(RAIL_X,1.35,STATION_Z)
FINGERS=.005

SOCKETS={
    'TruckDock':(LANE_X,0.,0.),'RoverDock':(LANE_X,0.,0.),
    'TruckApproach':(LANE_X,0.,10.),'TruckExit':(LANE_X,0.,-10.),
    'RailIn':(RAIL_X,1.05,6.),'RailOut':(RAIL_X,1.05,-6.),
    'RailStation':(RAIL_X,1.05,STATION_Z),'LoadPad':RAIL,
    'RoverCargo':ROVER,'TransitBase':HOME,
    **{'TruckCargo%02d'%(i+1):point for i,point in enumerate(TRUCK_SLOTS)},
}


def pose(base=HOME,grip=0.):
    """Return per-mesh translation offsets and cable length ratio for a load base."""
    x,y,z=base
    dx=x-HOME[0]
    dy=y-HOME[1]
    dz=z-HOME[2]
    assert -.001<=grip<=1.001
    assert LANE_X-.001<=x<=RAIL_X+.001
    assert ROVER[1]-.001<=y<=TRAVEL_Y+.001
    assert STATION_Z-.001<=z<=ROVER[2]+.001
    length=(CABLE_TOP-y-1.295)/CABLE_SPAN
    assert length>.999
    return {
        'DispatchBridge':(0,0,dz),
        'DispatchHoist':(dx,0,dz),
        'DispatchLines':(dx,0,dz),
        'DispatchSpreader':(dx,dy,dz),
        'DispatchFront':(dx,dy,dz+FINGERS*grip),
        'DispatchRear':(dx,dy,dz-FINGERS*grip),
    },length


def contract():
    _,maximum=pose(ROVER)
    return dict(rest_load_base=HOME,cruise_base_y=TRAVEL_Y,rope_top=CABLE_TOP,
                rope_base=CABLE_BASE,rope_span=round(CABLE_SPAN,6),max_scale_y=round(maximum,6),
                grip_stroke=FINGERS,rail_clear_interval_z=[-2.5,3.3],
                truck_slot_undersides=TRUCK_SLOTS,rover_underside=ROVER,
                vehicle_yaw=0,truck_side=1,truck_extended_x=SLIDE,
                instruction='Translate laterally only at cruise height. Stop the sled on RailStation. Present a single Tern table before descending.')


def blender(p):
    """Godot XYZ to the Blender XYZ authoring basis."""
    return p[0],-p[2],p[1]
