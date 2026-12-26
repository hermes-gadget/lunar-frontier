"""Traverse performance controls and motion sampling, 30 frames per second.

Clips run in place. The route follower advances the actor in Godot. During
stance the contact point rolls from heel to toe at a matching inverse speed.
"""
from math import pi, cos, sin, sqrt, radians, atan2, acos
from mathutils import Quaternion, Matrix
from rig import X,Y,Z,V,SIDES,DIGITS,joints,head,name,end

TAU=2*pi
RATE=30
WALKS={
    # forward speed, frames per complete cycle, frames on one boot
    'Walk':(1.15,32,19),
    'Lope':(1.9,44,11),
}
ROLES=('Inez','Sam','Noor')
CLIPS={'Walk':32,'Lope':44,'Crouch':93,'Seated':130,'Inspect':139}
for j,k in enumerate(ROLES):
    CLIPS['Idle'+k]=[177,206,196][j]
    CLIPS['Operate'+k]=[104,122,134][j]

def smooth(t):
    t=max(0.,min(t,1.))
    return t*t*(3.-2.*t)

def rx(a): return Quaternion(X,a)
def ry(a): return Quaternion(Y,a)
def rz(a): return Quaternion(Z,a)
def rpy(pitch=0.,roll=0.,yaw=0.): return rz(yaw)@ry(roll)@rx(pitch)

def axes(forward,hint):
    a=forward.normalized()
    n=a.cross(hint).normalized()
    assert n.length>.99
    return Matrix((a,n.cross(a),n)).transposed()

def aim(key,direction,hint,rest_hint=X):
    return (axes(direction,hint)@axes(joints[key].axis,rest_hint).transposed()).to_quaternion()

def whole_foot(s,base_y,angle,tip,height,stance,yaw,x):
    # Project tread samples onto the ground, including the compliant forefoot.
    ankle=head(s,'Foot')
    ball=head(s,'Toe')
    q=rz(yaw)@rx(angle)
    r=rz(yaw)@rx(tip)
    def sole(y):
        p=V((ball.x if y>ball.y else ankle.x,y,0.))
        blend=smooth((y-.065)/.08)
        return (q@(p-ankle)).lerp(q@(ball-ankle)+r@(p-ball),blend)
    low=min(sole(y).z for y in (-.104,-.025,.046,.064,.077,.088,.102,.115,.13,.145,.181,.201))
    # Keep the pivot under the active tread as the heel lifts.
    ref=-.104 if angle>0 else .162
    delta=sole(ref)-rz(yaw)@V((ball.x-ankle.x if ref>ball.y else 0,ref-ankle.y,-ankle.z))
    p=V((x-delta.x,base_y-delta.y,height-low))
    return p,q,r,stance

def gait(s,u,action):
    speed,frames,load=WALKS[action]
    outside=action=='Lope'
    frac=load/frames
    length=speed*frames/RATE
    contact=length*frac
    phase=(u if s==1 else u+.5)%1
    down=phase<=frac
    start=.127 if outside else .164
    push=-.399 if outside else -.438
    yaw=-s*(.079 if outside else .056)
    x=s*(.142 if outside else .103)
    if down:
        t=phase/frac
        path=contact*(.5-t)
        heel=start*(1-smooth(t/.279))
        rise=push*smooth((t-.637)/.363)
        pitch=heel+rise
        tip=heel+rise*.037
        lift=0.
    else:
        t=(phase-frac)/(1-frac)
        # Cubic crossing with the same velocity as the planted foot at release.
        path=contact*(smooth(t)-.5)-length*(1-frac)*t*(1-t)*(1-2*t)
        lift=(.192 if outside else .109)*sin(pi*t)**1.57*(1.+.318*cos(pi*t))
        pitch=push+(start-push)*smooth((t-.117)/.746)-.157*sin(2*pi*t)
        tip=pitch+(push*.037-push)*(1-smooth(t/.246))
        x+=s*(.038 if outside else .019)*sin(pi*t)**1.8
    return whole_foot(s,path-.016,pitch,tip,lift,down,yaw,x)

def gait_body(u,action):
    outside=action=='Lope'
    speed,frames,load=WALKS[action]
    frac=load/frames
    phase=u%.5
    sway=cos(TAU*(u-frac*.5))
    advance=sin(TAU*(frac*.5-u))
    if outside:
        if phase<=frac:
            # Soft knee compression under the mass of the pack.
            height=.926-.036*4*(phase/frac)*(1-phase/frac)
        else:
            # Unsupported flight follows lunar acceleration between steps.
            dt=(phase-frac)*frames/RATE
            airborne=(.5-frac)*frames/RATE
            height=.926+.5*1.62*dt*(airborne-dt)
    else:
        height=.94+.021*cos(2*TAU*(u-.25*frac-.086))
    p=V((.029*sway,-.023,height))
    q=rpy(-.052 if outside else -.035,.043*sway,.127*advance)
    return p,q,advance,sway

