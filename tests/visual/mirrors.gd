extends "res://tests/visual/ice_road.gd"
## Inspect from the actual driver's seat. A manual look back and a cropped
## cockpit share the physical screen texture. A chase camera releases both.


const TestSupport:=preload("res://scripts/structures/solid.gd")


func camera_test() -> void:
	var filled:bool="--resume" in OS.get_cmdline_user_args()
	await boot()
	if filled:root_app._load("quick")
	else:root_app._start("unlimited")
	await wait_game()
	if not game:return
	rover=game.pilot.rover
	if not filled:
		game.actor.warp(rover.art.entry.global_position-rover.basis.x*1.12+Vector3.UP*.15)
	await tick(90)
	if not game.pilot.driving:await board()
	if failed:return
	if game.pilot.chase:
		pad(JOY_BUTTON_DPAD_DOWN)
		await tick(6)
	var rig=game.instruments
	check(game.seat.visible and not game.hands.visible,"Cockpit owns the first-person suit")
	var real:=DisplayServer.get_name()!="headless"
	check(not rig.rear_active and not game.visor.aft.visible,"Idle forward monitor")
	for controller:bool in [false,true]:
		rear_button(true,controller)
		await tick(28)
		check(game.inputs.held("back"),"Hold rear view")
		check(rig.rear_active==real and game.free_look,"Rear feed with no menu")
		capture("mirror_pad" if controller else "mirror_mouse")
		if real:
			check(game.visor.aft.visible and game.visor.aft.flip_h,"Mirrored large display")
			check(rig._feed and rig._feed.get_texture()==game.visor.aft.texture,"Share the aft view")
		rear_button(false,controller)
		await tick(10)
		check(not rig.rear_active and not game.visor.aft.visible,"Release rear view")
		if failed:return
	var before:Vector3=rover.position
	var prior:float=game.fov
	game.fov=71.
	axis(JOY_AXIS_TRIGGER_LEFT,.82)
	await tick(49)
	check(rig.gear_code=="R" and rig.rear_active==real,"Select reverse with LT")
	check(game.seat.visible and game.seat._reverse==1.,"Right thumb operates the reverse rocker")
	capture("reverse")
	if real:check(not game.visor.aft.visible,"Dashboard in view")
	game.fov=56.
	await tick(38)
	capture("cropped")
	if real:check(game.visor.aft.visible,"Tight view inset")
	pad(JOY_BUTTON_DPAD_DOWN)
	await tick(17)
	check(game.pilot.chase and not rig.rear_active and not game.visor.aft.visible,"Chase releases rear feed")
	check(not game.seat.visible and not game.hands.visible,"Chase releases both rigs")
	check(game.seat.yoke.transform.is_equal_approx(game.seat._rest),"Yoke returns to neutral")
	capture("outside")
	var direction:Vector3=game.camera.basis.z
	for controller:bool in [false,true]:
		rear_button(true,controller)
		await tick(4)
		check(direction.dot(game.camera.basis.z)<-.65 and not rig.rear_active,"Chase checks behind with no inset")
		if controller:capture("chase_back")
		rear_button(false,controller)
		await tick(4)
		check(direction.dot(game.camera.basis.z)>.85,"Chase returns to the prior heading")
	axis(JOY_AXIS_TRIGGER_LEFT,0.)
	brake(true)
	await tick(185)
	brake(false)
	game.fov=prior
	pad(JOY_BUTTON_DPAD_DOWN)
	await tick(44)
	check(before.distance_to(rover.position)>.4,"Real reverse motion")
	print("Backed ",rover.position.distance_to(before)," m  ",rig.gear_code," at ",rover.forward_mps)
	check(not game.pilot.chase and not rig.rear_active,"Return to forward instruments")
	check(game.seat.visible,"Return to the pressure harness")
	capture("settled")


