"""O11 receiver and utility relay. Positions in metres, local Godot axes."""
SLEW_Y=1.962
PIVOT_Y=4.78
PARK=28.
LIMITS=(15.,90.)
HEIGHT=7.25
RADIUS=2.876
OPTIC_Z=-2.219
WING_X=2.473
STATES=[
    ('WaitLamp','WAIT','warning'),
    ('SeekLamp','SEEK','gold'),
    ('LinkLamp','LINK','aqua'),
]

SOCKETS={
    'PowerPort':(-1.1,1.05,-2.83),
    'DataPort':(1.1,1.05,-2.83),
    'OperatorPanel':(0.,1.311,-2.749),
    'OperatorStand':(0.,0.,-3.701),
    'StatusLamp':(0.,1.543,-2.733),
    'FieldLight':(0.,1.606,-2.793),
    'ServiceLight':(0.,1.652,1.53),
    'HeadCentre':(0.,PIVOT_Y,0.),
}

# Godot collision dimensions, including the swept solid of both axes.
# The three jacks use circular foot pads. A separate deck covers the two
# diagonal struts to the front jacks. The rear leg has its own service box.
COLLISION=[
    dict(name='MovingEnvelope',centre=[0.,(HEIGHT+1.917)*.5,0.],
         radius=RADIUS,height=HEIGHT-1.917),
    dict(name='SlewBase',centre=[0.,.968,0.],radius=1.709,height=1.936),
    dict(name='Switchboard',centre=[0.,.911,-2.109],size=[3.277,1.822,1.638]),
    dict(name='Outrigger',centre=[0.,.443,-1.015],size=[4.103,.886,1.399]),
    dict(name='RearLeg',centre=[0.,.591,1.982],size=[1.193,1.182,1.702]),
]
for i,x in enumerate((-2.03,2.03)):
    COLLISION.append(dict(name=('WestFoot','EastFoot')[i],
                          centre=[x,.375,-1.312],radius=.498,height=.75))


def blender(xyz):
    x,y,z=xyz
    return x,-z,y


def receiver():
    return dict(
        footprint_xz=[6.,6.],height_budget=HEIGHT,
        pivot_y=PIVOT_Y,slew_y=SLEW_Y,limits_degrees=list(LIMITS),park_degrees=PARK,
        fixed_sockets=SOCKETS,godot_collision=COLLISION,
        statuses={label:node for node,label,_ in STATES},
        control=dict(
            Azimuth='Absolute local Y yaw. Zero faces local -Z.',
            Elevation='Absolute local X angle. The front normal starts on -Z before elevation.',
            DarkMarks='Independent low-power service lights in shadow.',
            Sightline='Aim along this child marker’s local -Z axis.',
        ),
    )


def relay():
    return dict(
        from_ground='Observe the -Z end of the bus from the surface.',
        steering_z=OPTIC_Z,wing_x=WING_X,
        solar_area_m2=2*5*2*6*8*.546*.487,
        control=dict(
            PortWing='Rotate the entire wing about local +X to face the light.',
            StarboardWing='Match the port wing about local +X.',
            Steering='Small two-axis optical head. Use local -Z forward.',
        ),
        limits_degrees=dict(PortWing=[-180.,180.],StarboardWing=[-180.,180.],
                            Steering=dict(yaw=[-22.,22.],elevation=[-22.,22.])),
    )
