extends SceneTree
## Test retargeted skin weights against the physical shadow's armature.
const Hands:=preload("res://scripts/crew/field_hands.gd")
const Feet:=preload("res://scripts/crew/field_lower.gd")
const Engineer:=preload("res://scripts/actors/eva.gd")
var failures:=0
var checks:=0

func check(ok:bool,detail:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(detail)

func _initialize():
	run.call_deferred()

func bind(source:Skeleton3D,dest:Skeleton3D,layer:String):
	var mesh:=dest.get_node(layer) as MeshInstance3D
	var src:=source.get_node(layer) as MeshInstance3D
	var used:={}
	for surface in mesh.mesh.get_surface_count():
		var arrays:=mesh.mesh.surface_get_arrays(surface)
		var joints:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
		for i in weights.size():
			if weights[i]>0.:used[joints[i]]=true
	for i in used:
		var name:=src.skin.get_bind_name(i)
		if name==&"":name=source.get_bone_name(src.skin.get_bind_bone(i))
		var target:=mesh.skin.get_bind_bone(i)
		check(dest.get_bone_name(target)==name,"Preserve "+name)
		check((dest.get_bone_global_rest(target)*mesh.skin.get_bind_pose(i)).is_equal_approx(Transform3D.IDENTITY),"Rest "+name)

func run():
	var actor:=Engineer.new()
	actor.make()
	root.add_child(actor)
	var eye:=Camera3D.new()
	root.add_child(eye)
	var hands:=Hands.new()
	var lower:=Feet.new()
	hands.setup(eye)
	lower.setup(actor,eye)
	await physics_frame
	bind(lower._outline,hands.skeleton,"WorkHands")
	bind(lower._outline,lower.rig,"DayShift")
	var pair:=hands.skeleton.get_node("WorkHands/DeckHands") as MeshInstance3D
	var shadow:=lower._outline.get_node("WorkHands/DeckHands") as MeshInstance3D
	check(pair.mesh==shadow.mesh,"Camera and real-size cabin shadow share the donor")
	check(pair.get_layer_mask_value(4),"Interior lamps illuminate the bare camera hands")
	check(pair.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"No camera shadow")
	check(shadow.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"No double skin")
	check(hands.skeleton.get_bone_count()==47 and Hands.Deck._used.size()==34,"Echo arm subset")
	for i in Hands.Deck._used:
		var id:=pair.skin.get_bind_bone(i)
		check(hands.skeleton.get_bone_name(id)==Hands.Deck._slots[i],"Donor name")
		check((hands.skeleton.get_bone_global_rest(id)*pair.skin.get_bind_pose(i)).is_equal_approx(Transform3D.IDENTITY),"Donor rest")
	for indoor in [true,false,true]:
		actor.comfortable=indoor
		hands.room(indoor,true)
		for q in 4:
			hands.setup(eye,q)
			hands.sample(.02,actor,false,true,0.)
			lower.sample(.02,true,indoor)
			check(hands.skeleton.get_node("WorkHands").visible==indoor,"settings preserve hand state")
			check(pair.is_visible_in_tree()==indoor,"Exactly one pair under the active sleeve")
			check(hands.skeleton.get_node("WorkHands/UnderCuff").is_visible_in_tree()==indoor,"Cuff follows")
			check(lower._shell.visible!=indoor,"matching trousers")
			check(lower._shadow.visible==indoor,"matching shadow")
	hands.sample(0.,actor,false,false)
	lower.sample(0.,false,true)
	check(not lower._shadow.visible and not hands.visible and not lower.visible,"visibility option")
	actor.queue_free()
	eye.queue_free()
	await process_frame
	print("Daywear rig   ",checks," checks   ",failures," failures")
	quit(1 if failures else 0)