func toppled() -> void:
	# Reproduce an observed rollover in the loaded campaign and an empty
	# sandbox. The fixture starts the chassis upside down just above the
	# ground. Landing, jacks and subsequent controls are all live physics.
	var cargo:Dictionary=game.yard.truck.duplicate(true)
	var mass:float=rover.load_kg
	var base:Vector3=rover.position
	var yaw:float=rover.rotation.y
	for controller:bool in [false,true]:
		var p:Vector3=game.field.ground(Vector2(base.x,base.z))+Vector3.UP*3.9
		rover.global_transform=Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,PI),p)
		rover.linear_velocity=Vector3.ZERO
		rover.angular_velocity=Vector3.ZERO
		rover.reset_physics_interpolation()
		if controller:pad(JOY_BUTTON_DPAD_DOWN)
		else:tap(KEY_V)
		await tick(178)
		check(game.pilot.needs_jacks and game.pilot.offer()=="Right rover","Show jacks instead of dismount")
		check("jacks" in game.visor.hint,"Explain the jacks before use")
		capture("inverted_pad" if controller else "inverted")
		if controller:pad(JOY_BUTTON_X)
		else:tap(KEY_E)
		await tick(174)
		check(game.pilot.driving and not game.pilot.needs_jacks,"Remain seated after recovery")
		check(game.pilot.offer()=="Dismount" and not "jacks" in game.visor.hint,"Restore the dismount action")
		check(rover.basis.y.y>.91 and rover.grounded_wheels>=3,"Jacks find a stable patch")
		check(game.yard.truck==cargo and is_equal_approx(rover.load_kg,mass),"Protect cargo")
		capture("upright_pad" if controller else "upright")


func chassis_rest() -> void:
	# Rest the keel on a narrow solid between the wheel tracks. The first
	# second is a free fall with no wheel support and zero forward speed.
	var cargo:Dictionary=game.yard.truck.duplicate(true)
	var mass:float=rover.load_kg
	var base:Vector3=rover.position
	var turn:=Basis(Vector3.UP,rover.rotation.y)
	var perch:=TestSupport.fixed(game,"RockLedge")
	perch.transform=Transform3D(turn,base)
	var ledge:=TestSupport.box(perch,Vector3(0,.65,0),Vector3(1.92,1.3,2.9))
	var block:=BoxMesh.new()
	block.size=ledge.shape.size
	var support_mesh:=MeshInstance3D.new()
	support_mesh.mesh=block
	ledge.add_child(support_mesh)
	for controller:bool in [false,true]:
		rover.global_transform=Transform3D(turn,base+Vector3.UP*2.55)
		rover.linear_velocity=Vector3.ZERO
		rover.angular_velocity=Vector3.ZERO
		rover.reset_physics_interpolation()
		await tick(60)
		check(rover.grounded_wheels==0 and not game.pilot.needs_jacks,"A free fall is not a stuck rover")
		if controller:pad(JOY_BUTTON_X)
		else:tap(KEY_E)
		await tick(4)
		check(game.pilot.driving and rover.position.y>base.y+1.35,"No midair dismount or recovery")
		check("settle" in game.visor.hint,"Display the temporary wait only while airborne")
		capture("wait_pad" if controller else "wait")
		await tick(190)
		print("Perched ",rover.position,"  Wheels ",rover.grounded_wheels,"  Speed ",rover.linear_velocity.length(),"  Action ",game.pilot.offer())
		check(rover.grounded_wheels==0 and rover.basis.y.y>.96,"Keel at rest on the ledge")
		check(game.pilot.needs_jacks and game.pilot.offer()=="Use jacks","Offer direct recovery with wheels hanging")
		check("jacks" in game.visor.hint and "JACKS" in game.visor.terrain_notice(),"Expose jacks on the visor")
		check(not game.visor.messages.any(func(m):return "settle" in m.note),"No conflicting request to wait")
		capture("perched_pad" if controller else "perched")
		if controller:pad(JOY_BUTTON_X)
		else:tap(KEY_E)
		await tick(190)
		check(game.pilot.driving and not game.pilot.needs_jacks,"Remain in cab and clear the ledge")
		check(game.pilot.offer()=="Dismount" and rover.grounded_wheels>=3,"Find ground beneath the wheels")
		check(game.pilot.exit_hint=="","Clear the exit prompt once supported")
		capture("freed_pad" if controller else "freed")
		check(game.yard.truck==cargo and is_equal_approx(rover.load_kg,mass),"Retain freight through recovery")
	perch.queue_free()
	await tick(2)


func _run() -> void:
	await camera_test()
	if not failed:await toppled()
	if not failed:await chassis_rest()
	print("Kestrel mirrors. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
