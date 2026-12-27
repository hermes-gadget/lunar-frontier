extends Node3D
## Deterministic exhaust for one flight_art vehicle. Ship.command() still owns
## its hot metal and shutters. The caller controls ignition, manoeuvres and time.

const GAS := preload("res://shaders/plume.gdshader")
const GRAIN := preload("res://shaders/plume_grain.gdshader")
const JETS := ["JetLF","JetLR","JetRF","JetRR"]
const CRUISE := ["EngineLeft","EngineRight","EngineTrim"]
const VENTS := ["VentNorth","VentSouth"]
const SECTORS := [14,20,28,36]
const TAPS := [5,8,11,16]
const COUNT := [320,640,1120,1760]
const UP := Vector3.UP

enum Kind { BELL, VALVE, CHANNEL }

class Outlet:
	var field := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	var lamp := OmniLight3D.new()
	var mode: int
	var run: float
	var radius: float
	var flare: float
	var seed: float

var outlets := {}
var detail := -1
var packets: Array[Dictionary] = []
var _ship
var _pad: Node3D
var _bank: Node3D
var _deck: Node3D
var _grains: MeshInstance3D
var _height: Callable
var _last := 0.
var _guide := Vector3.ZERO
var _tanker := false


## Attach this node beside the vehicle, with both already in the tree.
## The optional L01 model and ground query enable the brief surface interaction.
func setup(vehicle, quality: int = 2, launch_model: Node3D = null, ground_height: Callable = Callable()) -> bool:
	if not is_instance_valid(vehicle) or not vehicle.is_inside_tree() or not is_inside_tree():
		push_error("Add the vehicle and exhaust to the scene before setup")
		return false
	if is_instance_valid(_bank):
		_bank.free()
		_deck.free()
	outlets.clear()
	packets.clear()
	detail = -1
	_last = 0.
	_ship = vehicle
	_tanker = vehicle.kind == "tanker"
	_pad = launch_model if _tanker else null
	_height = ground_height
	_bank = Node3D.new()
	_bank.name = "Nozzles"
	add_child(_bank)
	_deck = Node3D.new()
	_deck.name = "Surface"
	add_child(_deck)
	_grains = null
	for record: Dictionary in vehicle.manifest.nodes:
		var key: String = record.name
		if not record.has("socket"):
			continue
		var axis := Vector3(record.socket.outward[0],record.socket.outward[1],record.socket.outward[2])
		var origin: Vector3 = vehicle.to_local(vehicle.socket(key))
		if key == "BellExit":
			_attach(key,origin,axis,Vector3.ONE*1.337,14.5,.54,Kind.BELL)
		elif key in JETS:
			_attach(key,origin,axis,Vector3.ONE*.164,10.5,.67,Kind.VALVE)
		elif key in CRUISE:
			var radius := 1.609 if key == "EngineTrim" else 2.89
			_attach(key,origin,axis,Vector3.ONE*radius,16.75,.49,Kind.BELL)
	if outlets.size() != (5 if _tanker else 3):
		push_error("Unexpected flight-art exhaust sockets")
		return false
	if _pad:
		for key in ["FlameGuide","VentNorth","VentSouth"]:
			if not _pad.find_child(key,true,false):
				push_error("Missing L01 marker "+key)
				return false
		_guide = _marker("FlameGuide")
		_deck.global_transform = _pad.global_transform
		for key: String in VENTS:
			var lip := _marker(key)
			var axis := (lip-_guide).slide(UP).normalized()
			var origin := lip-axis*6.6
			_attach(key,origin,axis,Vector3(1.406,.161,1.125),11.9,.034,Kind.CHANNEL)
		_grains = MeshInstance3D.new()
		_grains.name = "Regolith"
		_grains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var particulate := ShaderMaterial.new()
		particulate.shader = GRAIN
		_grains.material_override = particulate
		_deck.add_child(_grains)
	set_detail(quality)
	sample(0.,0.)
	return true


func _marker(key: String) -> Vector3:
	var mark := _pad.find_child(key,true,false) as Node3D
	return _pad.to_local(mark.global_position)


