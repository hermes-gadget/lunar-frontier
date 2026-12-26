extends SceneTree
## Control sweep, contact, input isolation, and repeated mount/exit.
const Car := preload("res://scripts/vehicles/kestrel.gd")
const Driver := preload("res://scripts/crew/driver_hands.gd")
const Hands := preload("res://scripts/crew/field_hands.gd")
var car := Car.new()
var driver := Driver.new()
var checks := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_check_rig")


func check(value: bool, action: String) -> void:
	checks += 1
	if not value:
		failed += 1
		if failed<12: push_error(action)


func _local(bone: StringName,offset := Vector3.ZERO) -> Vector3:
	# Inverse transform removes steering and chassis pose. Any drift here
	# indicates the hand slipped on the real controller.
	var rig := driver.skeleton
	var marker := rig.get_bone_global_pose(rig.find_bone(bone)) * offset
	return driver.yoke.to_local(rig.to_global(marker))


func _check_rig() -> void:
	car.make(2)
	root.add_child(car)
	car.freeze = true
	car.parked = true
	car.position = Vector3(124.7,6.4,-87.5)
	car.rotation = Vector3(.17,.58,-.08)
	var mask := car.art.cabin.light_cull_mask
	check(driver.setup(car,1),"Bind the actual Kestrel S6")
	var sk := driver.skeleton
	var neutral := driver.yoke.transform
	var fixed_display := car.art.model.find_child("PilotDisplay",true,false) as Node3D
	var panel := fixed_display.global_transform
	check(not driver.visible and driver.get_parent()==car.art,"Inactive until driving")
	check(driver.setup(car,3) and sk == driver.skeleton,"Reuse one skin across settings")
	for mesh in sk.get_children():
		if mesh is MeshInstance3D:
			check(mesh.visible==(mesh.name in [&"Gauntlets",&"Pressure",&"SeatHarness"]),"Only gloves, sleeves and a fastened pressure suit seated")
			check(mesh.layers==Hands.GLOVE_MASK,"Exclude from hitch camera")
			check(mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Cabin shadow budget")
	driver.sample(0.,0.,false,true)
	check(driver.visible,"Visible at the controls")
	check(bool(car.art.cabin.light_cull_mask & Hands.GLOVE_MASK),"Borrow the cabin lamp")
	var grip := {}
	for side in ["Left","Right"]:
		for marker in ["Hand","Index1","Index3","Middle3","Little3"]:
			grip[side+marker] = _local(side+marker)
	var worst := 0.
	var contact_maximum := 0.
	for i in 81:
		var steering := clampf((i-40.)/36.,-1.,1.)
		var brake := (i%3)==1
		var reverse := (i%4)==0
		driver.sample(steering,float(brake),reverse,true)
		check((driver.yoke.transform * Driver.SHAFT).distance_to(Driver.SHAFT)<.00002,"Shaft stays seated")
		check(driver.yoke.basis.z.is_normalized() and absf(driver.yoke.basis.determinant()-1.)<.00001,"Rigid steering")
		check(fixed_display.global_transform.is_equal_approx(panel),"Dashboard stays fixed")
		for name: String in grip:
			var drift := _local(name).distance_to(grip[name])
			worst=maxf(worst,drift)
			check(drift<.0015,"Grip slips %s %.4f" % [name,drift])
		for side: int in [-1,1]:
			var key := "LeftThumb3" if side<0 else "RightThumb3"
			var tip := _local(key,Vector3(0.,.027,0.))
			var axis := Driver.AXIS.normalized()
			var seat := Driver.SHAFT + Vector3.RIGHT*side*.206 + axis.cross(Vector3.RIGHT)*.097 + axis*.0575
			var gap := tip.distance_to(seat)
			if (brake if side<0 else reverse):
				contact_maximum=maxf(gap,contact_maximum)
				check(gap<.014,"Thumb pad over switch on "+key+" %.4f"%gap)
			else:
				check(gap>.022,"Thumb releases switch on "+key)
	# Operate only one control, hold steady and reverse the stroke.
	driver.sample(0.,0.,false,true)
	var rest_left := _local(&"LeftThumb3")
	var rest_right := _local(&"RightThumb3")
	var previous := 0.
	for i in 10:
		driver.sample(0.,1.,false,true,1./60.)
		var travel := rest_left.distance_to(_local(&"LeftThumb3"))
		check(travel+0.0001>=previous,"Linear brake stroke")
		check(_local(&"RightThumb3").distance_to(rest_right)<.0001,"Right thumb remains clear on brake")
		previous = travel
	check(previous>.011,"Brake command visibly moves the left thumb")
	driver.sample(0.,0.,true,true)
	check(_local(&"LeftThumb3").distance_to(rest_left)<.0001,"Immediate brake release")
	check(_local(&"RightThumb3").distance_to(rest_right)>.011,"Reverse uses right thumb")
	driver.sample(.24,.4,true,false)
	check(not driver.visible and driver.yoke.transform.is_equal_approx(neutral),"Restore physical controls")
	check(car.art.cabin.light_cull_mask==mask,"Restore cabin light cull mask")
	driver.sample(-.94,0.,false,true)
	var yoke := driver.yoke
	driver.free()
	check(yoke.transform.is_equal_approx(neutral) and car.art.cabin.light_cull_mask==mask,"Restore controls even on a direct exit")
	check(car.parked,"Presentation has no authority over vehicle state")
	car.free()
	print("S6 seated grip  ",checks," checks  ",failed," failures   worst drift %.3f mm   pressed tip %.2f mm" % [worst*1000.,contact_maximum*1000.])
	quit(int(failed>0))