class Pose:
    def __init__(self):
        self.points={}
        self.rot={}
        self.reach={}
        self.contact={}
    def pivot(self,key):
        j=joints[key]
        return self.points[j.parent]+self.rot[j.parent]@(j.head-joints[j.parent].head)
    def bone(self,key,rotation):
        self.points[key]=self.pivot(key)
        self.rot[key]=rotation
    def child(self,key,delta):
        self.bone(key,self.rot[joints[key].parent]@delta)
    def transform(self,key,p):
        return self.points[key]+self.rot[key]@(p-joints[key].head)
    def solve(self,first,second,target,pole,roll,twist=0.):
        a=self.pivot(first)
        d=(target-a).normalized()
        l1,l2=joints[first].length,joints[second].length
        length=(target-a).length
        self.reach[first]=length/(l1+l2)
        arm=first.endswith('Arm')
        distance=min(l1+l2-.0005,max(abs(l1-l2)+.0001,length))
        run=(l1*l1-l2*l2+distance*distance)/(2*distance)
        side=(pole-d*d.dot(pole)).normalized()
        elbow=a+d*run+side*sqrt(max(0,l1*l1-run*run))
        ray=(a+d*distance-elbow).normalized()
        if arm:
            # A projected outward axis avoids rolling the upper sleeve when
            # the forearm pronates to turn a knob or reveal the wrist display.
            upper=aim(first,elbow-a,roll)
            lower=aim(second,ray,roll)
        else:
            normal=d.cross(side).normalized()
            upper=aim(first,elbow-a,normal)
            lower=aim(second,ray,normal)
        self.bone(first,upper)
        if arm:
            sign=1 if first.startswith('Right') else -1
            mid=(joints[first].axis+joints[second].axis).normalized()
            guard=(axes(d,-side)@axes(mid,Y).transposed()).to_quaternion()
            self.bone(name(sign,'ElbowGuard'),guard)
            if isinstance(twist,V):
                lower=aim(second,ray,twist,X*sign)
            else: lower=Quaternion(ray,twist)@lower
        self.bone(second,lower)

def hands(pose,s,wr,dir_,back,pole,curl,point=0.,turn=0.):
    upper=name(s,'Arm')
    fore=name(s,'Forearm')
    hand=name(s,'Hand')
    pose.solve(upper,fore,wr,pole,X,turn)
    handrot=aim(hand,V(dir_),V(back),X*s)
    pose.bone(hand,handrot)
    for j,digit in enumerate(DIGITS):
        if j==4:
            angles=[rx(-.18*curl+.21*point),rx(-.52*curl),ry(.27*s*curl)]
        else:
            amount=curl*(.93+j*.056)
            if j==0: amount-=point*.85
            angles=[ry(s*amount*.44)@rx((1.5-j)*.021),ry(s*amount*.619),ry(s*amount*.402)]
        for k,rotation in enumerate(angles):
            pose.child(name(s,digit+str(k+1)),rotation)

def legs(pose,root,hips,feet):
    # Prevent baked foot sliding. A fully extended planted leg can lower the
    # hip, while a swinging foot may lift further to bring it within reach.
    limits={}
    for s in SIDES:
        a=root+hips@(head(s,'Thigh')-joints['Pelvis'].head)
        f,_,_,loaded=feet[s]
        reach=joints[name(s,'Thigh')].length+joints[name(s,'Shin')].length-.0018
        rise=sqrt(max(0.,reach**2-(a.x-f.x)**2-(a.y-f.y)**2))
        limits[s]=rise
        if loaded: root.z=min(root.z,f.z+rise-(a.z-root.z))
    pose.points['Pelvis']=root
    pose.rot['Pelvis']=hips
    for s in SIDES:
        f,q,r,loaded=feet[s]
        a=pose.pivot(name(s,'Thigh'))
        f.z=max(f.z,a.z-limits[s])
        pose.solve(name(s,'Thigh'),name(s,'Shin'),f,V((s*.089,1,0)),X)
        pose.bone(name(s,'Kneecap'),pose.rot[name(s,'Thigh')].slerp(pose.rot[name(s,'Shin')],.5))
        pose.bone(name(s,'Foot'),q)
        pose.bone(name(s,'Toe'),r)
        pose.contact[s]=loaded

