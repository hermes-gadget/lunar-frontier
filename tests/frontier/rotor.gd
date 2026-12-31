extends SceneTree
## Isolated Low geometry. Probe the actual static bodies in an empty world.
const Wheel := preload("res://scripts/frontier/orbit/wheel.gd")
const People := preload("res://scripts/frontier/orbit/wheel_people.gd")
const Tools := preload("res://scripts/frontier/orbit/yard_tools.gd")
const Crane := preload("res://scripts/frontier/orbit/yard_tools_crane.gd")
const Suit := preload("res://scripts/frontier/orbit/yard_tools_suit.gd")
const Y := Vector3.UP
const Z := Vector3.BACK
var wheel: Node3D
var camera := Camera3D.new()
var box := BoxShape3D.new()
var query := PhysicsShapeQueryParameters3D.new()
var physics: PhysicsDirectSpaceState3D
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	checks += 1
	if ok:return
	failures += 1
	if failures <= 12:push_error(message)


func _run() -> void:
	var start := Time.get_ticks_usec()
	wheel = Wheel.make(0)
	root.add_child(wheel)
	var race := Wheel.adapter()
	race.position = -6.*Z
	root.add_child(race)
	root.add_child(camera)
	camera.make_current()
	print("Rotor Low construction   %d us"%(Time.get_ticks_usec()-start))
	_budget(wheel,780,185,33)
	_budget(race,32,4,0)
	await physics_frame
	await physics_frame
	physics = wheel.get_world_3d().direct_space_state
	query.shape = box
	query.collision_mask = 1
	_hub()
	_ring()
	await _residents()
	race.free()
	wheel.free()
	_assembly()
	camera.free()
	print("Rotor   %d checks   %d failures"%[checks,failures])
	quit(int(failures > 0))


func _budget(model: Node3D, solids: int, surfaces: int, lights: int) -> void:
	var shapes := model.find_children("*","CollisionShape3D",true,false)
	var drawn := model.find_children("*","GeometryInstance3D",true,false)
	var lamps := model.find_children("*","Light3D",true,false)
	print(model.name,"   shapes ",shapes.size(),"   geometry ",drawn.size(),"   lamps ",lamps.size())
	check(shapes.size() <= solids and drawn.size() <= surfaces and lamps.size() <= lights,
		"Excess static resources on "+str(model.name))
	if model != wheel:return
	var wedges := 0
	for piece: CollisionShape3D in shapes:
		var hull := piece.shape as ConvexPolygonShape3D
		if not hull:continue
		wedges += 1
		for p in hull.points:
			check(p.z >= 4.6739 and p.z <= 4.9661,"Bearing wedge escaped its .292 m housing")
	check(wedges == 64,"Both 32-segment bearing plates")
	for lamp: Light3D in lamps:
		check(not lamp.shadow_enabled and lamp.distance_fade_enabled,"Bounded wheel lamp")


func _clear(at: Transform3D, size: Vector3) -> bool:
	box.size = size
	query.transform = at
	return physics.intersect_shape(query,1).is_empty()


func _hub() -> void:
	var passage := Vector3(2.58,2.78,12.5)
	check(_clear(Transform3D.IDENTITY,passage),"Through both bearings and the fixed adapter")
	check(not _clear(Transform3D(Basis.IDENTITY,Vector3(1.55,0,-6.045)),
		Vector3(.14,.14,.06)),"Stationary adapter has a solid lip")
	for i in 24:
		var rot := Basis(Z,i*TAU/24.)
		check(_clear(Transform3D(rot,Vector3.ZERO),Vector3(2.58,2.78,11.87)),
			"Rectangular cargo clearance through rotating hub %d"%i)
	for i in 4:
		var axis := Basis(Z,(i-1)*PI*.5)
		check(_clear(Transform3D(axis,axis.y*19.45),Vector3(2.58,38.9,2.78)),
			"Hub to deck via spoke %d"%i)
		for side in [-1.,1.]:
			for edge: Vector3 in [axis.x*1.55,axis.z*1.65]:
				var wall: Vector3 = axis.y*12.+edge*side
				check(not _clear(Transform3D(axis,wall),Vector3.ONE*.1),"Shaft walls present")


func _ring() -> void:
	for i in 96:
		var deck := Wheel.deck_pose(i)
		var start := deck.origin+deck.basis.y
		var ray := PhysicsRayQueryParameters3D.create(start,start-deck.basis.y*1.4,1)
		var hit := physics.intersect_ray(ray)
		check(not hit.is_empty() and deck.origin.distance_to(hit.position) < .01,
			"Actual 40 m floor on flat %d"%i)
		# The boxes overlap adjoining plates, including the 95 to 0 seam.
		check(_clear(Wheel.deck_pose(i,0.,1.06),Vector3(2.66,1.96,1.72)),
			"Full-height clear passage on flat %d"%i)
	var seam := Wheel.deck_pose(96).origin.distance_to(Wheel.deck_pose(0).origin)
	check(seam < .0001,"Continuous deck")


