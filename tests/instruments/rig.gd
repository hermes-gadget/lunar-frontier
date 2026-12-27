extends SceneTree
## Mechanical and presentation checks. The headless run allocates no second view.
const Rig := preload("res://scripts/vehicles/instruments.gd")
const Rover := preload("res://scripts/vehicles/kestrel.gd")
var count := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, description: String) -> void:
	count += 1
	if not value:
		failed += 1
		push_error(description)


func _run() -> void:
	var rover := Rover.new()
	rover.make(1)
	root.add_child(rover)
	rover.freeze = true
	rover.parked = true
	var rig := Rig.new()
	root.add_child(rig)
	check(rig.setup(rover, 1), "Bind the real S6 art")
	check(rig.gear_code == "P", "Parked")
	check(rover.art.eye.name == "DriverEye", "Cockpit origin")
	var pilot := rover.art.model.find_child("PilotDisplay", true, false) as Node3D
	var passenger := rover.art.model.find_child("PassengerDisplay", true, false) as Node3D
	check(pilot.global_position.distance_to(Vector3(-.402, 1.674113, -1.626328)) < .001, "Pilot datum")
	check(passenger.global_position.distance_to(Vector3(.402, 1.674113, -1.626328)) < .001, "Passenger datum")
	for row in [[0.,0.,"N","0.0"],[.01,-.04,"N","0.0"],[-.045,-.7,"R","0.0"],
			[0.,1.,"D","0.0"],[-2.21,1.,"R","-2.2"],[.31,-1.,"D","+0.3"],[16.,.4,"D","+16.0"]]:
		rover.parked = false
		rover.forward_mps = row[0]
		rig.sample(.125, true, row[1])
		check(rig.gear_code == row[2], "Gear at %.3f m/s" % row[0])
		check(Rig.signed_speed(row[0]) == row[3], "Speed at %.3f m/s" % row[0])
	rover.obstacle_stop=true
	rover.forward_mps=-.12
	rig.sample(.125,true,1.)
	check(rig.gear_code=="D" and not rig.rear_active,"Brake hold keeps the forward display while the suspension settles")
	rover.obstacle_stop=false
	rig.sample(.125,true,-1.)
	check(rig.gear_code=="R","Back away from the obstacle")
	for i in range(-20, 21):
		var c := i / 20. * Rover.MAX_CURVATURE
		var yaw := PackedFloat32Array()
		for x in [-Rover.HALF_TRACK, Rover.HALF_TRACK]:
			yaw.append(atan(-c * Rover.HALF_BASE / (1. - c * x)))
		check(absf(Rig.steering_curvature(yaw) - c) < 1e-6, "Ackermann curvature")
		for metre in [.42, 1., 2.5, 5.5]:
			var a := Rig.rear_track(metre, -1., c)
			var b := Rig.rear_track(metre, 1., c)
			var center := a.lerp(b, .5)
			check(absf(a.distance_to(b) - 2. * Rig.HALF_BEAM) < .00001, "Width at turn")
			check(absf(center.x) < .00001 if i == 0 else signf(center.x) == signf(c), "Turn sign")
			for view in [Rig.near_camera(), Rig.far_camera()]:
				var span := Vector2(512, 256)
				var left := Rig.projected(view, a, span)
				var right := Rig.projected(view, b, span)
				check(left.is_finite() and right.is_finite(), "Guide projection finite")
				check(left.x < right.x, "Port on left and starboard on right")
				if i == 0:
					check(absf(left.x + right.x - span.x) < .001, "Symmetric straight guide")
	for view in [Rig.near_camera(), Rig.far_camera()]:
		check(view.origin == Rig.LENS and view.basis.is_conformal(), "Anchored lens")
		check(view.basis.z.y > 0. and view.basis.z.z < 0., "Aft and down")
	for q in 4:
		rig.set_detail(q)
		rig._phase = 1.
		var frames := 0
		for tick in 1200:
			rig.set_detail(q)
			frames += int(rig._due(1. / 120.))
		check(frames == 10 * Rig.FEED_HZ[q], "Display cadence")
		check(rig._due(4.5) and not rig._due(0.), "No replay backlog")
	rover.forward_mps = -3.5
	rig.sample(.1, true, -1., true)
	if DisplayServer.get_name() == "headless":
		check(not rig.rear_active and not rig.is_physics_processing(), "No hidden work in headless")
		check(rig.get_child_count() == 0, "No render nodes in headless")
		check(rover.art.speed.visible and not passenger.get_child_count(), "No cockpit mutation in headless")
	check(rig.setup(rover, 3), "Second setup")
	rig.free()
	check(rover.art.speed.visible and not passenger.get_child_count(), "Restores both displays")
	rover.free()
	print("Kestrel instruments. Checks ", count, "  Errors ", failed)
	quit(int(failed > 0))
