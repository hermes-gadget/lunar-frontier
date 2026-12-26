"""Local-space flight hardware contract. Values are metres in Godot XYZ."""
from math import pi,atan,degrees

DECK=1.20
FOOT=3.72
RAIL_X=-10.8
LIFT=3.05
SLEEVES=7
ARM_HOME=(RAIL_X,4.40,0.)
TARGET=(-3.39,4.40,0.)
X_TRAVEL=7.41
TROLLEY=3.75
OVERHANG=3.66
RAISE=.238
RELEASE=.265
COUPLE=2.40
SOCKET_X=4.20
OXYGEN=6.74
HYDROGEN=10.28
INSPECT_Y=.90
RAMP_X=-7.91
LANDING_X=-3.91
RAMP_Z=-10.82
L01={
    'TankerRoot':(0.,DECK,0.),'BellExit':(0.,2.04,0.),
    'TankerAim':(0.,7.95,0.),'FlameGuide':(0.,.303,0.),
    'VentNorth':(0.,.45,-7.26),'VentSouth':(0.,.45,7.26),
    'OxygenPort':(SOCKET_X,OXYGEN,0.),'HydrogenPort':(SOCKET_X,HYDROGEN,0.),
    'RailIn':(RAIL_X,1.05,13.),'RailOut':(RAIL_X,1.05,-13.),
    'RailStation':(RAIL_X,1.05,0.),'LoadPad':(RAIL_X,1.35,0.),
    'LiftTop':ARM_HOME,'CargoLip':(-4.20,4.40,0.),'Delivery':TARGET,
    'OperatorPanel':(-5.83,2.172,-8.316),'InspectStand':(-4.083,INSPECT_Y,-8.761),
    'InspectEye':(-4.083,2.57,-8.761),'InspectConsole':(-5.83,INSPECT_Y,-9.115),
    'StepIn':(RAMP_X,0.,RAMP_Z),'StepOut':(LANDING_X,INSPECT_Y,RAMP_Z),
    'PowerPort':(10.09,.843,-4.733),'StatusLamp':(10.858,14.486,-1.68),
}
for a,x in [('L',-FOOT),('R',FOOT)]:
    for b,z in [('F',-FOOT),('R',FOOT)]:
        L01['Foot'+a+b]=(x,DECK,z)


def blender(p):
    return p[0],-p[2],p[1]


def rig(turn=0.,lift=0.,clear=1.,reach=0.,release=0.,oxygen=0.,hydrogen=0.):
    """Sibling translations from rest and table yaw in local Godot coordinates."""
    assert all(0.<=a<=1. for a in [turn,lift,clear,reach,release,oxygen,hydrogen])
    stop=X_TRAVEL*reach
    travel=min(TROLLEY,stop)
    extra=stop-travel
    dy=RAISE*(clear-1)
    offsets={
        'LaunchTable':(0.,LIFT*lift,0.),
        'LaunchShuttle':(travel,0.,0.),
        'LaunchRack':(travel,dy,0.),
        'LaunchReachA':(travel+extra/3,dy,0.),
        'LaunchReachB':(travel+2*extra/3,dy,0.),
        'LaunchBeam':(stop,dy,0.),
        'LaunchJawFront':(stop,dy,-RELEASE*release),
        'LaunchJawRear':(stop,dy,RELEASE*release),
        'OxygenBoom':(-COUPLE*oxygen,0.,0.),
        'HydrogenBoom':(-COUPLE*hydrogen,0.,0.),
    }
    for i in range(1,SLEEVES+1):
        offsets['LiftRam%d'%i]=(0.,LIFT*lift*i/SLEEVES,0.)
    return offsets,-pi*.5*turn


def payload(clear,reach):
    return RAIL_X+X_TRAVEL*reach,ARM_HOME[1]+RAISE*clear,0.


def launch_data():
    return dict(
        footprint_xz=[26.,26.],ship_origin=L01['TankerRoot'],ship_clear_half_width=6.1,
        turn_angle=-pi*.5,lift=LIFT,lift_sections=SLEEVES,
        rotation_axis='Y',load_direction='+X',sled_yaw_at_entry=0.,
        arm_home=ARM_HOME,arm_target=TARGET,claw_lift=RAISE,jaw_release=RELEASE,
        arm_travel=X_TRAVEL,carriage_travel=TROLLEY,telescopic_travel=OVERHANG,
        fuel_boom_stroke=COUPLE,entrance_height=INSPECT_Y,
        inspection_ramp=dict(start=L01['StepIn'],end=L01['StepOut'],width=1.616,
            rotation_z_degrees=round(-degrees(atan(INSPECT_Y/(LANDING_X-RAMP_X))),6)))


G_FLOOR=.64
G_RAMP_Z=-6.96
G_LANDING_Z=-3.96
G_OUTER=-3.60
G_INNER=-.84
G_WINDOW=4.64
G_SHIFT=.974
G01={
    'StepIn':(0.,0.,G_RAMP_Z),'StepOut':(0.,G_FLOOR,G_LANDING_Z),
    'OuterEntry':(0.,G_FLOOR,G_OUTER),'LockCentre':(0.,G_FLOOR,-2.22),
    'InnerEntry':(0.,G_FLOOR,G_INNER),'GallerySpawn':(0.,G_FLOOR,.125),
    'ScopeStand':(0.,G_FLOOR,2.793),'ScopeEye':(0.,2.292,3.177),
    'ScopeAim':(0.,2.503,13.177),'OperatorPanel':(0.,1.661,3.588),
    'PowerPort':(-1.933,.785,-3.94),'StatusLamp':(1.928,3.953,-3.354),
}


def gallery_data():
    return dict(
        floor=G_FLOOR,window_z=G_WINDOW,glazing_y=[1.486,3.418],
        centre_window_half_width=1.83,roof_inside_y=3.518,roof_outside_y=4.32,
        lamp_underside_y=3.391,lock_lamp_underside_y=2.996,
        entrance_z=[G_OUTER,G_INNER],door_shift=G_SHIFT,
        door_half_depth=.108,door_half_width=.925,
        opening_width=1.812,opening_height=2.309,
        ramp=dict(start=G01['StepIn'],end=G01['StepOut'],width=1.894,
                  rotation_x_degrees=round(-degrees(atan(G_FLOOR/(G_LANDING_Z-G_RAMP_Z))),6)),
        pressure_z=dict(outdoor_below=-3.727,lock=[-3.46,-.982],
                        cabin_above=-.698,inside_end=4.544),
        room_bounds=[[-4.364,G_FLOOR,-.698],[4.364,3.518,4.544]],
        lock_bounds=[[-1.25,G_FLOOR,-3.46],[1.25,3.113,-.982]],
        tested_walk_box=dict(half_width=.80,height=2.19,start_z=-4.,end_z=3.20),
        seated_eye_height=1.91,scope_direction='+Z',suggested_distance=275.)
