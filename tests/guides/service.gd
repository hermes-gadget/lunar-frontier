extends "res://tests/routes/dispatch.gd"
## Use the actual berth, signal and advance logic with a paid drive kit.
const Camp := preload("res://scripts/structures/field_works.gd")
const Handler := preload("res://scripts/structures/handler.gd")
const Tern := preload("res://scripts/vehicles/tern.gd")
var camp := Camp.new()
var carrier: Tern


func _after(phase: String, ahead: bool, back: bool, work: bool, far := false) -> void:
	var eye := f.pose(task).origin + Vector3(7., 2., 7.)
	if far:
		eye.x += 1100.
	camp.update(0., eye, eye)
	var art := carrier.art
	for bank: Array in [art.road_lamps, art.reverse_lamps, art.work_lamps]:
		var expected := ahead if bank==art.road_lamps else (back if bank==art.reverse_lamps else work)
		for light: SpotLight3D in bank:
			check(light.visible == expected, phase + " / " + light.name)
	check(art._rear_optics.get_shader_parameter("rear_on") == back, phase + " / white strips")
	check(art._rear_optics.get_shader_parameter("apron_on") == work, phase + " / side strips")
	for item: Dictionary in art._lens_slots:
		var lit := item.mesh.get_surface_override_material(item.index) == null
		check(lit == (work if item.work else ahead), phase + " / " + item.mesh.name)


func _sockets() -> void:
	var art := carrier.art
	check(art.reverse_lamps.size()==2 and art.road_lamps.size()==2 and art.work_lamps.size()==4, "Three separate circuits")
	for i in 2:
		var spot := art.reverse_lamps[i]
		var socket: Marker3D = art.model.find_child("Reverse_" + ("L" if i==0 else "R"),true,false)
		var expected := Vector3(-1.356 if i==0 else 1.624, 2.106, 3.6425)
		check(socket.position.distance_to(expected) < .001, "Measured clear strip with lens stand-off")
		check(socket.global_position.distance_to(spot.global_position) < .0001, "Optical centre at real socket")
		var forward := -spot.basis.z
		var side := -1. if i==0 else 1.
		check(forward.z>.95 and forward.y<0. and forward.x*side>0., "Aim rearward, down, and out")
		var ground := spot.position - forward * spot.position.y/forward.y
		check(absf(ground.x)<3.96 and ground.z>12. and ground.z<19., "Hits return lane")
		var shoulder := Vector3(3.95*side,1.1,23.)
		check(rad_to_deg(forward.angle_to(shoulder-spot.position)) < spot.spot_angle*.5, "Reflector inside cone")
		check(not spot.shadow_enabled, "No extra shadow map on Low")
		var nose := -art.road_lamps[i].basis.z
		check(nose.z<-.95 and nose.y<0., "Original travel optics face forward")
		var table: SpotLight3D = art.work_lamps[2*i+1]
		var axis := -table.basis.z
		check(axis.x*side>0. and axis.z<0. and axis.y<0., "Apron lamps point down the deployed table")