func _residents() -> void:
	var people := wheel.get_node("Residents") as People
	Wheel.set_residents(wheel,12)
	for i in 4:
		camera.transform = Wheel.deck_pose(i*24+10,0.,1.62)
		for k in 3:
			var old := people._active.size()
			Wheel.animate(wheel,k*.05,true)
			check(people._active.size() <= old+1,"No upload burst")
		check(people._active.size() <= 3 and people._active.has(i*3+1),"Local watch present")
		for id: int in people._active:
			var actor: Node3D = people._active[id].rig
			check(actor.transform.is_equal_approx(people._post(id,.1,true).pose),"Post registration")
		for j in 72:
			var walker: Transform3D = people._post(i*3+2,j*.5,true).pose
			walker.origin += walker.basis.y*.96
			check(_clear(walker,Vector3(.62,1.72,.54)),"Clear watch route %d"%i)
		Wheel.set_residents(wheel,0)
		check(people._active.is_empty(),"Unloaded watch")
		await physics_frame
		if i < 3:Wheel.set_residents(wheel,12)


func _assembly() -> void:
	var rig := Tools.make(0)
	root.add_child(rig)
	rig.transform = Transform3D(Basis(Z,.32),Vector3(4,9,-6))
	var load_node := Node3D.new()
	rig.add_child(load_node)
	var arm := rig.get_meta(&"socket_crane") as Crane
	check(not arm._tree.visible,"Crane starts stowed")
	_budget(rig,0,160,0)
	for i in 4:
		var socket := Transform3D(Basis(Y,i*PI*.5)*Basis(Z,.49),Vector3(-5,11,2))
		var sample := Tools.crane(rig,socket,.53)
		for j in 21:
			var pose := Tools.crane(rig,socket,j*.05,load_node)
			check(load_node.global_position.distance_to(pose.origin) < .0001,
				"Payload transform independent of parent")
			var a := arm._main.transform*Vector3(0,-.5,0)
			var b := arm._main.transform*Vector3(0,.5,0)
			var c := arm._reach.transform*Vector3(0,-.5,0)
			var d := arm._reach.transform*Vector3(0,.5,0)
			check(a.distance_to(Crane.SHOULDER) < .0001 and b.distance_to(c) < .0001
				and d.distance_to(arm._clutch.position) < .0001,"Closed boom")
			if j >= 4 and j <= 18:
				var mount := pose*Vector3(0.,3.181,5.692)
				check(mount.distance_to(arm._clutch.global_position) < .0001,"Capture stays seated")
				for jaw in arm._jaws:check(absf(absf(jaw.position.x)-2.112)<.0001,"Locked jaw")
		var part := load_node.global_transform
		check((part*(Z*6.)).distance_to(socket.origin) < .0001 and
			part.basis.z.dot(socket.basis.z) < -.99999,"Seam and outward normal")
		for side: float in [-1.,1.]:
			var lens := Tools.lens(socket,side)
			check((-lens.basis.z).dot(lens.origin.direction_to(part.origin)) > .95,"Work camera")
		Tools.stow(rig)
		check(not arm._tree.visible and not arm._plumes.visible and
			arm._tree.transform == Transform3D.IDENTITY,"Clean stow")
		check(load_node.global_transform == part,"Stow leaves mounted payload in place")
		check(Tools.crane(rig,socket,.53).is_equal_approx(sample),"Deterministic resampling")
		Tools.stow(rig)
	_eva(rig)
	rig.free()


func _eva(rig: Node3D) -> void:
	var suit := rig.get_meta(&"suit_view") as Suit
	var anchor := Vector3(-4,7,-11)
	camera.transform = Transform3D(Basis(Y,.74),Vector3(7,4,-8))
	Tools.eva(rig,camera,anchor,Vector3.ZERO,0.,false)
	check(suit._clip == &"Build" and suit._strands.visible,"Visible tether")
	check(suit._winch.global_position.distance_to(anchor) < .0001,"Airlock anchor stays fixed")
	check(suit._visor.global_position.distance_to(camera.global_position) < .0001,"Camera mount")
	Tools.eva(rig,camera,anchor,Y,.08,true)
	check(suit._clip == &"Place" and suit._jets[0].visible,"Trigger and thrust")
	Tools.eva(rig,camera,anchor,Y*3.,1.,false)
	check(suit._clip == &"Float" and suit._cable.instance_count == 24,"Low tether reuse")
	Tools.eva(rig,camera,camera.global_position,Vector3.ZERO,1.1,false)
	check(not suit._strands.visible and not suit._winch.visible,"No reversing a short tether")
	Tools.eva(rig,camera,anchor,Vector3.ZERO,1.2,false,false)
	check(not suit._root.visible and suit._clip == &"","EVA reset")