def stance(pose,u,key):
    angle=u*TAU
    if key in WALKS:
        p,q,advance,sway=gait_body(u,key)
        feet={s:gait(s,u,key) for s in SIDES}
    else:
        seated=key=='Seated'
        squat=key=='Crouch'
        op=key.startswith('Operate')
        idx=ROLES.index(key[4:]) if key.startswith('Idle') else 0
        wave=sin(angle+.37*idx)
        advance,sway=0.,0.
        pulses=.5+.5*wave
        if seated:
            p=V((.009*wave,-.094,.651))
            q=rpy(.084,.012*wave,.014*sin(angle))
        elif squat:
            p=V((-.022+.014*wave,-.176,.612+.024*pulses))
            q=rpy(-.193,.044,.072)
        else:
            p=V(((.014 if op else .024)*wave,-.024 if op else -.026,.954+.0064*wave-.007*op))
            q=rpy(-.055 if op else -.026,.043*wave,.026*cos(angle+idx*.41))
        feet={}
        for s in SIDES:
            x=s*(.18 if squat else .14)
            y=.417+.018*s if seated else (.165*s if squat else (.093*s if op else (.055+.013*idx)*s))
            if squat and s<0:
                feet[s]=whole_foot(s,-.244,-.57,-.053,0.,True,.19,x)
            else:
                feet[s]=whole_foot(s,y-.018,0.,0.,0.,True,-s*(.178 if squat else .111),x)
    legs(pose,p,q,feet)
    return advance,sway

