"""S13. Surveyed profile and T01 chord fit in metres, Godot local XYZ."""
from math import asinh,atan,cos,hypot,sin

END=24.
HALF=6.
RAMP=END-HALF
EASE=2.
SLOPE=.292
GRADE=SLOPE/EASE
DATUM=1.05
CROWN=DATUM+(RAMP-EASE)*SLOPE
AXLE=.482
TYRE=.095
RACK=.41
ROAD=5.8
HEADROOM=4.83
SAMPLES=16
LANES=(-2.995,1.925)
PATH=4.971
POLES=(-22.692,-17.374,-11.821,-6.553,6.553,11.821,17.374,22.692)
PORTS={
    'RailLeft':(-END,DATUM,0.),'RailRight':(END,DATUM,0.),
    'RailStation':(0.,CROWN,0.),
    'LandingLeft':(-HALF,CROWN,0.),'LandingRight':(HALF,CROWN,0.),
    'PowerPort':(-22.913,.746,-1.835),'StatusLamp':(-22.383,2.415,-1.226),
    'OperatorPanel':(-21.952,1.378,-1.795),'OperatorStand':(-21.952,0.,-2.632),
    'TrafficA':(LANES[0],0.,0.),'TrafficB':(LANES[1],0.,0.),'Walkway':(PATH,0.,0.),
}


def blender(p):
    return p[0],-p[2],p[1]


def height(x):
    q=min(max(END-abs(x),0.),RAMP)
    if q<EASE:
        return DATUM+.5*GRADE*q*q
    if q<RAMP-EASE:
        return DATUM+SLOPE*(q-.5*EASE)
    return CROWN-.5*GRADE*(RAMP-q)**2


def grade(x):
    q=END-abs(x)
    return max(0.,min(q,RAMP-q,EASE))*GRADE*(1. if x<0 else -1.)


def parabola_length(q):
    return .5*(q*hypot(1.,GRADE*q)+asinh(GRADE*q)/GRADE)


TRANSITION=parabola_length(EASE)
UPHILL=2*TRANSITION+(RAMP-2*EASE)*hypot(1.,SLOPE)
TRAVEL=2*(UPHILL+HALF)


def chainage(x):
    """Exact rail distance from the left port. Continues onto level track."""
    if x>0:
        return TRAVEL-chainage(-x)
    q=x+END
    if q<=0.:
        return q
    if q<EASE:
        return parabola_length(q)
    if q<RAMP-EASE:
        return TRANSITION+(q-EASE)*hypot(1.,SLOPE)
    if q<RAMP:
        return UPHILL-parabola_length(RAMP-q)
    return UPHILL+q-RAMP


def coordinate(s):
    """Monotonic inverse for constant-speed travel. Clamped to this station."""
    lo,hi=-END,END
    for _ in range(33):
        x=.5*(lo+hi)
        if chainage(x)<s:
            lo=x
        else:
            hi=x
    return .5*(lo+hi)


def chord(x):
    """Both wheels follow a chord across each change of gradient."""
    d=AXLE
    for _ in range(2):
        tangent=(height(x+d)-height(x-d))/(2*d)
        d=AXLE/hypot(1.,tangent)
    return .5*(height(x+d)+height(x-d)),atan(tangent)


def pose(x):
    """Return the Godot root of the T01, pitch about world +Z, roller X spin."""
    h,angle=chord(x)
    return (x+DATUM*sin(angle),h-DATUM*cos(angle),0.),angle,-chainage(x)/TYRE


def cuts(segment):
    """Section stations in increasing X. The central girder has square ends."""
    if segment=='span':
        return [-HALF,0.,HALF]
    if segment not in ('inbound','outbound'):
        raise ValueError(segment)
    space=EASE/SAMPLES
    out=[-END+i*space for i in range(SAMPLES+1)]
    out.extend((-18.5,-15.,-11.5))
    out.extend(-HALF-EASE+i*space for i in range(SAMPLES+1))
    return out if segment=='inbound' else [-x for x in reversed(out)]


def contract():
    return dict(
        footprint=[48.,4.],track_axis='+X',gauge=RACK*2,rail_y=DATUM,
        length=TRAVEL,crown_y=CROWN,maximum_grade=SLOPE,ease_m=EASE,
        abutments_x=[-HALF,HALF],wheelbase=2*AXLE,roller_radius=TYRE,
        operating_clearance=dict(road_x=[-ROAD,ROAD],minimum_y=HEADROOM,
                                 suggested_lanes_x=list(LANES),walk_x=PATH),
        profile=[dict(x=x,y=round(height(x),7),grade=round(grade(x),7),
                      distance=round(chainage(x),7))
                 for x in cuts('inbound')+[0.]+cuts('outbound')])
