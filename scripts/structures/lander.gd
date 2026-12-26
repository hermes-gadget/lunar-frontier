class_name ShearwaterLander
extends Node3D
## Shearwater pressure vessel. All callouts and physical interfaces are local to this frame.

const Pieces = preload("res://scripts/structures/solid.gd")
const TRANSFER_SECONDS := 23.6
const MODEL := preload("res://assets/lander/shearwater_07.glb")
const BERTH := Vector3(0, 2.42, -1.25)
const DOOR := Vector3(0, 3.69, -5.05)
const CABIN_LIGHT := 2

var yaw: Node3D
var jib: Node3D
var line: Node3D
var hook: Node3D
var crates: Array[Node3D] = []
var art: Node3D
var left: Node3D
var right: Node3D
var openness := 0.0
var cabin_lamps: Array[OmniLight3D] = []


func make() -> void:
	name = "Shearwater07"
	art = MODEL.instantiate()
	add_child(art)
	yaw = art.find_child("CraneYaw",true,false)
	jib = art.find_child("CraneJib",true,false)
	line = art.find_child("HoistCable",true,false)
	hook = art.find_child("HoistHead",true,false)
	crates.append(art.find_child("CargoA",true,false))
	crates.append(art.find_child("CargoB",true,false))
	left = art.find_child("HatchL",true,false)
	right = art.find_child("HatchR",true,false)
	for part: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		if part.name in [&"PressureVessel",&"Overhead",&"FlightDeck",&"EgressFrame",&"HatchL",
				&"HatchR",&"DescentStation",&"SuitStation",&"JumpSeats",&"PersonalStowage"]:
			part.layers |= CABIN_LIGHT
	for side in [-1.,1.]:
		for place in [-3.32, .65]:
			var lamp := OmniLight3D.new()
			lamp.position=Vector3(1.22*side,4.71,place)
			lamp.light_color = Color("ffe1bd" if side < 0.0 else "d9efff")
			lamp.light_energy=1.26
			lamp.omni_range=4.75
			lamp.omni_attenuation=1.51
			lamp.light_cull_mask = CABIN_LIGHT
			lamp.light_size=.19
			lamp.light_specular=.135
			add_child(lamp)
			cabin_lamps.append(lamp)


func set_hatch(amount: float) -> void:
	openness = clampf(amount,0.0,1.0)
	left.position.x = -.59 - 1.28 * openness
	right.position.x = -left.position.x


func fit_physics() -> void:
	var body := Pieces.fixed(self,"LandingGear")
	Pieces.box(body,Vector3(0,2.28,-1.2),Vector3(3.60,.24,8.40))
	Pieces.box(body,Vector3(0,5.192,-1.2),Vector3(4.4,.40,8.8))
	Pieces.box(body,Vector3(0,3.78,3.12),Vector3(4.4,3.,.40))
	Pieces.box(body,Vector3(0,1.98,.40),Vector3(4.4,.84,11.4))
	Pieces.box(body,Vector3(0,3.25,4.8),Vector3(4.1,3.5,3.45))
	Pieces.box(body,Vector3(-3.44,3.86,2.5),Vector3(1.94,3.06,5.6))
	Pieces.box(body,Vector3(3.47,2.34,2.42),Vector3(2.04,.70,6.38))
	Pieces.box(body,Vector3(0,1.11462,-8.97154),Vector3(2.24,.18,7.58947),-atan(1./3.))
	for side: float in [-1.,1.]:
		Pieces.box(body,Vector3(side*1.85,3.86,-1.2),Vector3(1.47,2.92,8.40))
		Pieces.box(body,Vector3(side*3.4,3.62,-2.73),Vector3(2.03,3.14,3.72))
		Pieces.box(body,Vector3(side*1.164,1.68,-9),Vector3(.106,1.03,7.58947),-atan(1./3.))
		for end: float in [-1.,1.]:
			var foot := Vector3(5.653*side,.19,5.397*end)
			Pieces.column(body,foot,.78,.38)
			var knee := Vector3(4.005*side,3.278,3.058*end)
			if side>0 and end>0: knee = Vector3(4.939,2.5,3.33)
			Pieces.strut(body,foot+Vector3.UP*.22,knee,.285)
			Pieces.column(body,Vector3(3.074*side,1.44,2.67*end),.8,1.70)
	for leaf: Node3D in [left,right]:
		Pieces.box(Pieces.fixed(leaf,"Seal"),Vector3.ZERO,Vector3(1.17,2.56,.29))
	for canister: Node3D in crates:
		Pieces.box(Pieces.fixed(canister,"Shell"),Vector3(0,1,0),Vector3(2,2,2.57))


func _stage(t: float, a: float, b: float) -> float:
	return smoothstep(a,b,t)


func pose_crane(seconds: float, unpacked := 0) -> void:
	# A single clock drives the two loaded arcs. Restoring that clock is enough
	# to recover a half-unloaded lander with no cargo duplication.
	var t := clampf(seconds,0,TRANSFER_SECONDS)
	var h0 := .52 * _stage(t,0,1) - 3.226 * _stage(t,3,5.5)
	var h1 := .52 * _stage(t,12.5,13.5) - 3.226 * _stage(t,15.5,18.)
	var a0 := PI*.5 * _stage(t,1.,3.)
	var a1 := PI*.5 * _stage(t,13.5,15.5)
	var heading := a0*(1.-_stage(t,7,9))+a1*(1.-_stage(t,19.8,21.))
	var pitch := 1.4671153145 * (_stage(t,9.,10.5)-_stage(t,21.,22.5))
	var cable := lerpf(1.902-h0,.544,_stage(t,5.5,7.))
	cable = lerpf(cable,3.183712513-h1,_stage(t,10.5,12.5))
	cable = lerpf(cable,.544,_stage(t,18.,19.8))
	cable = lerpf(cable,1.902,_stage(t,22.5,TRANSFER_SECONDS))
	yaw.rotation.y = heading
	jib.rotation.x = pitch
	line.rotation.x = -pitch
	line.scale.y = cable/1.902
	hook.rotation.x = -pitch
	hook.position = Vector3(0,.645,-1.87) - Vector3.UP.rotated(Vector3.RIGHT,-pitch)*cable
	for i in 2:
		var item: Node3D = crates[i]
		var angle := a1 if i else a0
		var dz := 4.388 if i else 2.07
		item.rotation.y = angle
		item.position = Vector3(3.56,2.707+(h1 if i else h0),.105)+Vector3(0,0,dz).rotated(Vector3.UP,angle)
		var present := (unpacked & (1<<i))==0
		if item.visible != present:
			item.visible = present
			if item.has_node("Shell"):
				item.get_node("Shell").collision_layer = 1 if present else 0
