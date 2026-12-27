extends Node3D
## B18 tethered soil sampler. The palm holds a spring carriage in camera space.
## Only the retriever, its cable, work light and ejecta travel in world metres.
## This is a follower of the field action clock. It never awards a sample.

const ASSET := "res://assets/sampler/sampler.glb"
const GRASP := Vector3(.192, -.154, -.462)
const SEAT := Vector3(0, .104, -.238)
const N := 16
const GRAVITY := 1.62

var engaged := false
var phase := 0.
var deep := false
var target := Vector3.ZERO
var extension := 0.
var _draw := 0.
var _spin := 0.
var _beat := 0.
var _aim := Vector3.ZERO
var _piston: Node3D
var _chuck: Node3D
var _gauge: Node3D
var _bit: MeshInstance3D
var _line: MeshInstance3D
var _torch: SpotLight3D
var _spray: MultiMeshInstance3D
var _ages := PackedFloat32Array()
var _starts := PackedVector3Array()
var _vectors := PackedVector3Array()
var _cursor := 0
var _dust_clock := 0.


func install(mask: int) -> void:
	hide()
	name = "Thumper"
	position = GRASP
	basis = Basis.looking_at(Vector3(-.235, .055, -.97).normalized(), Vector3(-.55, .83, -.06))
	var rig := (load(ASSET) as PackedScene).instantiate() as Node3D
	add_child(rig)
	_piston = rig.get_node("Percussion")
	_chuck = rig.get_node("Chuck")
	_gauge = rig.get_node("Pointer")
	_bit = rig.get_node("Core")
	for part in rig.get_children():
		if part is MeshInstance3D:
			part.layers = 1 | mask
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			part.ignore_occlusion_culling = true
			part.lod_bias = 2.
	# A single dynamic wire instead of stretching the player's arm across
	# the full five-metre collection radius. Pivot at the chuck face.
	_line = MeshInstance3D.new()
	_line.name = "Return"
	var wire := CylinderMesh.new()
	wire.height = 1.
	wire.top_radius = .004
	wire.bottom_radius = .00145
	wire.radial_segments = 8
	var braid := StandardMaterial3D.new()
	braid.albedo_color = Color("d88d44")
	braid.roughness = .61
	braid.metallic = .43
	wire.material = braid
	_line.mesh = wire
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	_line.top_level = true
	_bit.top_level = true
	_torch = SpotLight3D.new()
	_torch.name = "WorkLight"
	_torch.light_color = Color("fff2d9")
	_torch.light_specular = .5
	_torch.spot_angle = 17.
	_torch.spot_angle_attenuation = .92
	_torch.spot_attenuation = .68
	add_child(_torch)
	_torch.top_level = true
	_spray = MultiMeshInstance3D.new()
	_spray.name = "Fragments"
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var regolith := StandardMaterial3D.new()
	regolith.albedo_color = Color("675f5c")
	regolith.roughness = .96
	_spray.material_override = regolith
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = rig.get_node("Spall").mesh
	rig.get_node("Spall").free()
	batch.instance_count = N
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(-Vector3.ONE * 3., Vector3.ONE * 6.)
	_spray.multimesh = batch
	add_child(_spray)
	_spray.top_level = true
	_spray.transform = Transform3D.IDENTITY
	_starts.resize(N)
	_vectors.resize(N)
	_ages.resize(N)
	stow()


func stow() -> void:
	hide()
	_draw = 0.
	extension = 0.
	_ages.fill(INF)
	_dust_clock = 0.
	engaged = false


func drawing(dt: float, eye: Camera3D, allowed: bool) -> bool:
	if not allowed:
		if visible or engaged: stow()
		return false
	# The colony can suspend a completed cut for 210 ms while the user
	# keeps the button down. Stay poised without a second draw animation.
	if engaged:
		_aim = target + Vector3.UP * (.52 if deep else .34)
		var offset := _aim - eye.global_position
		if offset.length_squared() < .12 or offset.normalized().dot(-eye.global_basis.z) < .38:
			engaged = false
	_draw = move_toward(_draw, 1. if engaged else 0., dt / .133)
	if _draw <= 0.:
		if visible: stow()
		return false
	show()
	return true


