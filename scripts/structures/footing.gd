extends MeshInstance3D
## Small-scale displaced soil. The collision and optical horizon still use the
## region's graded height field. A single surface follows the actual near tiles.

const Catalog := preload("res://scripts/sim/catalog.gd")
const CONTACTS := "res://assets/footings/contacts.json"
const DISTANCE := [24.0, 37.0, 52.0, 68.0]
static var _survey: Dictionary = {}
var bearing_triangles := 0
var _terrain: WeakRef
var _coverage: Rect2


static func make(u: Dictionary, field, quality: int = 1) -> Node3D:
	var result = new()
	result.name = "RegolithContact"
	# A headless planner has no terrain material and needs no extra geometry.
	if field == null or not field.has_meta(&"regolith_material"):
		return result
	var link := field.get_meta(&"regolith_material") as WeakRef
	if link == null or link.get_ref() == null:
		return result
	if _survey.is_empty():
		_survey = JSON.parse_string(FileAccess.get_file_as_string(CONTACTS))
	if not _survey.profiles.has(u.kind):
		return result
	var builder := ContactMesh.new()
	var pos: Vector3 = u.position
	builder.random.seed = hash([str(u.kind), roundi(pos.x * 32.0), roundi(pos.z * 32.0)])
	for foot: Array in _survey.profiles[u.kind]:
		builder.shoe(Vector2(foot[0], foot[1]), _survey.shapes[int(foot[2])])
	result.bearing_triangles=builder.triangles.size()/3
	if Catalog.CARDS.has(u.kind):
		var card: Dictionary = Catalog.CARDS[u.kind]
		builder.earthworks(field, pos, u.yaw, card.size, card.get("offset", Vector2.ZERO))
	result.mesh = builder.finish()
	result.material_override = link.get_ref()
	result.custom_aabb = result.mesh.get_aabb().grow(1.1)
	if field.has_meta(&"regolith_surface"):
		result._terrain = field.get_meta(&"regolith_surface")
		var box: AABB = result.mesh.get_aabb()
		var extent := box.position.abs().max(box.end.abs())
		var radius := Vector2(extent.x, extent.z).length() + 0.25
		# Enclose all permitted yaws, including a later solar array turn.
		result._coverage = Rect2(Vector2(pos.x, pos.z) - Vector2.ONE * radius,
				Vector2.ONE * (radius * 2.0))
	result.set_quality(quality)
	return result


func _enter_tree() -> void:
	if _terrain != null and _terrain.get_ref() != null:
		_terrain.get_ref().reserve_grade(_coverage, 1)


func _exit_tree() -> void:
	if _terrain != null and _terrain.get_ref() != null:
		_terrain.get_ref().reserve_grade(_coverage, -1)


func set_quality(quality: int) -> void:
	visibility_range_end = DISTANCE[clampi(quality, 0, 3)]
	visibility_range_end_margin = 3.0
	# The centimetre features receive shadows, but are too small for clean
	# self-shadowing in the directional cascades at grazing incidence.
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


