"""Authored arm motion and reader choreography in metres relative to the eye."""
from handkit import *
from kinematics import Pose, hands, smooth, rpy, channels, TAU
from mathutils import Quaternion

def ease(t,a,b): return smooth((t-a)/(b-a))
def window(t,a,b,c,d): return ease(t,a,b)*(1-ease(t,c,d))
def swing(axis,amount): return Quaternion(TO_GRIP@axis,amount)

def carry(pose,wr,angles,turn,fold,phase,press):
    q=rpy(*angles)
    pole=V((-.96,-.43,-.83))
    hands(pose,-1,wr,q@Y,q@(-X),pole,1.36,turn=q@(-X))
    orient=pose.rot['LeftHand']
    # Each digit fits a different diameter on the grip. The thumb crosses
    # behind the handle to reach the physical key from the wearer's side.
    for j,pressure in ((2,1.27),(3,1.133)):
        load=pressure*(.93+j*.056)
        turns=[motion.ry(-load*.44)@motion.rx((1.5-j)*.021),motion.ry(-load*.619),motion.ry(-load*.402)]
        for k,rotation in enumerate(turns):
            pose.child(name(-1,DIGITS[j]+str(k+1)),rotation)
    thumb=[(.029,.011,.021),(.031,.00775+.00394*press,-.002),(.008,.001+.007*press,-.026)]
    for j,d in enumerate(thumb):
        key='LeftThumb'+str(j+1)
        ray=(TO_GRIP@V(d)).normalized()
        pose.bone(key,orient@joints[key].axis.rotation_difference(ray))
    pose.child('Turntable',swing(Z,turn))
    pose.child('Hinge',swing(X,fold))
    pose.child('Sweep',swing(Z,phase))
    pose.child('Key',swing(X,.22*press))

def free_hand(pose,wr,direction,back,curl,point,panel):
    pole=V((.872,-.195,-.942))
    def set_at(p):
        hands(pose,1,p,V(direction).normalized(),V(back).normalized(),pole,
              curl,point=point,turn=V(back).normalized())
    set_at(wr)
    if panel>0.:
        tip=pose.transform('RightIndex3',end(1,'Index3'))
        goal=V((.149,.584,-.073))
        set_at(wr+(goal-tip)*panel)
    # The empty glove reaches around a handle. Its thumb opposes the fingers
    # instead of crossing the space occupied by the index and middle pads.
    grip_amount=ease(curl,.3,1.22)
    axis=joints['RightHand'].axis
    z=X.cross(axis).normalized()
    canon=Matrix((-axis.cross(z),axis,z)).transposed()
    # Opposition originates at the thumb saddle. The pad rotates inwards
    # while the folded fingertips travel towards the palm in a shallow arc.
    easy=[(.023,.023,.019),(.029,.018,.001),(.015,.012,-.019)]
    grasp=[(.025,.019,.019),(.028,.010,-.004),(.007,.003,-.026)]
    base=pose.rot['RightHand']
    for j,d in enumerate(easy):
        key='RightThumb'+str(j+1)
        aim=V(d).lerp(V(grasp[j]),grip_amount)
        target=base@joints[key].axis.rotation_difference(canon@aim.normalized())
        pose.bone(key,pose.rot[key].slerp(target,.69+.31*grip_amount))
    # Let the fingers fan toward the little finger in a loose hand.
    relaxed=(1.-ease(curl,.40,.83))*(1.-ease(point,.13,.43))
    if relaxed>0.:
        previous=dict(pose.rot)
        for j in range(4):
            for i,amount in enumerate((.44,.619,.402)):
                key=name(1,DIGITS[j]+str(i+1))
                local=previous[joints[key].parent].inverted()@previous[key]
                delta=motion.ry((j-1.3)*.072*amount*relaxed)
                pose.child(key,local@delta)

