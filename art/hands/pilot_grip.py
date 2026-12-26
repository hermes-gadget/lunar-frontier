"""Kestrel S6. Gloved contact in the actual cabin, authored relative to DriverEye."""
from handkit import *
from kinematics import Pose, hands

# Wheel centre, shaft axis and hand positions come directly from the S6
# pressure cabin (art/rover/cockpit.py). Coordinates in the Blender frame.
DRIVER=V((-.38,.72,2.29))
AXIS=V((0,-.87,.49)).normalized()
UP=AXIS.cross(X)
ZERO=V((-.38,1.21,1.536))-DRIVER
HALF_SPAN=.206
TILT=radians(13.)
SEATED=V((0,.086,-.106))
DRIVING=('Yoke','Rockers')
ROLL=23.
ELBOW=.111
LIFT=14.


def turn_to(pose,key,orient,ray):
    world=orient@joints[key].axis
    pose.bone(key,world.rotation_difference(ray.normalized())@orient)


def wrap(pose,s,hub,radial,up,forward):
    # Each digit follows an arc around the real 70 mm padded grip instead
    # of closing into the empty palm. Flexion is solved link by link along
    # a cylinder from the established metacarpal joint.
    orient=pose.rot[name(s,'Hand')]
    for j,digit in enumerate(DIGITS[:4]):
        r=(.0131,.01315,.0128,.0117)[j]
        for k,pad in enumerate((.989,.914,.862)):
            key=name(s,digit+str(k+1))
            root=pose.pivot(key)
            off=root-hub
            a=atan2(forward.dot(off),radial.dot(off))
            before=max(.001,sqrt(forward.dot(off)**2+radial.dot(off)**2))
            # Arc chords stay tangent between knuckles as well as at tips.
            length=joints[key].length
            goal=.035+r*pad+(.0038 if k==0 else .0016)
            alpha=acos(max(-1.,min(1.,(goal*goal+before*before-length*length)/(2.*before*goal))))
            target=hub+(radial*cos(a+alpha)+forward*sin(a+alpha))*goal+up*off.dot(up)
            turn_to(pose,key,orient,target-root)


def oppose(pose,s,hub,radial,up,pressure):
    # Bring the driver’s thumb round from behind and seat the final pad over
    # the red brake or amber reverse button. Use a bent two-link saddle so
    # that pressing the soft cap changes both joints without sliding the hand.
    keys=[name(s,'Thumb'+str(i)) for i in (1,2,3)]
    orient=pose.rot[name(s,'Hand')]
    origin=pose.pivot(keys[0])
    tip=hub+up*(.084+.015*pressure)+radial*(.021-.027*pressure)+AXIS*(.079-.01168*pressure)
    distal=(up*.74-radial*.74-AXIS*.25).normalized()
    first,second,last=(joints[key].length for key in keys)
    hinge=tip-distal*last
    axis=(hinge-origin).normalized()
    reach=max(abs(first-second)+.0002,min((hinge-origin).length,first+second-.0003))
    pole=AXIS+radial*.31
    pole=(pole-axis*axis.dot(pole)).normalized()
    run=(first*first-second*second+reach*reach)/(2*reach)
    joint=origin+axis*run+pole*sqrt(max(0.,first*first-run*run))
    turn_to(pose,keys[0],orient,joint-origin)
    turn_to(pose,keys[1],orient,origin+axis*reach-joint)
    turn_to(pose,keys[2],orient,distal)


def sample(clip,u):
    pose=Pose()
    # The seated engineer braces forward of the backrest. The upper
    # arm follows each forearm instead of rotating a rigid sleeve.
    pose.points['Pelvis']=joints['Pelvis'].head-EYE+SEATED
    pose.rot['Pelvis']=Quaternion()
    for key in ['Spine','Chest','LeftClavicle','RightClavicle']:
        pose.child(key,Quaternion())
    # Raise the right shoulder and roll that hand inboard so the outside
    # of the cuff clears the parking lever and the auxiliary switch bank.
    pose.child('RightClavicle',Quaternion(-Y,radians(LIFT)))
    turn=Quaternion(AXIS,TILT*(1.-2.*u) if clip=='Yoke' else 0.)
    pressure=0. if clip=='Yoke' else u
    for s in SIDES:
        out=turn@(X*s)
        up=turn@UP
        pivot=ZERO+out*HALF_SPAN
        angle=radians(ROLL) if s==1 else 0.
        radial=out*cos(angle)+AXIS*sin(angle)
        forward=out*sin(angle)-AXIS*cos(angle)
        wrist=pivot+radial*.058-forward*.098+up*.006
        pole=(X*(ELBOW if s==1 else -.767)-UP).normalized()
        hands(pose,s,wrist,forward,radial,pole,.86,turn=radial)
        wrap(pose,s,pivot,radial,up,forward)
        oppose(pose,s,pivot,out,up,pressure)
    # These joints remain in the shared skeleton. Both the instrument and
    # needle meshes are hidden on the vehicle so the hands can work freely.
    for key in ('Turntable','Hinge','Sweep','Key'):
        pose.child(key,Quaternion())
    return pose
