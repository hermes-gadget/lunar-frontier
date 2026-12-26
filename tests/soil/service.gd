extends "res://tests/visual/panels.gd"
## Resume a staffed campaign while the cargo shuttle is already on the
## road. Follow with a survey camera. Vehicle motion, lighting and the
## operating colony are sampled from the loaded clock at normal rate.
var task:Dictionary
var truck:Node3D


func watch(offset:Vector3,target:Vector3,fov:float,label:String) -> void:
	var view:Camera3D=game.camera
	view.global_position=truck.global_transform*offset
	view.look_at(truck.global_transform*target)
	view.fov=fov
	view.reset_physics_interpolation()
	view.force_update_transform()
	RenderingServer.camera_set_transform(view.get_camera_rid(),view.global_transform)
	game.valley.update_view(view.position,view.position)
	game.camp.update(0.,view.position,game.actor.position)
	var light=game.valley.lighting
	if light.contacts.enabled:light.contacts.update_camera(view,light.direction,.53)
	game.tracks.maps.update(Vector2(view.position.x,view.position.z))
	await tick(3)
	print("Service ",task.status," at ",truck.global_position,"  impressions ",game.tracks.tern_segments,"  thrown ",game.tracks.grains.generated)
	capture(label)


func inspect() -> void:
	task=game.yard.fleet.lines.values()[0]
	truck=game.camp.trucks[task.id]
	expect(task.stage=="moving","Use a mid-road campaign save")
	if failed:return
	var sign_z:=1. if task.reverse else -1.
	game.set_physics_process(false)
	game.visor.hide()
	game.hands.hide()
	game.lamp.hide()
	var eye:Camera3D=game.camera
	if "--approach" in OS.get_cmdline_user_args():
		# Keep the actual return timetable. Follow it from the shadow
		# of the rim onto the next sunlit stretch instead of altering light.
		var time_clear:=0.
		for i in 224:
			eye.position=game.yard.fleet.pose(task).origin+Vector3.UP*2.
			game._advance_colony(.25)
			var lit:bool=game.field.sun_visible(eye.position-Vector3.UP*1.9,game.valley.lighting.direction)
			time_clear=time_clear+.25 if lit else 0.
			if time_clear>=6.:break
		print("Next stretch ",game.yard.time,"  continuous light ",time_clear)
	var previous:Vector3=game.yard.fleet.pose(task).origin
	for i in 438:
		eye.position=game.yard.fleet.pose(task,game.yard._accum)*Vector3(2.,2.,-7.*sign_z)
		game._advance_colony(1./60.)
		game.tracks.update(1./60.,eye.global_transform,game.pilot.rover,game.camp.trucks)
		if i%3==0:
			await tick(1)
		if i==152:await watch(Vector3(-4.5,1.4,-10.*sign_z),Vector3(-1.,1.,-2.8*sign_z),45.,"wake")
	expect(previous.distance_to(truck.position)>16.,"Service advanced")
	expect(game.tracks.tern_segments>=172,"Sustained freight tracks")
	expect(game.tracks.grains.generated>=80,"Loaded wheels throw dry grains")
	expect(game.tracks.maps.data.r>1.5,"Cargo tyre profile")
	await watch(Vector3(-2.8,.65,-7.7*sign_z),Vector3(-1.82,.47,-4.21*sign_z),53.,"side")
	await watch(Vector3(-4.4,2.9,-12.4*sign_z),Vector3(.4,.6,-2.51*sign_z),41.,"pairs")


func _run() -> void:
	await boot()
	if "lf-replay-" not in OS.get_user_data_dir() or root_app.menu.latest.is_empty():
		fail("Use a copy of a campaign")
	else:
		tap(KEY_ENTER)
		await wait_game()
		if game and not game.yard.fleet.lines.is_empty():await inspect()
		else:fail("Load a signed route")
	print("H8 regolith. Errors ",failed)
	await root_app.shutdown(int(failed>0))
