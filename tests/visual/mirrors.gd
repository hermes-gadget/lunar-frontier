extends "res://tests/visual/ice_road.gd"
## Inspect from the actual driver's seat. A manual look back and a cropped
## cockpit share the physical screen texture. A chase camera releases both.


func rear_button(value:bool,controller:bool) -> void:
	if controller:
		var button:=InputEventJoypadButton.new()
		button.device=0
		button.button_index=JOY_BUTTON_B
		button.pressed=value
		Input.parse_input_event(button)
	else:
		var mouse_button:=InputEventMouseButton.new()
		mouse_button.button_index=MOUSE_BUTTON_RIGHT
		mouse_button.pressed=value
		Input.parse_input_event(mouse_button)
	Input.flush_buffered_events()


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
	capture("reverse")
	if real:check(not game.visor.aft.visible,"Dashboard in view")
	game.fov=56.
	await tick(38)
	capture("cropped")
	if real:check(game.visor.aft.visible,"Tight view inset")
	pad(JOY_BUTTON_DPAD_DOWN)
	await tick(17)
	check(game.pilot.chase and not rig.rear_active and not game.visor.aft.visible,"Chase releases rear feed")
	capture("outside")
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
	capture("settled")


func _run() -> void:
	await camera_test()
	print("Kestrel mirrors. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