def sample(key,u):
    pose=Pose()
    angle=u*TAU
    wave,beat=sin(angle),sin(2*angle+.76)
    advance,sway=stance(pose,u,key)
    root=pose.points['Pelvis']
    squat=key=='Crouch'
    seat=key=='Seated'
    work=key.startswith('Operate')
    glance=key=='Inspect'
    walk=key in WALKS
    if walk:
        outside=key=='Lope'
        lean=-.142 if outside else -.077
        chest=rpy(lean-.019*cos(2*angle),-.046*sway,-.118*advance)
        aim_head=rpy(-.062-.017*cos(2*angle),-.022*sway,.019*advance)
    elif squat:
        chest=rpy(-.48+.036*wave,.059,.135*beat)
        aim_head=rpy(-.718+.045*beat,.043,.131*beat)
    elif seat:
        chest=rpy(-.058-.036*beat,.018*wave,.035*wave)
        aim_head=rpy(-.366-.144*wave,.025,.113*sin(angle+.82))
    elif work:
        chest=rpy(-.173-.044*wave,.028*beat,.061*beat)
        aim_head=rpy(-.289-.091*beat,-.021,.127*sin(angle+.91))
    elif glance:
        chest=rpy(-.087-.034*beat,.019,.084)
        aim_head=rpy(-.361-.131*wave,-.09,.169+.064*beat)
    else:
        profile=ROLES.index(key[4:])
        chest=rpy([-.055,-.04,-.012][profile]+.021*beat,-.039*wave,.052*wave)
        aim_head=rpy([-.102,-.052,.014][profile]+.041*beat,-.041*wave,
                    .25*sin(angle+[.3,1.2,2.46][profile])+.066*beat)
    pose.bone('Spine',pose.rot['Pelvis'].slerp(chest,.568))
    pose.bone('Chest',chest)
    # Head stays balanced over the pressure ring during body movements.
    pose.bone('Neck',chest.slerp(aim_head,.521))
    pose.bone('Head',aim_head)
    pose.child('FaceShield',rx(0. if work else 1.233))
    # The eyes lead the next head turn. Blink intervals remain independent of
    # footfall frequency, so a repeating short stride never induces a wink.
    if walk:
        blink=0.
        gaze_yaw=.014*sin(angle)
        gaze_pitch=-.019
    else:
        marks={'IdleInez':(91,),'IdleSam':(52,174),'IdleNoor':(77,151),'Inspect':(109,),
          'Seated':(81,),'OperateInez':(55,),'OperateSam':(86,),'OperateNoor':(64,),'Crouch':(39,)}
        blink=0.
        for mark in marks[key]:
            dt=CLIPS[key]*u-mark
            blink=max(blink,smooth((dt+2.4)/2.21)*smooth((3.68-dt)/3.44))
        gaze_yaw=.034*cos(angle+.661)+.017*sin(angle*3)+(.042 if glance else .0)
        gaze_pitch=(-.064 if seat or work or glance else -.009)+.021*sin(2*angle)
    for s in SIDES:
        pose.child(name(s,'Eye'),rpy(gaze_pitch,0.,gaze_yaw+.012*s))
        pose.child(name(s,'Lid'),rx(-.39*blink))
        pose.child(name(s,'Clavicle'),ry(s*(.037 if walk else .024)+.034*beat))
    for s in SIDES:
        pole=V((s*.614,-1,-.312))
        back=X*s
        direction=V((-.062*s,.193,-1))
        curl=.283+.052*beat
        point=turn=0.
        if walk:
            wr=V((root.x*.75+s*.358,.085-(.192 if outside else .219)*s*advance,
                  root.z-.058+(.066 if outside else .031)*advance*advance-.045*s*advance))
            direction=V((-.055*s,.281-.272*s*advance,-1.))
            curl=.469 if outside else .314
        elif seat:
            wr=V((.104*s+.019*sin(angle+2*s),.382+.013*sin(3*angle+s),1.013+.009*sin(6*angle+2*s)))
            direction=V((-.222*s,.973,-.153))
            back=Z
            pole=V((s*.918,-.269,-.813))
            curl=.128+.171*sin(6*angle+.73*s)
            turn=-s*1.016
        elif squat:
            wr=V((s*.294,.342+.031*s*wave,.716+.046*s*beat))
            direction=V((-.326*s,.793,-.68))
            back=V((s*.763,0,.678))
            curl=.515+.192*wave*s
            point=.312 if s==1 else 0
            pole=V((s*.621,-.528,-.829))
            turn=-s*.493
        elif work:
            job=ROLES.index(key[7:])
            hand_phase=angle*(2 if job==0 else 1)+s*1.14
            wr=V((s*.153+.04*sin(hand_phase),.472+.056*cos(hand_phase),
               1.188+.047*s+.073*sin(hand_phase+.811)))
            direction=V((-.24*s,1.,-.082+.18*beat))
            back=V((s*.642,0,.764))
            pole=V((s*.699,-.383,-1))
            curl=.579+.31*sin(hand_phase)
            turn=-s*.749
            if s==1: point=[.13,.52,.838][job]
        elif glance:
            if s<0:
                wr=V((-.01,.469,1.24+.021*wave))
                direction=V((.847,.562,-.068))
                back=V((.04,-.228,.991))
                turn=back
                curl=.633
            else:
                w=head(-1,'Hand')
                axis=(head(-1,'Forearm')-w).normalized()
                n=V((-.998,0,.039))
                n=(n-axis*axis.dot(n)).normalized()
                dial=w.lerp(head(-1,'Forearm'),.532)+n*.102
                tgt=pose.transform('LeftForearm',dial)
                wr=tgt+V((.162+.007*beat,-.008,.116+.014*sin(5*angle)))
                direction=V((-.831,.142,-.371))
                back=V((-.398,-.534,.83))
                point=1.201
                curl=1.14
                turn=back
            pole=V((.74,.947,-.308)) if s>0 else V((-.667,-.149,-.96))
        else:
            job=ROLES.index(key[4:])
            base=[.361,.346,.344][job]
            wr=V((root.x+s*base,.089+.035*s+.016*beat,root.z-.062+.015*s*wave))
            curl=[.481,.295,.321][job]+.094*beat
        hands(pose,s,wr,direction,back,pole,curl,point,turn)
        if glance and s==1:
            # Enforce the actual pad contact after all three phalanges turn.
            contact=.007+.012*(1.+sin(5*angle))
            position=tgt+(pose.rot['LeftForearm']@n)*contact
            delta=position-pose.transform('RightIndex3',end(1,'Index3'))
            hands(pose,s,wr+delta,direction,back,pole,curl,point,turn)
    return pose

def channels(rig,pose):
    for key,j in joints.items():
        rest=rig.data.bones[key].matrix_local.to_quaternion()
        q=pose.rot[key]
        if j.parent: q=pose.rot[j.parent].inverted()@q
        delta=(rest.inverted()@q@rest).normalized()
        if delta.w<0: delta.negate()
        anchor=rest.inverted()@(pose.points[key]-j.head) if not j.parent else V((0,0,0))
        yield key,anchor,delta

def present(rig,key,u):
    import bpy
    pose=sample(key,u)
    for joint,location,rotation in channels(rig,pose):
        bone=rig.pose.bones[joint]
        bone.location=location
        bone.rotation_mode='QUATERNION'
        bone.rotation_quaternion=rotation
    bpy.context.view_layer.update()
    return pose