def sample(clip,u):
    import pilot_grip
    if clip in pilot_grip.DRIVING:
        return pilot_grip.sample(clip,u)
    pose=Pose()
    pose.points['Pelvis']=joints['Pelvis'].head-EYE
    pose.rot['Pelvis']=Quaternion()
    for key in ['Spine','Chest','LeftClavicle','RightClavicle']:
        pose.child(key,Quaternion())
    beat=TAU*u
    wave=sin(beat)
    breath=sin(beat+.43)
    pulse=clip=='Survey'
    building=clip in ('Build','Place','Lift')
    resting=clip in ('Poise','Cabin')
    left=V((-.319,.192,-.473))
    right=V((.373,.306,-.247))
    pitch,roll,yaw=-.23,.132,-.072
    forward=V((-.364,.832,.298))
    back=V((.561,-.128,.843))
    curl=.512
    point=press=rotate=unfold=contact=0.
    sweep=.62
    if resting:
        left+=V((-.002*wave,.0025*breath,.004*wave))
        if clip=='Cabin':
            right=V((.364,.297,-.279))
            forward=V((-.45,.84,.292))
            back=V((.251,-.102,.984))
            curl=.327
        else:
            right=V((.381,.311,-.235))
            forward=V((-.435,.823,.305))
            back=V((.495,-.146,.91))
            curl=.412
        right+=V((.0035*wave,.005*breath,.005*wave))
        back.y+=.044*breath
        forward.z+=.035*wave
        curl+=.049*sin(beat*2)+.035*breath
    if clip in ('Stride','Run'):
        hard=clip=='Run'
        strength=1. if hard else .58
        a=sin(beat-.42)
        b=sin(2*beat-1.13)
        c=cos(beat-.171)
        left+=V((-.031-.033*c,.032-.045*a,.014-.044*a+.009*b))*strength
        if hard:
            left+=V((-.029,.011,.043))
            pitch+=.079-.062*a
        right+=V((.038*c,.012+.064*a,.011+.052*a+.008*b))*strength
        if hard:
            right+=V((-.018,.018,.031))
            forward=V((-.494,.843,.366+.123*a))
            back=V((.783,-.19,.61))
            curl=.951+.057*sin(beat+.19)
        else:
            forward.z+=.093*sin(beat+.27)
            curl=.613+.045*breath
    if clip=='Float':
        left=V((-.374-.012*wave,.299+.005*breath,-.348+.008*breath))
        pitch,roll,yaw=-.169,.039,-.158
        right=V((.371+.009*wave,.338-.012*breath,-.191+.008*wave))
        forward=V((-.251-.038*wave,.931,.283+.025*breath))
        back=V((.642,-.173,.816))
        curl=.126+.022*wave
    if clip=='Touchdown':
        follow=ease(u,.03,.30)
        catch=window(u,.27,.55,.59,1.)
        left=left.lerp(V((-.381,.301,-.354)),1.-follow)+V((-.02,.022,.044))*catch
        right=right.lerp(V((.369,.341,-.19)),1.-follow)
        right+=V((.018,.013,.056))*catch
        right.z-=.061*window(u,.086,.27,.302,.531)
        curl=.264+.633*window(u,.057,.282,.336,.764)+.248*ease(u,.73,1.)
    if pulse or building:
        if pulse:
            held=window(u,0.,.244,.754,1.)
            reveal=window(u,.075,.317,.664,.892)
            flip=window(u,.13,.337,.697,.863)
            press=window(u,.234,.305,.365,.429)
            sweep+=TAU*ease(u,.29,.713)
            pulse_peak=window(u,.301,.379,.38,.468)
            raised=V((-.311,.362,-.298))
            target=V((-.031,.062,-.031))
            raised.z-=.012*pulse_peak
            raised.y+=.011*pulse_peak
            right+=V((-.013,.026,.013))*held
            forward.z+=.049*held
        else:
            held=ease(u,.0,.91) if clip=='Lift' else 1.
            reveal=ease(u,.117,.75) if clip=='Lift' else 1.
            flip=ease(u,.213,.99) if clip=='Lift' else 1.
            raised=V((-.351,.321,-.302))
            target=V((-.029,.04,-.007))
            # The operator keeps the reader tucked aside for placement.
            right+=V((.014,.015,.017))*held
            forward=forward.lerp(V((-.249,.927,.213)),held)
            curl+=.274*held
            point+=.342*held
            if clip=='Build':
                raised+=V((.0028*wave,.0032*breath,.0031*wave))
                sweep+=.045*wave
                right+=V((.003*wave,-.005*breath,.003*wave))
            elif clip=='Place':
                press=window(u,.052,.277,.375,.579)
                sweep+=.683*window(u,.065,.324,.41,.991)
                hit=window(u,0.,.358,.421,.981)
                raised.z-=.01*window(u,.15,.33,.36,.672)
                right+=V((-.018,.076,.042))*hit
                curl+=.175*hit
                point+=.812*hit
                forward.z+=.133*hit
        left=left.lerp(raised,held)
        left.x-=.041*sin(pi*held)
        pitch,roll,yaw=V((pitch,roll,yaw)).lerp(target,held)
        rotate=.409*reveal
        unfold=radians(63.7)*flip
    if clip in ('Reach','Grab'):
        pressing=clip=='Reach'
        reach=window(u,.009,.447,.571,1.)
        close=window(u,.276,.529,.635,.923)
        release=window(u,.053,.291,.339,.598)
        right=right.lerp(V((.236,.407,-.139) if pressing else (.252,.388,-.122)),reach)
        right.x+=.039*sin(pi*reach)
        right.z+=.017*sin(pi*reach)
        if pressing:
            curl+=reach*.351
            point=1.222*window(u,.049,.329,.65,.978)
            contact=window(u,.272,.421,.564,.733)
            forward=forward.lerp(V((-.526,.846,.241)),reach)
            back=back.lerp(V((.124,-.299,.967)),reach)
        else:
            right.y-=.057*window(u,.536,.711,.78,.976)
            right.z-=.027*close
            curl+=.815*close-.383*release
            forward=forward.lerp(V((-.244,.906,.197)),reach)
            back=back.lerp(V((.912,-.129,.232+.374*close)),reach)
    carry(pose,left,(pitch,roll,yaw),rotate,unfold,sweep,press)
    free_hand(pose,right,forward,back,curl,point,contact)
    return pose

def present(rig,clip,u):
    pose=sample(clip,u)
    for key,position,rotation in channels(rig,pose):
        b=rig.pose.bones[key]
        b.rotation_mode='QUATERNION'
        b.location=position
        b.rotation_quaternion=rotation
    bpy.context.view_layer.update()
    return pose
