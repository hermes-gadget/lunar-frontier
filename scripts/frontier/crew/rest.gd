extends SkeletonModifier3D
## A loose seat still uses Traverse's planted feet, hips and breathing.
## Reach the tray, glance at a watch or lift the real cup at that seat.
## Sample the saved watch clock so the poses pause and resume with a meal.
const DIAL:=Vector3(-.424,1.035,.004)
var _portrait:BoneAttachment3D
var _slot:int
var station:=""
var _work:=false
var _sitting:=false
var _height:=1.
var _blend:=0.
var _spine:int
const TIPS:=[.021,.023,.021,.019]
# Exposed keycap / front lip height and reach, relative to the floor
# marker. See art/interiors/work.py and art/settlement/research.py.
const SURFACES:={"workbench":Vector2(.919,.516),"lab":Vector2(.915,.519),
	"observatory":Vector2(.960,.620),"workshop":Vector2(1.007,.696),
	"crew_wing":Vector2(.921,.501),"control":Vector2(.921,.501)}
var _dining:=false
var passenger:=false
var _when:=0.
var _time_left:=0.
var _limbs:=[]
var _head:int
var _chest:int
var _eyes:=[]
var _focus:=Vector3.INF
var _cup:MeshInstance3D
var _place:=Transform3D.IDENTITY

func setup(slot:int,joint:BoneAttachment3D)->void:
	_slot=slot
	_portrait=joint
	var rig:=get_skeleton()
	_spine=rig.find_bone(&"Spine")
	_head=rig.find_bone(&"Head")
	_chest=rig.find_bone(&"Chest")
	for side in ["Left","Right"]:
		_eyes.append([rig.find_bone(side+"Eye"),rig.find_bone(side+"Lid")])
		var fingers:=[]
		for digit in ["Index","Middle","Ring","Little","Thumb"]:
			for j in 3:fingers.append(rig.find_bone(side+digit+str(j+1)))
		_limbs.append([rig.find_bone(side+"Arm"),rig.find_bone(side+"Forearm"),rig.find_bone(side+"Hand"),fingers])
	active=false

func set_down()->void:
	if is_instance_valid(_cup):_cup.transform=_place
	_cup=null

func _exit_tree()->void:
	set_down()

func sample(art,p:Dictionary,focus:Vector3,cup:MeshInstance3D,dt:=0.)->void:
	_portrait.visible=art.inside
	if art.inside:
		art._layers.Headset.visible=false
		art._layers.Shade.visible=false
	_dining=p.post.get("dining",false)
	_sitting=art.activity==&"seated"
	var bench:bool=art.inside and station in SURFACES and (art.activity==&"operate" or (_sitting and not _dining and not p.post.get("lounge",false)))
	if bench!=_work:
		_work=bench
		_blend=0.
	_blend=_blend+dt if dt>0. else 1.
	_height=art._model.scale.y
	active=bench or (art.inside and _sitting and (_dining or p.post.get("lounge",false)))
	_when=p.elapsed
	_time_left=p.timer
	_focus=focus
	if active:
		influence=smoothstep(.24,.86,p.seat) if _sitting else smoothstep(0.,.31,_blend)
	if not active or _slot!=2 or not _dining or not is_instance_valid(cup) or not cup.visible:
		set_down()
	elif _cup!=cup:
		set_down()
		_cup=cup
		_place=cup.transform

func _orient(rig:Skeleton3D,id:int,world:Basis)->void:
	var parent:=rig.get_bone_global_pose(rig.get_bone_parent(id))
	var q:=(parent.basis.inverse()*world).orthonormalized().get_rotation_quaternion()
	rig.set_bone_pose_rotation(id,q)

func _bend(rig:Skeleton3D,id:int,next:int,target:Vector3)->void:
	var bone:=rig.get_bone_global_pose(id)
	var from:=rig.get_bone_global_pose(next).origin-bone.origin
	_orient(rig,id,Basis(Quaternion(from.normalized(),(target-bone.origin).normalized()))*bone.basis)

