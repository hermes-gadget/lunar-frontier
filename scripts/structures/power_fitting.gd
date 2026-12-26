extends MeshInstance3D
## One load-bearing socket, its share of the cross rail and a steerable boot.
## The sleeve rotates into the direction of this cable without moving its stud.
const MODEL := preload("res://assets/cables/fittings.glb")
const AXIAL := .167
const TOWER := .271
const PITCH := .212
const THROW := .231
const HV_SCALE := 1.29
const RANGE := [17., 23., 32., 42.]
static var _parts: Dictionary = {}
static var _heads: Dictionary = {}
var plug := MeshInstance3D.new()
var port: Transform3D
var axis: Transform3D
var mouth: Transform3D
var fan: Vector2i
var high := false
var size := 1.
var bend := 0.
var lateral := 0.
var depth := 1.
var link_sign := 0


static func _models() -> void:
	if not _parts.is_empty(): return
	var group := MODEL.instantiate()
	for piece:MeshInstance3D in group.find_children("*", "MeshInstance3D", true, false):
		_parts[piece.name] = piece.mesh
	group.free()


static func _append(data: Array, part: Mesh, offset: Vector3, scale_factor: float) -> void:
	var original := part.surface_get_arrays(0)
	var v: PackedVector3Array = original[Mesh.ARRAY_VERTEX]
	var id: PackedInt32Array = original[Mesh.ARRAY_INDEX]
	var start: int = data[Mesh.ARRAY_VERTEX].size()
	var pose := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale_factor), offset)
	data[Mesh.ARRAY_VERTEX].append_array(pose * v)
	for key in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		data[key].append_array(original[key])
	for i in id.size(): id[i] += start
	data[Mesh.ARRAY_INDEX].append_array(id)


static func _rail(tower: bool, slot: Vector2i, joining: int) -> Mesh:
	# Each connected stud owns exactly one heel. One central compression
	# ring is shared across the whole row, with no coincident faces.
	var receiver := slot.x == (slot.y >> 1)
	var key := Vector3i(joining, 1 + (slot.y % 2) if receiver else 0, int(tower))
	if _heads.has(key): return _heads[key]
	_models()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	data[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	data[Mesh.ARRAY_COLOR] = PackedColorArray()
	data[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	data[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
	data[Mesh.ARRAY_INDEX] = PackedInt32Array()
	var k := HV_SCALE if tower else 1.
	var arm := _arm(tower, slot)
	_append(data, _parts[&"Heel"], Vector3.ZERO, k)
	if joining:
		_append(data, _parts[&"Bridge"], Vector3.RIGHT * joining * PITCH * k * .5, k)
	if receiver:
		_append(data, _parts[&"Saddle" if tower else &"Receiver"], -arm, 1.)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	_heads[key] = result
	return result


static func _arm(tower: bool, slot: Vector2i) -> Vector3:
	var x := (float(slot.x) - .5*(slot.y - 1)) * PITCH
	return Vector3(x * (HV_SCALE if tower else 1.), 0., -TOWER if tower else -AXIAL)


func place(source: Transform3D, target: Vector3, slot: Vector2i, tower: bool,
		origin: Vector3, coat: Material, quality: int, extra := false, jumper := 0.) -> void:
	port = source
	high = tower
	fan = slot
	size = HV_SCALE if tower else 1.
	depth = jumper if jumper > 0. else 1.
	var carrier := _arm(high, fan)
	carrier.z *= depth
	axis = Transform3D(source.basis, source * carrier)
	# The right and left side contacts on T12 always react the load through
	# the lateral compression clamp. Only the bearing beyond the rail slews.
	# Use the receiver datum used to sort the rail. Measuring from individual
	# heels flips the bearing of the outside boot near an aft bearing of π.
	var aim := port.basis.transposed() * (target - port.origin)
	var gap := Vector2(aim.x, aim.z).length()
	var direction := clampf(atan2(aim.x, -aim.z), -.95, .95)
	lateral = direction
	var span := maxf(1., .5*(fan.y - 1))
	var side := (fan.x - .5*(fan.y - 1)) / span
	var slew := direction * .255 + .114 * side
	bend = .215 if high else .184 + .365 * (1. - smoothstep(1.34, 3.15, gap))
	if jumper > 0.:
		# Recess the gland along its stud on a short, direct cabinet jumper.
		# The radial seal and the cable keep their full outside diameter.
		bend = .093 * depth
		slew *= depth
	var rotate := Basis(Vector3.UP, -slew) * Basis(Vector3.RIGHT, -bend)
	var seat := axis.basis.scaled_local(Vector3(1.,1.,depth))
	var bearing := seat * rotate
	mouth = Transform3D(Basis.looking_at(-bearing.z,bearing.y), axis.origin - bearing.z * THROW * size)
	name = "Transmission saddle" if high else "Service socket"
	transform = Transform3D(seat, axis.origin - origin)
	link_sign = -1 if fan.x > 0 else 1 if extra else 0
	mesh = _rail(high, fan, link_sign)
	material_override = coat
	plug.name = "Strain relief"
	plug.mesh = _parts[&"Boot"]
	plug.basis = rotate.scaled(Vector3.ONE * size)
	plug.material_override = coat
	if not plug.get_parent(): add_child(plug)
	set_detail(quality)


func set_detail(quality: int) -> void:
	var q := clampi(quality, 0, 3)
	for part: MeshInstance3D in [self, plug]:
		part.visibility_range_end = RANGE[q] * (1.74 if high else 1.)
		part.visibility_range_end_margin = 2.
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q >= 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
