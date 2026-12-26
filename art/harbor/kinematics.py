"""D01 side handler. Animation reference in Godot depot metres, Y up."""
from math import cos,sin,pi

DOCK_Z=-5.8
STROKE=2.10
BAYS=(-1.032,.367,1.766)
COL_STEP=.873
SLOT_Y=2.065
CRUISE=4.07
TIP_Y=5.725
HEAD_HEIGHT=1.274
SPAN=TIP_Y-CRUISE-HEAD_HEIGHT
PAD_X=.8
PAD_Y=1.197
PARK_Z=-1.375
PICK_Z=-2.76
HANDOVER=.334
LAND=.755
SLATS=12
PITCH=.094
LIP=1.109
BEND=2.24
RADIUS=.132
TRACK=-1.956
FEED=1.173
FINGER=.009
HOME=(PAD_X,CRUISE,PARK_Z)
STOW=(PAD_X,PAD_Y,PARK_Z)
PRESENT=(PAD_X,PAD_Y,PICK_Z)
SOCKETS={'ReceiptHome':STOW,'ReceiptOut':PRESENT,'TransferHome':HOME,
         'HarborDock':(0.,0.,DOCK_Z)}
ZONES=[
    ([-2.50,0.,-7.85],[5.,7.08,6.02]),
    ([-2.50,3.33,-1.84],[5.,3.75,3.84]),
    ([.185,1.08,-1.99],[1.23,1.382,1.151]),
    ([-1.951,0.,-8.863],[.422,1.8,1.28]),
    ([1.529,0.,-8.863],[.422,1.8,1.28]),
]


def blender(p):
    return p[0],-p[2],p[1]


def ease(t,a,b):
    p=max(0.,min(1.,(t-a)/(b-a)))
    return p*p*(3.-2.*p)


def clock(progress,loading=False):
    progress=max(0.,min(1.,progress))
    return 1.-progress if loading else progress


def truck(slot,heading):
    assert 0<=slot<=8 and heading in (-1,1)
    return (-heading*BAYS[slot//3],SLOT_Y,
            DOCK_Z+STROKE+heading*(slot%3-1)*COL_STEP)


def slat(index,open_fraction):
    """A rolling shutter follows a straight, a quarter turn and an overhead return."""
    distance=LIP+(index+.5)*PITCH+FEED*open_fraction-BEND
    if distance<=0.:
        y,z,angle=BEND+distance,TRACK,0.
    elif distance<pi*.5*RADIUS:
        angle=distance/RADIUS
        y=BEND+sin(angle)*RADIUS
        z=TRACK+(1.-cos(angle))*RADIUS
    else:
        y=BEND+RADIUS
        z=TRACK+RADIUS+distance-pi*.5*RADIUS
        angle=pi*.5
    return [PAD_X,y,z],angle


def pose(slot,heading,progress,loading=False):
    t=clock(progress,loading)
    table=ease(t,.016,.236)-ease(t,.438,.635)
    drawer=ease(t,.377,.606)-ease(t,.841,.934)
    door=ease(t,.124,.343)-ease(t,.941,1.)
    truck_x,_,truck_z=truck(slot,heading)
    approach=ease(t,.004,.232)
    cross=ease(t,.435,.639)
    park=ease(t,.902,1.)
    x=PAD_X+(truck_x-PAD_X)*(approach-cross)
    z=PARK_Z+(truck_z-PARK_Z)*approach+(PICK_Z-truck_z)*cross+(PARK_Z-PICK_Z)*park
    at_truck=ease(t,.234,.316)-ease(t,HANDOVER,.435)
    at_depot=ease(t,.639,LAND)-ease(t,.777,.914)
    y=CRUISE+(SLOT_Y-CRUISE)*at_truck+(PAD_Y-CRUISE)*at_depot
    grip=ease(t,.316,HANDOVER)-ease(t,LAND,.777)
    pad_z=PARK_Z+(PICK_Z-PARK_Z)*drawer
    length=(TIP_Y-HEAD_HEIGHT-y)/SPAN
    assert 1.-1.e-6<=length<=9.
    # At either exchange the two supporting surfaces coincide.
    payload=[x,y,z] if t<LAND else [PAD_X,PAD_Y,pad_z]
    return dict(table=table,truck=t<HANDOVER,head=[x,y,z],clamp=grip,
                rope=length,door=door,tray_z=pad_z,payload=payload,
                visible=HANDOVER<=t<1.,active=0.<t<1.)


def offsets(p):
    """Deltas for movable meshes from the stowed GLB, in the depot frame."""
    x,y,z=[v-h for v,h in zip(p['head'],HOME)]
    tray=p['tray_z']-PARK_Z
    grip=FINGER*p['clamp']
    return dict(ReachA=[0.,0.,z*.5],ReachB=[0.,0.,z],
                Beam=[0.,0.,z],Trolley=[x,0.,z],
                Lines=[x,0.,z],Spreader=[x,y,z],
                WestJaw=[x+grip,y,z],EastJaw=[x-grip,y,z],
                DrawerA=[0.,0.,tray/3.],DrawerB=[0.,0.,tray*2./3.],
                Receipt=[0.,0.,tray])


def contract():
    return dict(station='D01',required_hidden_node='StockFrontRight',
                slot_centre_z=BAYS,slot_interval_x=COL_STEP,
                presentation_y=SLOT_Y,slide_m=STROKE,dock_z=DOCK_Z,
                receiver_standby=STOW,receiver_extended=PRESENT,
                carrier_handoff=HANDOVER,drawer_handoff=LAND,
                idle_head=HOME,grip_m=FINGER,hoist_top=TIP_Y,
                nominal_seconds=9.5,head_height=HEAD_HEIGHT,
                line_length=SPAN,roller_segments=SLATS,occupied_aabbs=ZONES,
                truck_positions={str(s):[truck(i,s) for i in range(9)] for s in (-1,1)})