# Solve a two-link chain with an outward elbow pole. Turn the forearm
# about its own axis to read the dial without displacing the wrist.
func _arm(rig:Skeleton3D,index:int,target:Vector3,palm:Basis,curl:float,read:=0.)->void:
	var ids:Array=_limbs[index]
	var upper:int=ids[0]
	var lower:int=ids[1]
	var hand:int=ids[2]
	var s:=1. if index else -1.
	var shoulder:=rig.get_bone_global_pose(upper).origin
	var elbow:=rig.get_bone_global_pose(lower).origin
	var wrist:=rig.get_bone_global_pose(hand).origin
	var left:=shoulder.distance_to(elbow)
	var right:=elbow.distance_to(wrist)
	var ray:=(target-shoulder).normalized()
	var length:=clampf(target.distance_to(shoulder),absf(left-right)+.001,left+right-.001)
	var along:=(length*length+left*left-right*right)/(2.*length)
	var pole:=Vector3(.41*s,-.69,.91).lerp(Vector3(-.72,-.51,.19),read).slide(ray).normalized()
	var hinge:=shoulder+ray*along+pole*sqrt(maxf(0.,left*left-along*along))
	_bend(rig,upper,lower,hinge)
	_bend(rig,lower,hand,target)
	if read>.001:
		var arm:=rig.get_bone_global_pose(lower)
		var dial:=arm*(rig.get_bone_global_rest(lower).affine_inverse()*DIAL)
		var axis:=hinge.direction_to(target)
		var normal:=(dial-hinge).slide(axis).normalized()
		var turn:=normal.signed_angle_to(Vector3(0.,.84,.53).slide(axis).normalized(),axis)
		_orient(rig,lower,Basis(axis,turn*read)*arm.basis)
	_orient(rig,hand,palm*rig.get_bone_global_rest(hand).basis)
	for j in ids[3].size():
		var id:int=ids[3][j]
		var base:=rig.get_bone_rest(id).basis.get_rotation_quaternion()
		var bend:float=[.34,.69,.42][j%3]*curl
		if j>=12:bend*=.24
		else:bend+=(j/3)*.028*(1.-curl)
		rig.set_bone_pose_rotation(id,base*Quaternion(Vector3.BACK,s*bend))

func _gaze(rig:Skeleton3D,target:Vector3,tilt:float)->void:
	var eye:=rig.get_bone_global_pose(_head).origin+Vector3(0.,.125,-.088)
	var ray:=eye.direction_to(target)
	var pitch:=clampf(asin(ray.y)*.86,-.63,.13)
	var turn:=clampf(atan2(-ray.x,-ray.z)*.92,-.83,.83)
	var frame:=Basis.from_euler(Vector3(pitch+.024*cos(_when*2.65),turn,tilt))
	_orient(rig,_head,frame*rig.get_bone_global_rest(_head).basis)
	for pair in _eyes:
		var pupil:int=pair[0]
		var lid:int=pair[1]
		var to:=frame.inverse()*rig.get_bone_global_pose(pupil).origin.direction_to(target)
		var look:=Vector3(clampf(asin(to.y),-.13,.086),clampf(atan2(-to.x,-to.z),-.13,.13),0.)
		_orient(rig,pupil,frame*Basis.from_euler(look)*rig.get_bone_global_rest(pupil).basis)
		# The original blink track rotates about local X. Keep those blinks
		# and let the upper lids settle over a downward gaze.
		var base:=rig.get_bone_rest(lid).basis.get_rotation_quaternion()
		var amount:=base.angle_to(rig.get_bone_pose_rotation(lid))
		var soft:=.039+.046*smoothstep(.1,.55,-pitch)
		rig.set_bone_pose_rotation(lid,base*Quaternion(Vector3.RIGHT,-maxf(amount,soft)))