func _contact() -> void:
	var lift: Handler = camp.rigs[b].handler
	var at_grip := task.duplicate()
	at_grip.timer = Handler.HANDOVER * Handler.SECONDS
	at_grip.advancing = false
	carrier.sample(f, at_grip, camp.rigs, f.pose(task).origin, 0., 0)
	var art := carrier.art
	var slot := art.slot_transform(task.slot)
	check(slot.origin.distance_to(lift.freight.global_position) < .0005, "Real slot centre matches the gripper")
	check(slot.basis.is_equal_approx(lift.freight.global_basis), "No tilt snap at handoff")
	for key: String in art.JACKS:
		var foot := art._nodes["Shoe_"+key].to_global(Vector3.DOWN*.109)
		check(absf(foot.y - terrain.height(foot.x,foot.z)) < .002, "Planted outrigger " + key)
	for side: int in [-1,1]:
		var normal := Basis(Vector3.UP, -side * PI*.5)
		for i in 9:
			var point := Vector3(-side * Handler.BAYS[int(i/3.)], 2.103,
					Handler.DOCK_Z + Handler.STROKE + side * (i%3-1) * .873 - .017)
			var tilt := Basis(Vector3.RIGHT,.041)*Basis(Vector3.BACK,-.023)
			var presented := Transform3D(tilt * normal, point)
			for loading in [false,true]:
				lift.set_cycle(i, side, 1.-Handler.HANDOVER if loading else Handler.HANDOVER, loading, presented)
				check(lift.freight.transform.is_equal_approx(presented), "Match both headings and banks")
				check(lift._parts.Spreader.position.distance_to(point) < .0002, "Gripper centre")
				for key in ["Spreader","WestJaw","EastJaw"]:
					check(lift._parts[key].basis.is_equal_approx(tilt), "All jaws follow the bank")
				lift.set_cycle(i, side, .5, loading, presented)
				check(lift.freight.basis.is_equal_approx(normal), "Level during traverse")
				check(lift._parts.Spreader.basis.is_equal_approx(Basis.IDENTITY), "Gimbal recovers")
	lift.set_idle()
	check(lift._parts.Spreader.basis.is_equal_approx(Basis.IDENTITY), "Restore on idle")
	var rolled := Tern.Art.new()
	root.add_child(rolled)
	rolled.make(0)
	rolled.transform = Transform3D(Basis(Vector3.RIGHT,.021)*Basis(Vector3.BACK,-.009), Vector3(10., .02, -19.))
	var bank := func(x: float, z: float) -> float: return (x-10.)*.024 + (z+19.)*.017
	rolled.set_transfer(0, 1., 1, Handler.STROKE, bank)
	for key: String in rolled.JACKS:
		var foot := rolled._nodes["Shoe_"+key].to_global(Vector3.DOWN*.109)
		check(absf(foot.y - bank.call(foot.x,foot.z)) < .0005, "Uneven bank " + key)
	rolled.set_transfer(0, 0., 1)
	for key: String in rolled.JACKS:
		check(absf(rolled._nodes["Shoe_"+key].position.y + .57) < .0001, "Stowed " + key)
	rolled.free()


func _exercise() -> void:
	camp.setup(yard, 0)
	carrier = camp.trucks[id]
	_sockets()
	_after("Idle", false, false, false)
	if not until("transfer", false):
		return
	advance(2.)
	_after("Dispatch serving a tray", false, false, true)
	yard.toggle(a)
	advance(.25)
	_after("No power", false, false, false)
	yard.toggle(a)
	advance(.25)
	_after("Power restored", false, false, true)
	if not until("moving", false):
		return
	_after("Outbound", true, false, false)
	f.rover = f.pose(task) * Vector3(0., 0., -6.)
	advance(1.)
	check(not task.advancing, "Vehicle held by traffic")
	_after("Waiting for the road", true, false, false)
	f.rover = Vector3.INF
	if not until("stop", true):
		return
	_after("Arrived", false, false, false)
	if not until("transfer", true):
		return
	advance(3.)
	_after("Harbor unloading", false, false, true)
	_contact()
	if not until("moving", true):
		return
	_after("Return", false, true, false)
	camp.resolution(3)
	_after("Ultra", false, true, false)
	check(carrier.art.reverse_lamps[0].shadow_enabled, "Ultra shadows on active reverse lights")
	camp.resolution(0)
	_after("Low", false, true, false)
	check(not carrier.art.reverse_lamps[0].shadow_enabled, "Return to low without stale shadows")
	_after("Out of range", false, false, false, true)
	_after("Back in range", false, true, false)
	f.rover = f.pose(task) * Vector3(0., 0., 6.)
	advance(1.)
	check(not task.advancing, "Braked on return")
	_after("Rear interlock", false, true, false)
	f.rover = Vector3.INF
	f.pause(id)
	advance(1.)
	_after("Returning to safe stop", false, true, false)
	if not until("stop", false):
		return
	advance(1.)
	_after("Paused at berth", false, false, false)
	keep_accounts()


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain, 0)
	root.add_child(camp)
	commissioning()
	if not failures:
		_exercise()
	camp.free()
	rocks.free()
	await process_frame
	print("Tern road and apron lighting. Checks ", checks, "  errors ", failures)
	quit(int(failures != 0))
