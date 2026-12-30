class_name HearthStation
extends Node3D
## A deployed pressure compartment and its outer lock. The hab floor datum is
## 90 cm above terrain. Exterior ramp and the inner hatch share that datum.

const Pieces = preload("res://scripts/structures/solid.gd")
const HAB := preload("res://assets/habitat/habitat.glb")
const LOCK := preload("res://assets/habitat/airlock.glb")
const WAYMARKS := preload("res://assets/habitat/waymarks.svg")
const LOCK_OFFSET := Vector3(0,0,-6.80)
const LIGHT_MASK := 8
# A reflection is captured once. Keep moving people, door leaves, dials,
# displays and pilot hands on the light layer alone.
const REFLECTION_SOURCE := 1 << 15
const FIXED_LINERS := [
	"HabInterior", "HabFurniture", "CrewCabin", "CrewAccommodations", "CrewDayroom",
	"WorkshopCabin", "WorkshopEngineering", "WorkshopResearch", "WorkshopLifeSupport",
]
const Rim := preload("res://scripts/world/rim_light.gd")
const TASKS := {
	"HabLightBench":[Color("daeeff"),.57],
	"HabLightGalley":[Color("ffc589"),.49],
	"HabLightBerth":[Color("ffb074"),.28],
}
static var _standby := {}
static var _legend: ArrayMesh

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
var _strips := []
var _tasks: Array[SpotLight3D] = []
var _lighting := 0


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
		seal_lighting(part)
		finish_glass(part,coatings)
		_index_strips(part)
		# Hold the raised 6 mm anti-slip strips as we cross the threshold.
		if part.name==&"LockInterior":part.lod_bias=2.6
	_mark_exits()
	for id in ["Inez","Sam","Noor"]:
		var tag := cabin.find_child("Locker"+id,true,false) as Node3D
		tags.append(tag)
		tag.visible = false
	for id in ["A","B","C","D"]:
		_lamp(cabin, "HabLight"+id,Color("ffd7a5"),1.19,4.25)
	for id in ["A","B"]:
		_lamp(lock, "LockLight"+id,Color("e2efff"),.97,3.72)
	_lamp(lock,"LockLightApron",Color("fff0d8"),.66,4.1,true)
	set_doors(0.,0.)


func _mark_exits() -> void:
	# The pressure shell's first mesh LOD can eat individual pen strokes.
	# Print the four inner titles on one filtered surface 4 mm above the
	# lettering. The luminous dots remain on the original hatch casting.
	if not _legend:
		var enamel := StandardMaterial3D.new()
		enamel.albedo_texture = WAYMARKS
		enamel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		enamel.roughness = .72
		enamel.emission_enabled = true
		enamel.emission = Color.WHITE
		enamel.emission_texture = WAYMARKS
		enamel.emission_energy_multiplier = .085
		var pen := SurfaceTool.new()
		pen.begin(Mesh.PRIMITIVE_TRIANGLES)
		pen.set_material(enamel)
		for band in 4:
			var z:float = [-4.484,-5.012,-8.087,4.484][band]
			var toward:float = [1.,-1.,1.,-1.][band]
			for uv:Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				pen.set_uv(Vector2(uv.x,(band+uv.y)*.25))
				pen.set_normal(Vector3.BACK*toward)
				pen.add_vertex(Vector3((uv.x-.5)*toward*.944,3.212+(.5-uv.y)*.177,z))
		_legend=pen.commit()
	var headers:=MeshInstance3D.new()
	headers.name="BulkheadLegends"
	headers.mesh=_legend
	headers.layers=LIGHT_MASK
	headers.visibility_range_end=24.
	headers.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(headers)


# These assemblies have separate inner liners and outer jackets. A light
# above the pressure deck must never illuminate the landing gear, even on
# shadowless presets. The shared hatch leaves span both sides of the seal.
static func seal_lighting(part: MeshInstance3D) -> void:
	var label := String(part.name)
	if label in FIXED_LINERS:
		part.layers |= REFLECTION_SOURCE
	if label.ends_with("Shell") or label == "LockRamp" or (label.ends_with("DialOutside") and label!="HabFrontDialOutside"):
		part.layers &= ~LIGHT_MASK
	elif label.ends_with("RearL") or label.ends_with("RearR") or label in ["LockOuterL","LockOuterR"]:
		part.layers |= LIGHT_MASK
	else:
		part.layers = (part.layers & ~(Rim.DIRECT | Rim.INDIRECT)) | LIGHT_MASK


func _index_strips(part: MeshInstance3D) -> void:
	# Dim only practical lamps. Status windows and pressure marks are
	# separate circuits and retain their own emissive colours.
	for i in part.mesh.get_surface_count():
		var source := part.get_active_material(i) as StandardMaterial3D
		if not source or source.resource_name not in ["Hearth_task","Hearth_soft"]:continue
		if not _standby.has(source):
			var dim := source.duplicate() as StandardMaterial3D
			dim.albedo_color = Color("632b13")
			dim.emission = Color("ff7026")
			dim.emission_energy_multiplier = .29
			_standby[source] = dim
		_strips.append([part,i,_standby[source]])


static func finish_glass(part: MeshInstance3D, coatings: Dictionary) -> void:
	# Apply anti-glare finishes in this light rig. Share them within the
	# assembly and keep the glass in the source scene editable.
	for i in part.mesh.get_surface_count():
		var original := part.get_active_material(i) as StandardMaterial3D
		if original and original.resource_name in ["Hearth_pane","Hearth_smoke","Hearth_visor"]:
			if not coatings.has(original):
				var film := original.duplicate() as StandardMaterial3D
				film.roughness = .225 if original.resource_name=="Hearth_pane" else .34
				film.metallic_specular = .32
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
	lamp.omni_attenuation=1.16 if root==lock and not apron else 1.34
	lamp.light_specular=.105
	lamp.light_size=.23
	lamp.light_cull_mask = (Rim.DIRECT | Rim.INDIRECT) if apron else LIGHT_MASK
	lamp.set_meta("rated_energy",energy)
	lamp.set_meta("rated_color",hue)
	bulbs.append(lamp)


func set_task_lighting(level: int) -> void:
	_lighting = level
	if level >= 2 and _tasks.is_empty():
		# Use the three authored sockets. A small downward cone picks out
		# the work surface without washing the berth or the lock in light.
		for marker: String in TASKS:
			var spot := SpotLight3D.new()
			spot.position.y = -.12
			spot.rotation.x = -PI*.5
			spot.spot_angle = 55.
			spot.spot_range = 2.18
			spot.spot_attenuation = .8
			spot.light_cull_mask = LIGHT_MASK
			spot.shadow_caster_mask = LIGHT_MASK
			spot.light_color = TASKS[marker][0]
			spot.light_energy = TASKS[marker][1]
			spot.light_specular = .22
			spot.light_size = .074
			spot.distance_fade_enabled = true
			spot.distance_fade_shadow = 5.
			cabin.find_child(marker,true,false).add_child(spot)
			_tasks.append(spot)
	for spot in _tasks:
		spot.visible = is_powered and level >= 2
		spot.distance_fade_begin = 12. if level==3 else 8.
		spot.distance_fade_length = 3.
		# Reserve one near-field map for the instrument shelf on Ultra.
		spot.shadow_enabled = spot.visible and level==3 and spot.get_parent().name==&"HabLightBench"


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
	if is_powered == on:return
	is_powered = on
	for strip: Array in _strips:
		strip[0].set_surface_override_material(strip[1],null if on else strip[2])
	set_task_lighting(_lighting)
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