func _window(t:float,begin:float,end:float,fade:=.82)->float:
	return smoothstep(begin,begin+fade,t)*smoothstep(end,end-fade,t)*smoothstep(.82,2.,_time_left)

func _process_modification_with_delta(_dt:float)->void:
	var rig:=get_skeleton()
	if _work:
		_bench(rig)
		return
	var period:float=[13.8,9.65,16.4][_slot]
	var t:=fposmod(_when,period)
	var read:=_window(t,1.44,6.21) if _slot==0 else 0.
	var talk:=_window(t,1.63,5.92) if _slot==1 and _dining else 0.
	var lift:=_window(t,2.32,7.12,1.13) if is_instance_valid(_cup) else 0.
	var reach:=_window(t,1.24,8.19,.79) if is_instance_valid(_cup) else 0.
	var lean:=.047+.086*read+.043*talk+.071*reach+.023*sin(_when*1.11)
	var chest:=rig.get_bone_global_pose(_chest).basis
	_orient(rig,_chest,Basis.from_euler(Vector3(-lean,.082*read-.075*talk,.028*cos(t*.93)))*chest)
	var subject:=Vector3(.08,.81,-.41)
	if _focus.is_finite():
		var listen:=_window(fposmod(t+1.83*_slot,9.),.19,7.48,.67)
		subject=subject.lerp(rig.to_local(_focus),listen)
	if not _dining:
		subject=Vector3(.09,.74,-.72)
		if passenger:
			subject=Vector3(.17*sin(_when*.8),1.25,-1.3)
			if _focus.is_finite():subject=subject.lerp(rig.to_local(_focus),.84)
	var tilt:=.032*cos(t*.82)-.085*read+.061*lift
	for i in 2:
		var s:=1. if i else -1.
		var phase:=t+1.24*s+_slot*2.84
		var ease:=.5+.5*cos(.82*phase)
		var target:=Vector3((.206+.037*ease)*s,.857+.016*ease,-.136-.035*ease)
		if not i:target+=Vector3(-.025,.015,.039)
		if i and is_instance_valid(_cup):target+=Vector3(-.04,.012,.018)
		var pose:=Vector3(1.38+.04*ease,(.35-.42*ease)*s,0.)
		var roll:=1.17*s
		var curl:=.22+.13*ease
		if not _dining:
			target=Vector3(.187*s,.76+.012*ease,-.11)
			pose=Vector3(1.39,.41*s,0.)
		if i==0 and read>0.:
			target=target.lerp(Vector3(-.042,1.029,-.346),read)
			pose=pose.lerp(Vector3(1.68,-1.03,.04),read)
			roll=lerpf(roll,-1.03,read)
			curl=lerpf(curl,.52,read)
		if i==1 and talk>0.:
			target=target.lerp(Vector3(.161+.05*sin(2.06*t),.99+.034*sin(2.78*t),-.284),talk)
			pose=pose.lerp(Vector3(1.84,.43+.19*cos(t*2.),.07),talk)
			roll=lerpf(roll,-.84,talk)
			curl=lerpf(curl,.12,talk)
		if i==1 and reach>0.:
			var start:=rig.to_local(_cup.get_parent_node_3d().to_global(_place.origin))
			var at:=start.lerp(Vector3(.125,.978+.009*cos(t*2.),-.301),lift)
			at.y+=.029*sin(PI*lift)
			_cup.global_position=rig.to_global(at)
			# Approach the handle from the side. A straight reach cuts
			# through the rim on the way out and back.
			var across:=smoothstep(.08,.76,reach)
			var settle:=smoothstep(.68,1.,reach)
			target.x=lerpf(target.x,at.x+.137,across)
			target.z=lerpf(target.z,at.z+.113,settle)+.059*sin(PI*reach)
			target.y=lerpf(target.y,at.y+.052,settle)+.094*sin(PI*reach)
			pose=pose.lerp(Vector3(PI*.5,.0,0.),reach)
			roll=lerpf(roll,.02,reach)
			curl=lerpf(curl,.94,_window(t,1.9,7.69,.36))
			subject=subject.lerp(at+Vector3.UP*.08,_window(t,1.17,5.48,.94))
		elif i==1 and is_instance_valid(_cup):_cup.transform=_place
		_arm(rig,i,target,Basis.from_euler(pose)*Basis(Vector3.UP,roll),curl,read if i==0 else 0.)
	if read>0.:
		var arm:int=_limbs[0][1]
		var dial:=rig.get_bone_global_pose(arm)*(rig.get_bone_global_rest(arm).affine_inverse()*DIAL)
		subject=subject.lerp(dial,read)
	_gaze(rig,subject,tilt)