func _attach(key: String, p: Vector3, axis: Vector3, size: Vector3,
		run: float, flare: float, mode: int) -> void:
	var source := Outlet.new()
	outlets[key] = source
	source.mode = mode
	source.run = run
	source.flare = flare
	source.radius = size.z
	source.seed = .813*outlets.size()
	var parent := _deck if mode == Kind.CHANNEL else _bank
	var up := Vector3.FORWARD if absf(axis.y) > .9 else UP
	var rotation := Basis.looking_at(-axis,up)
	source.field.name = key+"Exhaust"
	source.field.hide()
	source.field.transform = Transform3D(rotation*Basis.from_scale(size),p)
	source.field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	source.material.shader = GAS
	source.material.set_shader_parameter("mode",mode)
	source.material.set_shader_parameter("seed",source.seed)
	source.material.set_shader_parameter("flare",flare)
	source.material.set_shader_parameter("support",run)
	source.field.material_override = source.material
	parent.add_child(source.field)
	source.lamp.name = key+"Spill"
	source.lamp.hide()
	source.lamp.position = p+axis*(6.6 if mode==Kind.CHANNEL else .34*size.z)
	source.lamp.light_color = [Color("f6e1cb"),Color("c6dbff"),Color("ffd3a4")][mode]
	source.lamp.omni_range = [size.z*5.4,1.51,4.86][mode]
	source.lamp.omni_attenuation = 1.45
	source.lamp.light_specular = .52
	parent.add_child(source.lamp)


func set_detail(quality: int) -> void:
	var q := clampi(quality,0,3)
	if detail == q:
		return
	detail = q
	var shapes := {}
	for source: Outlet in outlets.values():
		var key := Vector2(source.run,source.flare)
		if not shapes.has(key):
			shapes[key] = _envelope(source.run,source.flare,SECTORS[q])
		source.field.mesh = shapes[key]
		source.material.set_shader_parameter("taps",TAPS[q])
		source.lamp.visible = source.field.visible and (q >= 2 or source.mode == Kind.BELL)
	if _grains and is_instance_valid(_pad):
		_spray(COUNT[q])


## clock_s and ignition_age_s are absolute seconds. Jet order is LF, LR, RF, RR.
## A negative ignition age keeps the launch grains off in independent orbital shots.
func sample(clock_s: float, throttle: float = 0., jets: Vector4 = Vector4.ZERO,
		ignition_age_s: float = -1.) -> void:
	if not is_instance_valid(_ship) or not _ship.is_inside_tree():
		if _bank:
			_bank.hide()
			_deck.hide()
		return
	_bank.global_transform = _ship.global_transform
	_bank.visible = _ship.is_visible_in_tree()
	_deck.visible = is_instance_valid(_pad) and _pad.is_inside_tree() and _pad.is_visible_in_tree()
	var phase := fposmod(clock_s,TAU)
	if not _tanker:
		for key: String in CRUISE:
			_fire(outlets[key],throttle if _ship.parts.CruiseHot.visible else 0.,phase)
		return
	var power := clampf(throttle,0.,1.) if _ship.parts.EngineHot.visible else 0.
	var cutoff := INF
	if _deck.visible:
		_deck.global_transform = _pad.global_transform
		var offset := _pad.to_local(_ship.socket("BellExit"))-_guide
		var lateral := Vector2(offset.x,offset.z).length()
		if lateral < 9. and offset.y > 0.:
			cutoff = offset.y
		var into_trench := (1.-smoothstep(.58,2.17,lateral))*(1.-smoothstep(1.82,12.4,offset.y))
		for key: String in VENTS:
			_fire(outlets[key],power*into_trench,phase)
		_grains.visible = ignition_age_s >= 0. and ignition_age_s <= _last
		(_grains.material_override as ShaderMaterial).set_shader_parameter("age",ignition_age_s)
	_fire(outlets.BellExit,power,phase,cutoff)
	for i in 4:
		_fire(outlets[JETS[i]],jets[i] if _ship.built.Guidance else 0.,phase)


func _fire(source: Outlet, valve: float, phase: float, clearance: float = INF) -> void:
	var power := clampf(valve,0.,1.)
	var live := power>.003 and clearance>.002
	source.field.visible = live
	source.lamp.visible = live and (detail >= 2 or source.mode == Kind.BELL)
	if not live:
		return
	var run := minf(clearance/source.radius,source.run*(.24+.76*sqrt(power)))
	var gain := smoothstep(.003,.154,power)*pow(power,.72)
	source.material.set_shader_parameter("burn",gain)
	source.material.set_shader_parameter("reach",maxf(.002,run))
	source.material.set_shader_parameter("clock_phase",phase)
	var flux: float = [11.5,.73,3.9][source.mode]
	source.lamp.light_energy = flux*gain*(.977+.023*sin(29.*phase+source.seed))


