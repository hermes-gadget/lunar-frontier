extends "res://tests/kestrel_finish/study.gd"
## First-person inspection under real outdoor, H01 and S6 illumination.
const Driver := preload("res://scripts/crew/driver_hands.gd")
const Hands := preload("res://scripts/crew/field_hands.gd")
const Engineer := preload("res://scripts/actors/eva.gd")
const House := preload("res://scripts/structures/hearth.gd")
const DT := 1./60.
var actor := Engineer.new()
var hands := Hands.new()
var house := House.new()
var driving := Driver.new()


func _needed(key: String) -> bool:
	if not selection.is_empty() and key not in selection:
		index += 1
		return false
	return true


func _snap(key: String, phase: float, contact: float) -> void:
	eye.reset_physics_interpolation()
	eye.force_update_transform()
	RenderingServer.camera_set_transform(eye.get_camera_rid(),eye.global_transform)
	valley.update_view(eye.position,car.position)
	valley.lighting.set_phase(phase)
	if valley.lighting.contacts.enabled:
		valley.lighting.contacts.update_camera(eye,valley.lighting.direction,contact)
	await tick(3)
	print("Echo ",key,"   FOV ",eye.fov,"   ",hands.activity,"   ",eye.position)
	capture(key)


func _foot(key: String, fov: float, action: StringName = &"", duration := 30, build := false) -> void:
	if not _needed(key): return
	var indoor := key.begins_with("room")
	eye.fov = fov
	if indoor:
		eye.global_position = house.to_global(Vector3(.35,2.56,2.19))
		eye.look_at(house.to_global(Vector3(.62,1.97,-2.25)))
	else:
		eye.global_position = car.to_global(Vector3(-5.5,1.65,-.87))
		eye.look_at(car.to_global(Vector3(-8.33,.40,-7.8)))
	hands.sample(0.,actor,false,false)
	hands.room(indoor)
	actor.velocity = Vector3.ZERO
	actor.stride = 0.
	actor.airborne = 0.
	if key == "run":
		actor.velocity.z = -actor.RUN
	if key == "float":
		actor.airborne = .48
	hands.sample(0.,actor,false,true)
	if action == &"place":
		for i in 46: hands.sample(DT,actor,true,true)
	if action != &"": hands.event(action)
	for i in duration:
		actor.stride += absf(actor.velocity.z) * DT / 2.06
		hands.sample(DT,actor,build,true)
	await _snap(key,.84 if key=="shade" else .058,.51)


func _drive(key: String, fov: float, pitch: float, yaw := 0., wheel := 0., brake := 0., reverse := false) -> void:
	if not _needed(key): return
	hands.sample(0.,actor,false,false)
	eye.fov = fov
	eye.global_transform = car.eye_transform() * Transform3D(Basis(Vector3.UP,deg_to_rad(yaw))*Basis(Vector3.RIGHT,deg_to_rad(pitch)),Vector3.ZERO)
	car.parked = false
	car.forward_mps = -1.75 if reverse else (0. if brake>=1. else 1.81)
	if driving:
		driving.sample(wheel,brake,reverse,true)
	monitor.sample(.21,true,-1. if reverse else 1.)
	await _snap(key,.076,0.)


func _run() -> void:
	await _prepare()
	root.add_child(actor)
	actor.make()
	actor.set_physics_process(false)
	hands.setup(eye,level)
	house.position = car.position + Vector3(15,0.,12)
	house.make()
	house.set_power(true)
	house.set_crew(3)
	root.add_child(house)
	if not driving.setup(car,level):
		fail("Missing driver yoke")
	if not failed:
		await _foot("poise",71.)
		await _foot("room",71.)
		await _foot("pulse",71.,&"survey",32)
		await _foot("close",48.,&"survey",46)
		await _foot("wide",98.,&"survey",46)
		await _foot("build",71.,&"",56,true)
		await _foot("place",71.,&"place",13,true)
		await _foot("reach",71.,&"reach",24)
		await _foot("grab",71.,&"grab",31)
		await _foot("shade",71.,&"survey",39)
		await _foot("run",71.,&"",46)
		await _foot("float",98.,&"",17)
		await _foot("room_reach",48.,&"reach",24)
		await _drive("road",71.,-8.2)
		await _drive("down",71.,-51.)
		await _drive("left",71.,-48.,0.,-1.)
		await _drive("right",71.,-48.,0.,1.)
		await _drive("brake",48.,-54.,0.,0.,1.)
		await _drive("reverse",71.,-38.,-15.,.48,0.,true)
		await _drive("side",98.,-52.,53.,-.61)
		await _drive("window",71.,-36.,-65.,.55)
		await _drive("high",98.,-8.2)
		await _drive("low",48.,-8.2)
		await _drive("lookback",98.,-67.,121.,1.)
		await _drive("centred",98.,-67.)
		await _drive("reverse_close",48.,-57.,-8.,0.,1.,true)
	monitor.free()
	actor.free()
	car.free()
	eye.free()
	valley.free()
	house.free()
	await tick(2)
	print("Field hand study. Errors ",failed)
	quit(int(failed>0))
