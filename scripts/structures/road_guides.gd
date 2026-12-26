extends Node3D
## Passive return stakes. No road generation, visor overlays or simulation.
## Place one group at the road datum and feed alternating left/right points.
const Roadside := preload("res://scripts/structures/roadside.gd")
const MODEL := "res://assets/guides/road.glb"
const OPTIC := preload("res://assets/guides/return.gdshader")
const NAMES := [&"StakeNear", &"StakeField", &"StakeHorizon"]
const DISTANCES := [
	Vector3(21., 62., 167.),
	Vector3(29., 86., 235.),
	Vector3(39., 119., 318.),
	Vector3(49., 148., 403.),
]
const REFRESH := 5.
const HALF_WIDTH := .22
const HEIGHT := 1.46
const TOE := .19

var _batches: Array[MultiMeshInstance3D] = []
var _poses: Array[Transform3D] = []
var _centres := PackedVector3Array()
var _last_eye := Vector3.ZERO
var _quality := 1
var _roadside := Roadside.new()
var _planted := PackedVector3Array()
var _pending := true


static func make(quality := 1) -> Node3D:
	var source := load(MODEL) as PackedScene
	if not source:
		push_error("The road guide profiles are unavailable")
		return null
	var guides = new()
	guides.name = "RoadGuides"
	guides._initialize_batches(source)
	guides.set_quality(quality)
	return guides


func _initialize_batches(source: PackedScene) -> void:
	var master := source.instantiate() as Node3D
	var insert := ShaderMaterial.new()
	insert.shader = OPTIC
	for key: StringName in NAMES:
		var model := master.find_child(key, true, false) as MeshInstance3D
		# Keep the imported master and its fallback materials untouched.
		var shape := model.mesh.duplicate() as ArrayMesh
		for i in shape.get_surface_count():
			if shape.surface_get_material(i).resource_name == "GuideReturn":
				shape.surface_set_material(i, insert)
		var batch := MultiMeshInstance3D.new()
		batch.name = key
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh = shape
		batch.visible = false
		add_child(batch)
		_batches.append(batch)
	master.free()


func invalidate() -> void:
	## Coalesce structural edits and rock cuts until the next camp frame.
	_pending = true


func follow(yard, wires: Dictionary, eye: Vector3) -> void:
	if _pending:
		_pending = false
		var points := _roadside.layout(yard, wires)
		if points != _planted:
			if eye.is_finite():
				_last_eye = eye
			set_pairs(points)
			return
	update_focus(eye)


func pair_count() -> int:
	return _centres.size()


func clear() -> void:
	## Empty without allocating a fresh set of mesh resources.
	_planted = PackedVector3Array()
	_centres.clear()
	_poses.clear()
	for batch in _batches:
		batch.visible = false
		batch.multimesh.visible_instance_count = 0


func set_pairs(centres: PackedVector3Array) -> void:
	## Alternating planted centres in this node's local coordinates.
	## Each Y is an independent ground height. Posts stay upright across
	## road camber. Their local +X arrows always point toward the lane.
	clear()
	_planted = centres
	for i in range(0, centres.size() - 1, 2):
		var left := centres[i]
		var right := centres[i + 1]
		if not left.is_finite() or not right.is_finite():
			continue
		var across := right - left
		across.y = 0.
		if across.length_squared() <= 4. * HALF_WIDTH * HALF_WIDTH:
			continue
		var inward := across.normalized()
		var along := inward.cross(Vector3.UP)
		_poses.append(Transform3D(Basis(inward, Vector3.UP, along), left))
		_poses.append(Transform3D(Basis(-inward, Vector3.UP, -along), right))
		_centres.append((left + right) * .5)
	_rebuild()


func set_quality(q: int) -> void:
	_quality = clampi(q, 0, 3)
	for level in _batches.size():
		var shadows := level == 0 or (level == 1 and _quality >= 2)
		_batches[level].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rebuild()


func update_focus(local_camera_position: Vector3, force := false) -> void:
	## The caller can forward its local view position every frame. Only
	## refresh on a five metre displacement or a forced camera change.
	if not local_camera_position.is_finite():
		return
	if not force and local_camera_position.distance_squared_to(_last_eye) < REFRESH * REFRESH:
		return
	_last_eye = local_camera_position
	_rebuild()


func _rebuild() -> void:
	if _centres.is_empty():
		return
	var extent: Vector3 = DISTANCES[_quality]
	var limit := extent * extent
	var levels := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	# Choose one tier per pair. At a bend one side can be notably closer
	# to the camera. Both stakes must still enter and leave together.
	for i in _centres.size():
		var d := _last_eye.distance_squared_to(_centres[i])
		if d > limit.z:
			continue
		var index := 0 if d <= limit.x else (1 if d <= limit.y else 2)
		levels[index].append(i * 2)
	for tier in _batches.size():
		var batch := _batches[tier]
		var mm := batch.multimesh
		var items: PackedInt32Array = levels[tier]
		var count := items.size() * 2
		if count > mm.instance_count:
			mm.instance_count = maxi(8, ceili(count * 1.25))
		mm.visible_instance_count = count
		batch.visible = count > 0
		if not count:
			continue
		var bounds := AABB(_poses[items[0]].origin, Vector3.ZERO)
		var k := 0
		for pair: int in items:
			for side in 2:
				var pose := _poses[pair + side]
				mm.set_instance_transform(k, pose)
				bounds = bounds.expand(pose.origin)
				k += 1
		# Bounds include the buried toe and all orientations of the head.
		var pad := Vector3(.28, TOE + .01, .28)
		mm.custom_aabb = AABB(bounds.position - pad, bounds.size + pad + Vector3(.28, HEIGHT + .01, .28))
