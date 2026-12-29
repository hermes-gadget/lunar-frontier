extends SkeletonModifier3D
## Finish the two-hand reading pose after clip interpolation. The original
## fingertip tap times remain intact. The indoor reader is 17 mm thinner.
const EVA:=Vector3(-.423591,1.035296,.003727)
const DECK:=Vector3(-.406836,1.032548,.002884)
var indoor:=false
var upper:=-1
var fore:=-1
var right:=-1
var elbow:=-1
var wrist:=-1
var index:=-1

func mount(rig:Skeleton3D)->void:
	name="ReaderContact"
	active=false
	rig.add_child(self)
	upper=rig.find_bone(&"LeftArm")
	fore=rig.find_bone(&"LeftForearm")
	right=rig.find_bone(&"RightArm")
	elbow=rig.find_bone(&"RightForearm")
	wrist=rig.find_bone(&"RightHand")
	index=rig.find_bone(&"RightIndex3")

func _turn(rig:Skeleton3D,id:int,rotation:Basis)->void:
	var parent:=rig.get_bone_global_pose(rig.get_bone_parent(id)).basis
	var local:=parent.inverse()*rotation
	rig.set_bone_pose_rotation(id,local.orthonormalized().get_rotation_quaternion())

func _aim(rig:Skeleton3D,id:int,end:int,point:Vector3)->void:
	var pivot:=rig.get_bone_global_pose(id)
	var start:=pivot.origin.direction_to(rig.get_bone_global_pose(end).origin)
	var goal:=pivot.origin.direction_to(point)
	_turn(rig,id,Basis(Quaternion(start,goal))*pivot.basis)

func contact(rig:Skeleton3D)->Vector3:
	var arm:=rig.get_bone_global_pose(fore)*rig.get_bone_global_rest(fore).affine_inverse()
	var tip:=rig.get_bone_global_pose(index)
	return tip.origin+tip.basis.y*.021-arm*(DECK if indoor else EVA)

func _process_modification_with_delta(_dt:float)->void:
	var rig:=get_skeleton()
	var arm:=rig.get_bone_global_pose(fore)*rig.get_bone_global_rest(fore).affine_inverse()
	var original:=arm*EVA
	var tip:=rig.get_bone_global_pose(index)
	var gap:=(tip.origin+tip.basis.y*.021).distance_to(original)
	var strength:=smoothstep(.155,.038,gap)
	if strength<.001:return
	# Lift the whole left chain, preserving forearm roll and sleeve folds.
	# This is a shoulder rotation, never a translation of a skinned bone.
	var lift:=Basis(Vector3.RIGHT,.178*strength)
	_turn(rig,upper,lift*rig.get_bone_global_pose(upper).basis)
	var raised:=rig.get_bone_global_pose(fore)*rig.get_bone_global_rest(fore).affine_inverse()
	var face:=EVA.lerp(DECK,strength) if indoor else EVA
	var move:=raised*face-original
	# At full press the index skin stands 6.1 mm off the cabin display
	# or 4.3 mm off the suit glass. Follow its normal only during a tap.
	if gap<.020:
		var normal:=(raised.basis*(EVA-DECK)).normalized()
		move-=normal*smoothstep(.020,.007,gap)*(.006 if indoor else .0041)
	# Preserve the hand's approach angle. Reconstruct the right elbow
	# from the imported segment lengths with the authored elbow pole.
	var hand:=rig.get_bone_global_pose(wrist)
	var shoulder:=rig.get_bone_global_pose(right).origin
	var hinge:=rig.get_bone_global_pose(elbow).origin
	var a:=hinge.distance_to(shoulder)
	var b:=hinge.distance_to(hand.origin)
	var target:=hand.origin+move
	var axis:=shoulder.direction_to(target)
	var length:=clampf(target.distance_to(shoulder),absf(a-b)+.001,a+b-.001)
	var mid:=(length*length+a*a-b*b)/(2.*length)
	var pole:=(hinge-shoulder).slide(axis).normalized()
	if pole.is_zero_approx():pole=Vector3.RIGHT.slide(axis).normalized()
	var point:=shoulder+axis*mid+pole*sqrt(maxf(a*a-mid*mid,0.))
	_aim(rig,right,elbow,point)
	_aim(rig,elbow,wrist,shoulder+axis*length)
	_turn(rig,wrist,hand.basis)