# Contact reference for both the live pose and the offline regression.
# Distal joints originate behind the tips. Test all four pads since the
# little finger can become the low point on a rolled wrist.
func lowest_pad(rig:Skeleton3D,index:int)->Vector3:
	var pad:=Vector3.INF
	for i in 4:
		var joint:=rig.get_bone_global_pose(_limbs[index][3][i*3+2])
		var tip:Vector3=joint.origin+joint.basis.y*TIPS[i]-Vector3.UP*.003
		if tip.y<pad.y:pad=tip
	return pad

func _bench(rig:Skeleton3D)->void:
	var desk:Vector2=SURFACES[station]
	var time:=_when+.43*_slot
	if not _sitting:
		# Shift over the toes without displacing pelvis or foot contacts.
		var spine:=rig.get_bone_global_pose(_spine)
		_orient(rig,_spine,Basis(Vector3.RIGHT,-.198+.012*sin(time*1.7))*spine.basis)
	var focus:=Vector3.ZERO
	for index in 2:
		var s:=1. if index else -1.
		var phase:=time*(4.7 if index else 3.23)+2.16*s
		var tap:=smoothstep(.04,.97,sin(phase))
		var lift:float=tap*(.019 if _sitting else .035)
		var contact:=Vector3((.108+.012*cos(.74*phase))*s,desk.x/_height+lift,-desk.y+.014*sin(phase*.56))
		var curl:=.33+.082*sin(.83*phase)
		var palm:=Basis.looking_at(Vector3(-.16*s,-.21,-1.),Vector3.UP)
		# Map down the metacarpals to forward, dorsum to up.
		var rest:=Basis.looking_at(Vector3(.004*s,-.094,-.021),Vector3.RIGHT*s)
		var frame:=palm*rest.inverse()
		var target:=contact+Vector3(.042*s,.097,.129)
		_arm(rig,index,target,frame,curl)
		target+=contact-lowest_pad(rig,index)
		_arm(rig,index,target,frame,curl)
		# The cuff turns with the forearm instead of relying on a ninety
		# degree twist in the hand alone. Rotation about the bone keeps
		# the solved elbow, wrist and pad in their exact locations.
		var lower:int=_limbs[index][1]
		var hand:int=_limbs[index][2]
		var forearm:=rig.get_bone_global_pose(lower)
		var axis:=forearm.origin.direction_to(rig.get_bone_global_pose(hand).origin)
		var outward:=forearm.basis*rig.get_bone_global_rest(lower).basis.inverse()*(Vector3.RIGHT*s)
		var turn:=outward.slide(axis).normalized().signed_angle_to(Vector3.UP.slide(axis).normalized(),axis)
		_orient(rig,lower,Basis(axis,clampf(turn,-1.18,1.18))*forearm.basis)
		_orient(rig,hand,frame*rig.get_bone_global_rest(hand).basis)
		focus+=contact*.5
	# Follow the work, then glance up at the equipment between presses.
	var scan:=smoothstep(.31,.92,sin(time*1.08))
	focus.x+=.113*sin(time*1.27)
	focus.y+=.226+.206*scan
	focus.z-=.253
	_gaze(rig,focus,.036*cos(time*1.13))
