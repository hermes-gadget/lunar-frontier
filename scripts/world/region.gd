class_name PolarRegion
extends RefCounted
## One metre samples shared by collision, shading, survey tools, routing and power.
## CPU terrain and its GPU counterpart stay independent of render distance.

const LIMIT := 3072
const SPAN := LIMIT * 2 + 1
const SAFE_LIMIT := 3000
const SITES := {
	"Landing Bench": Vector2i(0, 0),
	"Kiln Quarry": Vector2i(-70, -57),
	"Sun Saddle": Vector2i(99, -76),
	"Cold Cut": Vector2i(-583, -705),
	"Switchback Pass": Vector2i(-1180, -485),
	"Glass Flats": Vector2i(1300, -1430),
	"Far Spur": Vector2i(-1850, 1730),
	"Departure Terrace": Vector2i(1370, 850)
}

var _heights: PackedFloat32Array
var _surface: Image
var _texture: Texture2D


func read() -> bool:
	if not _heights.is_empty():
		return true
	var buf := PackedByteArray()
	for i in 4:
		var data := FileAccess.get_file_as_bytes("res://assets/terrain/polar_%d.lfh" % i)
		var size := (1537 if i == 3 else 1536) * SPAN * 2
		var strip := data.decompress(size, FileAccess.COMPRESSION_DEFLATE)
		if strip.size() != size:
			push_error("Missing or corrupt polar relief strip %d." % i)
			return false
		buf.append_array(strip)
	_surface = Image.create_from_data(SPAN, SPAN, false, Image.FORMAT_RH, buf)
	var cpu := Image.create_from_data(SPAN, SPAN, false, Image.FORMAT_RH, buf)
	cpu.convert(Image.FORMAT_RF)
	_heights = cpu.get_data().to_float32_array()
	return _heights.size() == SPAN * SPAN


func texture() -> Texture2D:
	if _texture == null:
		_texture = ImageTexture.create_from_image(_surface)
	return _texture


func height(x: float, z: float) -> float:
	var px := clampf(x + LIMIT, 0.0, SPAN - 1.001)
	var pz := clampf(z + LIMIT, 0.0, SPAN - 1.001)
	var a := int(pz) * SPAN + int(px)
	var b := a + SPAN
	var fx := px - int(px)
	return lerpf(lerpf(_heights[a], _heights[a + 1], fx),
			lerpf(_heights[b], _heights[b + 1], fx), pz - int(pz))


func ground(point: Vector2) -> Vector3:
	return Vector3(point.x, height(point.x, point.y), point.y)


func site(label: String) -> Vector3:
	return ground(Vector2(SITES[label]))


func up(x: float, z: float, step := 1.0) -> Vector3:
	return Vector3(height(x - step, z) - height(x + step, z), step * 2.0,
			height(x, z - step) - height(x, z + step)).normalized()


func covers_ray(origin: Vector3, end: Vector3, interval := 4.0) -> bool:
	var delta := end - origin
	var steps := ceili(delta.length() / interval)
	for s in range(1, steps):
		var p := origin + delta * (float(s) / steps)
		if absf(p.x) > LIMIT or absf(p.z) > LIMIT:
			break
		if height(p.x, p.z) > p.y:
			return true
	return false


func sun_visible(origin: Vector3, direction: Vector3) -> bool:
	if direction.y <= 0.0:
		return false
	# The local horizon is steep near the ground. Widen samples as the angular
	# diameter of terrain detail falls below that of the Sun.
	var d := 1.0
	while d < LIMIT * 2:
		var p := origin + d * direction
		if absf(p.x) > LIMIT or absf(p.z) > LIMIT:
			break
		if height(p.x, p.z) > p.y:
			return false
		d += clampf(d * 0.008, 1.0, 12.0)
	return true


func collision_patch(center: Vector2i, width: int) -> HeightMapShape3D:
	var rows := PackedFloat32Array()
	var a := (LIMIT + center.y - (width >> 1)) * SPAN + LIMIT + center.x - (width >> 1)
	for j in width:
		rows.append_array(_heights.slice(a, a + width))
		a += SPAN
	var shape := HeightMapShape3D.new()
	shape.map_width = width
	shape.map_depth = width
	shape.map_data = rows
	return shape
