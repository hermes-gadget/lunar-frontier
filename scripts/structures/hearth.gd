class_name HearthStation
extends Node3D
## A deployed pressure compartment and its outer lock. The hab floor datum is
## 90 cm above terrain. Exterior ramp and the inner hatch share that datum.

const Pieces = preload("res://scripts/structures/solid.gd")
const HAB := preload("res://assets/habitat/habitat.glb")
const LOCK := preload("res://assets/habitat/airlock.glb")
const LOCK_OFFSET := Vector3(0,0,-6.80)
const LIGHT_MASK := 8

var cabin: Node3D
var lock: Node3D
var leaves := {}
var dials := {}
var bulbs: Array[OmniLight3D] = []
var tags: Array[Node3D] = []
var pressure := 1.0
var inside := 0.
var outside := 0.
var is_powered := true


func make() -> void:
	name = "Hearth"
	cabin = HAB.instantiate()
	lock = LOCK.instantiate()
	add_child(cabin)
	add_child(lock)
	lock.position = LOCK_OFFSET
	for label in ["HabFront","HabRear","LockOuter"]:
		leaves[label] = [find_child(label+"L",true,false),find_child(label+"R",true,false)]
		dials[label] = [find_child(label+"DialOutside",true,false),find_child(label+"DialInside",true,false)]
	var coatings := {}
	for part: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		part.layers |= LIGHT_MASK
		finish_glass(part,coatings)
	for id in ["Inez","Sam","Noor"]:
		var tag := cabin.find_child("Locker"+id,true,false) as Node3D
		tags.append(tag)
		tag.visible = false
	for id in ["A","B","C","D"]:
		_lamp(cabin, "HabLight"+id,Color("ffdeb1"),1.28,4.48)
	for id in ["A","B"]:
		_lamp(lock, "LockLight"+id,Color("e3eeff"),.86,3.4)
	_lamp(lock,"LockLightApron",Color("fff0d8"),.66,4.1,true)
	set_doors(0.,0.)


static func finish_glass(part: MeshInstance3D, coatings: Dictionary) -> void:
	# Apply anti-glare finishes in this light rig. Share them within the
	# assembly and keep the glass in the source scene editable.
	for i in part.mesh.get_surface_count():
		var original := part.get_active_material(i) as StandardMaterial3D
		if original and original.resource_name in ["Hearth_pane","Hearth_smoke","Hearth_visor"]:
			if not coatings.has(original):
				var film := original.duplicate() as StandardMaterial3D
				film.roughness = .31 if original.resource_name=="Hearth_pane" else .37
				film.metallic_specular = .27
				coatings[original] = film
			part.set_surface_override_material(i,coatings[original])


func _lamp(root: Node3D, marker: String, hue: Color, energy: float, radius: float, apron := false) -> void:
	var target: Node3D = root.find_child(marker,true,false)
	var lamp := OmniLight3D.new()
	target.add_child(lamp)
	lamp.position = Vector3(0,-.24,0)
	lamp.light_energy=energy
	lamp.light_color=hue
	lamp.omni_range=radius
	lamp.omni_attenuation=1.34
	lamp.light_specular=.035
	lamp.light_size=.19
	if not apron:
		lamp.light_cull_mask = LIGHT_MASK
	lamp.set_meta("rated_energy",energy)
	lamp.set_meta("rated_color",hue)
	bulbs.append(lamp)


func _pair(label: String, fraction: float) -> void:
	for i in 2:
		var leaf: Node3D = leaves[label][i]
		leaf.position.x = (-1. if i==0 else 1.) * (.472 + clampf(fraction,0,1))
		var wheel: Node3D = dials[label][i]
		if wheel:
			wheel.rotation.z = (1. if i==0 else -1.) * smoothstep(0,.28,fraction) * PI*.63


func set_doors(inner: float, outer: float, rear := 0.) -> void:
	inside = inner
	outside = outer
	_pair("HabFront",inner)
	_pair("HabRear",rear)
	_pair("LockOuter",outer)


func set_power(on: bool) -> void:
	is_powered = on
	for lamp in bulbs:
		lamp.light_energy = float(lamp.get_meta("rated_energy")) if on else .12
		lamp.light_color = lamp.get_meta("rated_color") if on else Color("ff8345")


func set_crew(count: int) -> void:
	for i in tags.size():
		tags[i].visible = count > i


func fit_physics() -> void:
	var body := Pieces.fixed(self,"SealedWalls")
	Pieces.box(body,Vector3(0,.45,0),Vector3(5.40,.90,10))
	Pieces.box(body,Vector3(0,.45,-6.8),Vector3(3.47,.90,3.6))
	Pieces.box(body,Vector3(0,4.08,0),Vector3(6.24,.74,10.))
	Pieces.box(body,Vector3(0,3.80,-6.8),Vector3(4.04,.76,3.6))
	var slope := -atan(.9/4.)
	var top := Vector3(0,.45,-10.6)
	Pieces.box(body,top-Vector3.UP.rotated(Vector3.RIGHT,slope)*.08,Vector3(2.18,.16,4.10),slope)
	for side: float in [-1.,1.]:
		for z: float in [-4.82,4.82,-8.42]:
			var edge := 2.08 if z < -6. else 3.13
			Pieces.box(body,Vector3(side*(edge+.90)*.5,2.25,z),Vector3(edge-.90,2.84,.42))
			if side > 0:
				Pieces.box(body,Vector3(0,3.53,z),Vector3(1.81,.76,.42))
		Pieces.box(body,Vector3(side*1.675,2.14,-6.8),Vector3(.81,2.65,3.62))
		Pieces.box(body,top+Vector3(1.111*side,.51,0),Vector3(.095,1.04,4.1),slope)
		for z: float in [-3.949,0.,3.949]:
			Pieces.column(body,Vector3(3.21*side,.62,z),.425,1.24)
		for z: float in [-5.72,-7.88]:
			Pieces.column(body,Vector3(2.11*side,.51,z),.385,1.02)
		var bay := [1.60,1.84,1.69,1.56] if side>0 else [1.71,2.02,1.94,1.80]
		for i in 4:
			var gap: float = bay[i]
			Pieces.box(body,Vector3(side*(3.20+gap)*.5,2.25,-3.51+i*2.34),Vector3(3.20-gap,2.94,2.34))
	Pieces.column(body,Vector3(1.586,1.15,1.028),.236,.5)
	for pair: Array in leaves.values():
		for leaf in pair:
			Pieces.box(Pieces.fixed(leaf,"Seal"),Vector3.ZERO,Vector3(.93,2.30,.20))


func zone(feet: Vector3) -> String:
	var foot := to_local(feet)
	if foot.y<.61 or foot.y>3.84:
		return ""
	if absf(foot.x)<2.46 and absf(foot.z)<4.8:
		return "habitat"
	if absf(foot.x)<1.34 and foot.z>=-8.45 and foot.z<=-4.8:
		return "airlock"
	return ""
