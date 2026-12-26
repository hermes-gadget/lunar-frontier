extends "res://tests/visual/mirrors.gd"
## Actual basalt return ground with a measured approach as the starting
## condition. Throttle, range, camera, brake, save and recovery are inputs.
const Visor:=preload("res://scripts/ui/visor.gd")


func position_rig(xz:Vector2,heading:float,back:bool) -> void:
	var field=game.field
	var up:Vector3=field.up(xz.x,xz.y,1.66)
	var nose:=Vector3.FORWARD.rotated(Vector3.UP,-deg_to_rad(heading)).slide(up).normalized()
	var pose:Dictionary=game.pilot.record()
	pose.frame=Transform3D(Basis.looking_at(nose,up),field.ground(xz)+up*.04)
	pose.v=Vector3.ZERO
	pose.spin=Vector3.ZERO
	pose.seat=true
	pose.cleared=true
	pose.chase=back
	pose.load=1066.
	pose.pitch=-.20 if back else -.143
	game.yard.truck={"basalt":13}
	game.pilot.restore(pose)
	game.valley.update_view(rover.position,rover.position)
	game.camera.reset_physics_interpolation()
	brake(true)
	await tick(139)
	brake(false)
	check(rover.grounded_wheels>=4 and absf(rover.load_kg-1066.)<.01,"Start on the measured bank with thirteen pallets")


func low_gear() -> void:
	await position_rig(Vector2(-792.8233,-464.722),69.,false)
	if failed:return
	check(not rover.low_range,"Default road range")
	tap(KEY_SHIFT)
	await tick(17)
	check(rover.low_range,"Select low range with Shift")
	capture("low_gear")
	if DisplayServer.get_name()!="headless":check(game.instruments._legend.text=="LOW","Physical pilot display")
	if failed:return
	tap(KEY_F5)
	await tick(92)
	pad(JOY_BUTTON_LEFT_STICK)
	await tick(6)
	check(not rover.low_range,"Return to full speed with controller")
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	rover=game.pilot.rover
	await tick(60)
	check(rover.low_range and game.pilot.driving and not game.pilot.chase,"Retain selected gear on restore")
	check(game.yard.truck=={"basalt":13} and is_equal_approx(rover.load_kg,1066.),"Retain basalt")
	if failed:return
	var warning:=-1
	var angle:=-1
	var peak:=0.
	key(KEY_W,true)
	for i in 265:
		# Follow the measured left turn along the rim. Driving straight cuts
		# outside the bank and crosses a smaller, shallow crest instead.
		if i==89:key(KEY_A,true)
		if i==146:key(KEY_A,false)
		await tick(3)
		peak=maxf(peak,rover.speed_mps)
		if i%35==0:print("Traverse %d  %v  %.2f  roll %.1f  bank %.1f at %.1f assist %s"%[i,rover.position,rover.speed_mps,rad_to_deg(rover.roll_angle()),rover.terrain_preview.bank_degrees,rover.warning_range(),rover.assist_enabled])
		if warning<0 and rover.warning_range()>0. and rover.bank_warning():
			warning=i*3
			print("Preview ",game.visor.terrain_notice()," tick ",warning)
			capture("bank_ahead")
			pad(JOY_BUTTON_DPAD_DOWN)
		if angle<0 and absf(rad_to_deg(rover.roll_angle()))>13.:
			angle=i*3
			print("Slope ",game.visor.terrain_notice()," tick ",angle)
			capture("inclination")
		if angle>=0 and i*3>angle+39:break
	key(KEY_W,false)
	key(KEY_A,false)
	brake(true)
	await tick(252)
	brake(false)
	print("Governed peak ",peak," m/s")
	check(peak>1.8 and peak<3.75,"Low range follows grade")
	check(warning>=0 and angle>warning+30,"Driver receives an advance warning")
	check(game.pilot.chase and not game.pilot.needs_jacks,"Chase view still upright")
	var aft:Vector3=rover.position+rover.basis.z*10.
	var bow:Vector3=rover.position-rover.basis.z*10.
	check(Visor.course_prompt(rover,aft,-3.)=="Backing along route","Back toward route")
	check(Visor.course_prompt(rover,aft,3.)=="Turn around when clear","Driving the wrong way")
	check(Visor.course_prompt(rover,bow,3.).is_empty(),"Straight ahead")
	check(Visor.course_prompt(rover,bow,-3.)=="Change to forward","Back away from route")
	pad(JOY_BUTTON_LEFT_STICK)
	await tick(9)
	check(not rover.low_range,"Leave low range")
	if failed:return
	# Repeat the real low-grade approach where braking had lifted the nose.
	await position_rig(Vector2(-529.6,-644.2),-102.2,true)
	rover.linear_velocity=rover.basis.z*5.4
	brake(true)
	var raised:=0
	for i in 301:
		await tick(1)
		if rover.grounded_wheels<3:raised+=1
	brake(false)
	check(not game.pilot.needs_jacks and rover.grounded_wheels>=4 and raised<12,"Reverse stop on the Cold Cut approach")
	capture("braked")
	await toppled()
	check(game.pilot.seat_action=="Dismount","Normal offer after righting")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	rover=game.pilot.rover
	await low_gear()
	print("Basalt return controls. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