class ContactMesh:
	var random := RandomNumberGenerator.new()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var follows := PackedVector2Array()
	var tint := PackedVector2Array()
	var triangles := PackedInt32Array()

	func put(p: Vector2, height: float, seat: float, shade: float, amount: float) -> void:
		vertices.append(Vector3(p.x, height, p.y))
		normals.append(Vector3.UP)
		# UV.x controls how firmly the inner edge seats against the machine.
		# UV2.x modulates the local mineral bed. Y > 1.5 selects shaped soil.
		follows.append(Vector2(seat, 0.0))
		tint.append(Vector2(shade, 2.0 + amount))

	func face(a: int, b: int, c: int) -> void:
		triangles.append(a)
		triangles.append(b)
		triangles.append(c)

	func ribbon(start: int, count: int, steps: int, loop: bool) -> void:
		for i in count:
			var a := start + i * steps
			var b := start + ((i + 1) % count) * steps
			var prev := start + ((i + count - 1) % count) * steps
			var left := a if not loop and i == 0 else prev
			var right := a if not loop and i == count - 1 else b
			for j in steps:
				var along := vertices[right + j] - vertices[left + j]
				var across := vertices[a + mini(j + 1, steps - 1)] - vertices[a + maxi(0, j - 1)]
				var n := along.cross(across)
				normals[a + j] = n.normalized() if n.y > 0.000001 else Vector3.UP
				if j == steps - 1 or right == a:
					continue
				face(a + j, a + j + 1, b + j)
				face(b + j, a + j + 1, b + j + 1)

	func cleave(a: Vector3, b: Vector3, c: Vector3, tone: float) -> void:
		var normal := (c - a).cross(b - a).normalized()
		var first := vertices.size()
		for v: Vector3 in [a, b, c]:
			var tint_factor := 0.72 if v.y < 0.0 else 1.0
			put(Vector2(v.x, v.z), v.y, 0.0, tone * tint_factor, 0.96)
			normals[-1] = normal
		face(first, first + 1, first + 2)

	func fragments(p: Vector2, count: int, scale: float) -> void:
		# Each chip has an embedded base and a chipped, inclined upper face.
		for i in count:
			var radius := random.randf_range(0.011, 0.042) * scale
			var axis := Vector2.RIGHT.rotated(random.randf_range(-PI, PI))
			var side := Vector2(-axis.y, axis.x) * random.randf_range(0.48, 0.93)
			var mid := p + axis * random.randf_range(0.014, 0.121)
			var rise := radius * random.randf_range(0.26, 0.61)
			var shade := random.randf_range(0.61, 1.19)
			var sides := 4 if i % 2 == 0 else 5
			var ring := PackedVector3Array()
			var crown := PackedVector3Array()
			var width := random.randf_range(0.32, 0.69)
			for j in sides:
				var a := (float(j) + random.randf_range(-0.15, 0.15)) * TAU / sides
				var outward := (axis * cos(a) + side * sin(a)) * radius
				var base := mid + outward * random.randf_range(0.94, 1.19)
				var cap := mid + outward * width
				ring.append(Vector3(base.x, -0.004, base.y))
				crown.append(Vector3(cap.x, rise * (1.0 + 0.52 * cos(a)), cap.y))
			for j in sides:
				var k := (j + 1) % sides
				var colour := shade * random.randf_range(0.82, 1.02)
				cleave(ring[j], ring[k], crown[k], colour)
				cleave(ring[j], crown[k], crown[j], colour)
			for j in range(1, sides - 1):
				cleave(crown[0], crown[j], crown[j + 1], shade)

	func shoe(center: Vector2, contour: Array) -> void:
		var path := PackedVector2Array()
		var size := Vector2.ZERO
		for point: Array in contour:
			var p := Vector2(point[0], point[1])
			size = size.max(p.abs())
			path.append(center + p)
		var broad := maxf(size.x, size.y) > 0.8
		var pitch := 0.21 if broad else 0.113
		var strength := clampf(size.length() * 0.62 + 0.72, 0.8, 1.14)
		var phase := random.randf_range(-PI, PI)
		var noise := random.randf_range(0.3, 0.83)
		var start := vertices.size()
		var chips := PackedVector2Array()
		var length := 0.0
		for i in path.size():
			var a := path[i]
			var b := path[(i + 1) % path.size()]
			var side := b - a
			var segments := maxi(1, ceili(side.length() / pitch))
			var tangent := side.normalized()
			var prev := (a - path[(i + path.size() - 1) % path.size()]).normalized()
			for j in segments:
				var forward := (prev + tangent).normalized() if j == 0 else tangent
				var out := Vector2(forward.y, -forward.x)
				var p := a + side * (float(j) / segments)
				var sweep := sin(phase + length * 7.8) * 0.36 + sin(length * 12.7 - phase) * 0.24
				noise = 0.4 * noise + 0.6 * random.randf()
				var ridge := clampf(noise + sweep, 0.05, 1.0)
				var w := strength * (0.09 + ridge * 0.095 + random.randf() * 0.035)
				var h := strength * (0.012 + ridge * 0.031)
				# From under the foot, through the dark crush line and the
				# displaced crest, to the undisturbed soil outside the skirt.
				put(p - out * 0.009, -0.011, 1.0, 0.24, 0.1)
				put(p + out * 0.004, 0.006, 1.0, 0.36, 0.28)
				put(p + out * w * 0.17, h * 0.51, 0.96, 0.57 + noise * 0.14, 0.93)
				put(p + out * w * 0.39, h, 0.70, 0.96 + noise * 0.21, 0.92)
				put(p + out * w * 0.72, h * 0.41, 0.20, 0.91 + noise * 0.15, 0.68)
				put(p + out * w, -0.013, 0.0, 1.0, 0.0)
				var ds := side.length() / segments
				length += ds
				if random.randf() < ds * (0.65 + ridge * 1.22):
					chips.append(p + out * w * random.randf_range(0.92, 1.88))
		ribbon(start, (vertices.size() - start) / 6, 6, true)
		for p in chips:
			fragments(p, random.randi_range(2, 4), strength)

	func earthworks(field, position: Vector3, yaw: float, size: Vector2, offset: Vector2) -> void:
		# The survey tap is near the outer part of the 2.6 m grade taper.
		# On level ground and between adjacent level beds do not raise a kerb.
		var origin := Vector2(position.x, position.z)
		var half := size * 0.5
		for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var along := Vector2(-side.y, side.x)
			var span := absf(along.dot(size))
			var n := maxi(7, ceili(span / 0.21))
			var taps := PackedFloat32Array()
			var path := PackedVector2Array()
			var phase := random.randf_range(0, TAU)
			var strongest := 0.0
			for j in n + 1:
				var d := (float(j) / n - 0.5) * span
				var at := offset + half * side + along * d
				var world := origin + (at + side * 2.17).rotated(-yaw)
				var cut: float = field.height(world.x, world.y) - position.y
				var rim := smoothstep(0.026, 0.152, absf(cut))
				rim *= smoothstep(0., 0.72, span * 0.5 - absf(d))
				rim *= clampf(0.52 + sin(d * 2.19 + phase) * 0.56 + random.randf_range(-0.36, 0.36), 0., 1.)
				strongest = maxf(strongest, rim)
				path.append(at)
				taps.append(rim if cut > 0.0 else -rim)
			if strongest < 0.18:
				continue
			var start := vertices.size()
			var chips := PackedVector2Array()
			for j in n + 1:
				var amount := absf(taps[j]) * 0.64
				amount += absf(taps[maxi(j - 1, 0)]) * 0.18
				amount += absf(taps[mini(j + 1, n)]) * 0.18
				var w := random.randf_range(0.246, 0.356)
				var low := 0.013 * (1. - amount)
				var h := amount * random.randf_range(0.017, 0.032) - low
				var weave := 0.22 + 0.06 * sin(phase + j * 0.51)
				var p := path[j] + side * (weave + random.randf_range(-0.03, 0.03))
				var tone := 0.83 if taps[j] > 0.0 else 0.91
				put(p, -0.015, 0., 1., 0.)
				put(p + side * w * 0.14, h * 0.13, 0., 1.0, 0.05)
				put(p + side * w * 0.28, h * 0.55, 0., tone, 0.54)
				put(p + side * w * 0.47, h, 0., 0.95 + amount * 0.15, 0.75)
				put(p + side * w * 0.74, h * 0.45, 0., 0.96, 0.52)
				put(p + side * w * 0.89, h * 0.07, 0., 1., 0.05)
				put(p + side * w, -0.02, 0., 1., 0.)
				if random.randf() < amount * 0.52:
					chips.append(p + side * w * random.randf_range(0.88, 1.93))
			ribbon(start, n + 1, 7, false)
			for p in chips:
				fragments(p, random.randi_range(2, 4), 1.2)

	func finish() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = follows
		arrays[Mesh.ARRAY_TEX_UV2] = tint
		arrays[Mesh.ARRAY_INDEX] = triangles
		var surface := ArrayMesh.new()
		surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return surface
