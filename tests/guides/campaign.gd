extends "res://tests/visual/panels.gd"
## Use an isolated copy of a campaign with at least one signed Tern route.
## Resume through the title, then inspect the real shoulders with a survey
## camera. No replacement terrain, lighting, machines, service or stake data.
const RoadGuides := preload("res://scripts/structures/road_guides.gd")
var marks: RoadGuides
var checks := 0


func _check(value: bool, note: String) -> void:
	checks += 1
	if not value:
		fail(note)


func _validate() -> void:
	_check(marks._quality == game.quality, "Preset reaches the live stakes")
	_check(marks.pair_count() > 1, "Signed route has a readable sequence")
	_check(marks.get_child_count() == 3, "One shared group of three tiers")
	var yard = game.yard
	var obstacles: Array = yard.obstacles()
	for pose: Transform3D in marks._poses:
		var p := pose.origin
		var yaw := pose.basis.get_euler().y
		_check(absf(p.y-game.field.height(p.x,p.z)) < .0001, "On live ground")
		_check(not yard.fleet.traffic.occupied(p, yaw, Vector2.ONE), "Outside all vehicle envelopes")
		_check(yard.survey.blocker(p, yaw, Vector2.ONE, obstacles, 0.) == "", "Clear of rocks and installations")
	for i in marks.pair_count():
		var p := marks._centres[i]
		for side in 2:
			var t := marks._poses[2*i+side]
			_check((p-t.origin).dot(t.basis.x) > 3.9, "Each return points into the lane")


func _frame(i: int, offset: Vector3, aim: Vector3, fov: float, label: String) -> void:
	var center := marks._centres[i]
	var local := marks._poses[2*i].basis
	var eye := center + local * offset
	eye.y = game.field.height(eye.x,eye.z) + offset.y
	var camera: Camera3D = game.camera
	camera.position = eye
	camera.look_at(center + local * aim)
	camera.fov = fov
	camera.reset_physics_interpolation()
	camera.force_update_transform()
	RenderingServer.camera_set_transform(camera.get_camera_rid(),camera.global_transform)
	game.valley.update_view(eye, eye)
	game.camp.update(0., eye, game.actor.position)
	var light = game.valley.lighting
	if light.contacts.enabled:
		light.contacts.update_camera(camera, light.direction, .53)
	await tick(2)
	var shown := 0
	for batch in marks._batches:
		shown += batch.multimesh.visible_instance_count
	_check(shown >= 2, "Pair visible from " + label)
	_check(not camera.is_position_behind(center), "Camera faces " + label)
	print("Guide ", label, " pair ", i, " eye ", eye, " count ", shown)
	capture(label)


func _inspect() -> void:
	var first: Dictionary = game.yard.fleet.lines.values()[0]
	var truck: Node3D = game.camp.trucks[first.id]
	# Let the actual dispatch reach its next marker. A slow stop or a low
	# battery may keep it at a terminal for this short observation.
	if first.stage == "moving":
		for attempt in 120:
			var distance := INF
			for p in marks._centres:
				distance = minf(distance, p.distance_to(truck.position))
			if distance < 3. or first.stage != "moving":
				break
			await tick(6)
	print("Live service ", first.id, "  ", first.status, "  position ", truck.position,
			"  pairs ", marks.pair_count(), "  Sun ", game.valley.lighting.direction)
	# Retain the loaded state while switching survey viewpoints.
	game.set_physics_process(false)
	game.visor.hide()
	game.hands.hide()
	game.lamp.hide()
	var n := marks.pair_count()
	var middle := floori(.5*n)
	var nearest := 0
	for i in n:
		if truck.position.distance_squared_to(marks._centres[i]) < truck.position.distance_squared_to(marks._centres[nearest]):
			nearest = i
	await _frame(0, Vector3(-.4,1.91,9.), Vector3(0.,1.11,-3.), 62., "outbound")
	var height := marks._poses[middle*2].origin.y - marks._centres[middle].y
	await _frame(middle, Vector3(-2.8,1.61,2.25), Vector3(-3.95,height+.76,0.), 51., "shoulder")
	await _frame(middle, Vector3(-.45,1.87,-10.), Vector3(0.,1.19,8.), 58., "return")
	var delta := marks._poses[nearest*2].basis.inverse() * (truck.position-marks._centres[nearest])
	var side := signf(delta.z) if absf(delta.z) > 5. else 1.
	var sun := marks._poses[nearest*2].basis.x.dot(game.valley.lighting.direction)
	await _frame(nearest, Vector3(8.9*signf(sun),3.8,-side*10.6), delta*.5 + Vector3.UP, 46., "service")
	if first.reverse and first.stage == "moving":
		await _frame(nearest, delta + Vector3(4.1,1.95,12.),
			delta + Vector3(0.,1.12,4.2), 52., "reverse")


func _run() -> void:
	if "lf-replay-" not in OS.get_user_data_dir():
		fail("Use an isolated copy of a signed campaign with an lf-replay- profile.")
		quit(1)
		return
	await boot()
	if root_app.menu.latest.is_empty():
		fail("A campaign checkpoint with an active dispatch is required.")
	else:
		tap(KEY_ENTER)
		await wait_game()
		_check(game != null, "Resume the campaign")
	if game:
		await tick(64)
		marks = game.camp.road_guides
		_check(marks != null, "Restored camp has signed Tern lanes")
		if marks:
			_validate()
			if not failed:
				await _inspect()
	print("Campaign road guides. Checks ", checks, "  errors ", failed)
	await root_app.shutdown(int(failed > 0))