func pose(hands: Node3D, dt: float, motion: float) -> void:
	var lift := smoothstep(0., 1., _draw)
	var t := phase if engaged else 0.
	var throwing := smoothstep(.049, .121, t) if deep else smoothstep(.18, .36, t)
	var retract := smoothstep(.932, 1., t) if deep else smoothstep(.75, 1., t)
	var reach := throwing - retract
	# A short launch, repeated slow strikes into an industrial seam, and
	# a separately driven fast rotary cutter. No shake of the actual camera.
	_beat = fposmod(_beat + dt * TAU * (6. if deep else 4.5), TAU)
	_spin = fposmod(_spin + dt * 27. * (1. - retract) * throwing, TAU)
	var push := sin(_beat) * reach
	var kick := sin(PI * throwing) + maxf(0., push) * .38
	_piston.position.z = -.184 + .012 * push
	_chuck.position.z = -.2 + .012 * push
	_chuck.rotation.z = _spin
	_gauge.rotation.z = 1.96 - 4.12 * t + push * .09
	var angle := -.12 * (1. - lift) + motion * (.048 * kick + .01 * push)
	var turn := Basis(Vector3.RIGHT, angle) * Basis(Vector3.BACK, -.33)
	var hold := Vector3(.077, -.067 - .54 * (1. - lift), .025)
	hold += Vector3(.006 * push, .009 * kick, .026 * kick - .024 * reach) * motion
	hands.transform *= Transform3D(turn, GRASP + hold - turn * GRASP)

	var mouth := to_global(SEAT + Vector3.BACK * .012 * push)
	var travel := _aim - mouth
	var length := travel.length()
	if length < .04:
		stow()
		return
	var axis := travel / length
	var forward := Basis.looking_at(axis, Vector3.UP if absf(axis.y) < .98 else Vector3.BACK)
	var axis_frame := global_basis.orthonormalized().slerp(forward, smoothstep(0., .15, reach))
	var fraction := smoothstep(0., .43, reach)
	var size := lerpf(global_basis.z.length(), 1., fraction)
	extension = maxf(0., length - (.56 if deep else .4) + .023 * push) * reach
	var tip := mouth + axis * extension
	_bit.global_transform = Transform3D(axis_frame.rotated(-axis_frame.z, _spin).scaled(Vector3.ONE * size), tip)
	_line.visible = extension > .006
	if _line.visible:
		var wire := Basis(Quaternion(Vector3.UP, axis)).scaled_local(Vector3(1., extension, 1.))
		_line.global_transform = Transform3D(wire, mouth.lerp(tip, .5))
	_torch.global_transform = Transform3D(forward, mouth + axis * .035)
	_torch.spot_range = clampf(length + .65, 1., 6.3)
	_torch.light_energy = lift * (4.6 + 1.7 * reach) if engaged else 0.
	_spall(dt, tip, axis, reach > .97)


func _spall(dt: float, point: Vector3, axis: Vector3, striking: bool) -> void:
	# Seed in world space, so fragments don't turn with the player's head.
	# The sequence is local to the tool and never consumes the terrain RNG.
	if striking and dt > 0.:
		_spray.global_position = point
		_dust_clock -= dt
		if _dust_clock <= 0.:
			_dust_clock += .103
			for i in 3:
				var a := _cursor * 2.4
				_ages[_cursor] = 0.
				_starts[_cursor] = point
				_vectors[_cursor] = Vector3(cos(a) * .62, .32 + .19 * sin(a * 3.), sin(a) * .62) - axis * .57
				_cursor = (_cursor + 1) % N
	else:
		_dust_clock = 0.
	var count := 0
	for j in N:
		var time := _ages[j]
		if time >= .61: continue
		_ages[j] += dt
		var point_now := _starts[j] + _vectors[j] * time + Vector3.DOWN * (.5 * GRAVITY * time * time)
		var scale_now := (.01 + (j % 4) * .004) * (1. - smoothstep(.38, .61, time))
		var spin := Basis(Vector3(1., 0., .56).normalized(), j + time * 13.).scaled(Vector3.ONE * scale_now)
		_spray.multimesh.set_instance_transform(count, Transform3D(spin, point_now - _spray.global_position))
		count += 1
	_spray.multimesh.visible_instance_count = count
