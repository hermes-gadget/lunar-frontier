extends "res://tests/shadows/camp.gd"
## Move the observer, not the player. The sun and lamps are set by
## the real colony clock. Frozen input prevents camera updates.

func meter(offset:Vector3,label:String) -> void:
	var yard=game.yard
	var origin:Vector3=yard.units[home].position
	var eye:Camera3D=game.camera
	eye.position=origin+offset
	eye.look_at(origin+Vector3(-7.,6.5,-13.))
	eye.fov=44.
	eye.reset_physics_interpolation()
	eye.force_update_transform()
	RenderingServer.camera_set_transform(eye.get_camera_rid(),eye.global_transform)
	game.valley.update_view(eye.position,eye.position)
	game.camp.update(0.,eye.position,game.actor.position)
	var lighting=game.valley.lighting
	var rim=lighting.rim
	rim.observe(game)
	if lighting.contacts.enabled:
		lighting.contacts.update_camera(eye,lighting.direction,.53)
	await tick(3)
	var shaded:=0
	var near:=0
	for u:Dictionary in yard.units.values():
		var rig:Node3D=game.camp.rigs[u.id]
		if rig.position.distance_to(origin)>90.:continue
		var center:=rig.position+Vector3.UP*2.
		var outside:bool=eye.position.distance_squared_to(center)>=rim.cutoff_squared
		var blocked:bool=not game.field.sun_visible(center,lighting.direction)
		var indirect:bool=outside and blocked
		shaded+=int(indirect)
		near+=int(not outside)
		var pieces:=rig.find_children("*","GeometryInstance3D",true,false)
		var count:=0
		for part:GeometryInstance3D in pieces:
			if (part.layers&(rim.DIRECT|rim.INDIRECT))==0:continue
			count+=1
			check(bool(part.layers&rim.INDIRECT)==indirect,label+" "+u.kind+" / "+part.name)
		check(count>0,"Real models in view")
	print(label," rigs in reach ",near," under rim ",shaded)
	if label=="return":check(near>0,"Restored near-field shadows")
	if label=="distance":check(shaded>12,"Bench in darkness after crossing last cascade")
	capture(label)


func _run() -> void:
	if "--resume" not in OS.get_cmdline_user_args() or "lf-replay-" not in OS.get_user_data_dir():
		fail("Use an isolated copy of a return campaign")
		quit(1)
		return
	await start_ice()
	if not failed:await wait_until(.84)
	if not failed:
		game.set_physics_process(false)
		var beyond:float=game.valley.lighting.sun.directional_shadow_max_distance+43.
		await meter(Vector3(27.,17.,73.),"roof")
		await meter(Vector3(27.,23.,beyond),"distance")
		await meter(Vector3(17.,12.,49.),"return")
	print("Settlement rim. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