## Closed support volume for the analytic ray integral, local exhaust axis +Z.
static func _envelope(run: float, flare: float, n: int) -> ArrayMesh:
	var positions := PackedVector3Array()
	var indices := PackedInt32Array()
	for k in 2:
		for i in n:
			var circle := Vector2.from_angle(TAU*i/n)*(1.+float(k)*run*flare)
			positions.append(Vector3(circle.x,circle.y,run*k))
	positions.append(Vector3.ZERO)
	positions.append(Vector3(0.,0.,run))
	for i in n:
		var j := (i+1)%n
		indices.append_array(PackedInt32Array([i,i+n,j,j,i+n,j+n,2*n,i,j,2*n+1,j+n,i+n]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result


## This short-lived spray starts outside the 26 m paved apron. The terrain is
## queried when the rig is built, never during playback. The pad may be yawed.
func _floor_at(local: Vector3) -> float:
	if not _height.is_valid():
		return 0.
	var world := _pad.to_global(local)
	return float(_height.call(world.x,world.z))-_pad.global_position.y


static func _at(start: Vector3, velocity: Vector3, t: float) -> Vector3:
	return start+velocity*t-UP*(.81*t*t)


func _impact(start: Vector3, velocity: Vector3, radius: float) -> float:
	var before := 0.
	# A fast grain can clear the terrace into the much lower valley.
	for sample_index in range(1,385):
		var after := sample_index*.0625
		var point := _at(start,velocity,after)
		if point.y <= _floor_at(point)+radius:
			for k in 10:
				var half := (before+after)*.5
				point = _at(start,velocity,half)
				if point.y > _floor_at(point)+radius:
					before = half
				else:
					after = half
			return after
		before = after
	return before


func _directions() -> Array[Vector3]:
	var axes: Array[Vector3] = []
	for key: String in VENTS:
		axes.append((_marker(key)-_guide).slide(UP).normalized())
	return axes


func _eject(i: int, rng: RandomNumberGenerator, axes: Array[Vector3]) -> Array:
	var axis := axes[i%2]
	var lateral := axis.cross(UP)
	var chip := rng.randf()<.104
	var radius := rng.randf_range(.013,.042) if chip else rng.randf_range(.006,.018)
	var side := rng.randf_range(-1.,1.)
	var start := axis*rng.randf_range(13.16,14.77)+lateral*(side*1.66)
	start.y = _floor_at(start)+radius+.008
	var speed := rng.randf_range(5.8,14.4) if chip else rng.randf_range(9.1,37.7)
	var bearing := axis.rotated(UP,side*-.17+rng.randf_range(-.134,.134))
	var rise := minf(2.55,speed*rng.randf_range(.033,.103))
	var velocity := bearing*speed+UP*rise
	var birth := .107+pow(rng.randf(),1.27)*1.59
	return [chip, radius, start, velocity, birth]


func _spray(count: int) -> void:
	packets.clear()
	_last = 0.
	var rng := RandomNumberGenerator.new()
	rng.seed = 86021357
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var corners := PackedVector2Array()
	var motion := PackedFloat32Array()
	var shape := PackedFloat32Array()
	var indices := PackedInt32Array()
	var bounds := AABB(Vector3.ZERO,Vector3.ONE)
	var tetra := [Vector3(1.,.2,-.1),Vector3(-.5,.83,.48),Vector3(-.43,-.45,.62),Vector3(-.26,-.51,-.89)]
	var quad := [Vector2(-1.,-1.),Vector2(-1.,1.),Vector2(1.,1.),Vector2(1.,-1.)]
	var axes := _directions()
	for i in count:
		var emission := _eject(i,rng,axes)
		var chip: bool = emission[0]
		var radius: float = emission[1]
		var start: Vector3 = emission[2]
		var velocity: Vector3 = emission[3]
		var birth: float = emission[4]
		var rise := velocity.y
		var duration := _impact(start,velocity,radius)
		var phase := rng.randf()
		_last = maxf(_last,birth+duration)
		packets.append({"start":start,"velocity":velocity,"birth":birth,"duration":duration,"radius":radius})
		bounds = bounds.expand(start).expand(_at(start,velocity,duration))
		bounds = bounds.expand(_at(start,velocity,minf(duration,rise/1.62)))
		var a := i*4
		for j in 4:
			positions.append(start)
			normals.append(tetra[j].normalized() if chip else UP)
			corners.append(quad[j])
			motion.append_array(PackedFloat32Array([velocity.x,velocity.y,velocity.z,birth]))
			shape.append_array(PackedFloat32Array([duration,radius,phase,float(chip)]))
		indices.append_array(PackedInt32Array([a,a+1,a+2,a+2,a+3,a]))
		if chip:
			indices.append_array(PackedInt32Array([a+1,a,a+3,a+1,a+3,a+2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_CUSTOM0] = motion
	arrays[Mesh.ARRAY_CUSTOM1] = shape
	arrays[Mesh.ARRAY_INDEX] = indices
	var mask := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},mask)
	_grains.mesh = mesh
	_grains.custom_aabb = bounds.grow(.26)
