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
var ranges:=PackedByteArray()
var _surface: Image
var _texture: Texture2D
var _untouched: Dictionary[int,float] = {}
var revision := 0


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
	# Advisory distances for rover guidance. Height and collision queries
	# remain independent of these estimates.
	var survey:="res://assets/terrain/traverse.lfh"
	if FileAccess.file_exists(survey):
		const size:=751*751*6*2
		var maps:=FileAccess.get_file_as_bytes(survey).decompress(size,FileAccess.COMPRESSION_DEFLATE)
		if maps.size()==size:ranges=maps
	return _heights.size() == SPAN * SPAN


func texture() -> Texture2D:
	if _texture == null:
		_texture = ImageTexture.create_from_image(_surface)
	return _texture


func _put(index: int, altitude: float) -> void:
	var x := index%SPAN
	var z := index/SPAN
	_surface.set_pixel(x,z,Color(altitude,0,0,1))
	# Identical half-float rounding on the physical and visual surfaces.
	_heights[index]=_surface.get_pixel(x,z).r


func restore_terrain(publish := true) -> void:
	if _untouched.is_empty(): return
	for i: int in _untouched: _put(i,_untouched[i])
	_untouched.clear()
	if publish: _publish_earthworks()


func _publish_earthworks() -> void:
	if _texture is ImageTexture: _texture.update(_surface)
	revision+=1


func grade(installs: Array) -> void:
	# Reconstruct the cuts in stable order after removal or load. Only keep
	# displaced samples. The original regional survey is immutable on disk.
	var modified := not _untouched.is_empty()
	restore_terrain(false)
	var weights: Dictionary[int,float] = {}
	for pad: Dictionary in installs:
		var c: Vector3 = pad.center
		var center := Vector2(c.x,c.z)
		var half: Vector2 = pad.size*.5
		var radius := ceili(half.length()+4.)
		var taper := 2.6
		var az: float = pad.yaw
		for z in range(floori(c.z)-radius,ceili(c.z)+radius+1):
			for x in range(floori(c.x)-radius,ceili(c.x)+radius+1):
				if absi(x)>LIMIT or absi(z)>LIMIT: continue
				var delta := (Vector2(x,z)-center).rotated(az).abs()-half
				var outer := delta.max(Vector2.ZERO).length()
				if outer>taper: continue
				var weight := 1.-smoothstep(.45,taper,outer)
				var idx := (z+LIMIT)*SPAN+x+LIMIT
				if weight<=weights.get(idx,0.): continue
				var orig: float = _untouched.get(idx,_heights[idx])
				weights[idx]=weight
				if absf(orig-c.y)<.001 and not _untouched.has(idx): continue
				_untouched[idx]=orig
				_put(idx,lerpf(orig,c.y,weight))
	if modified or not _untouched.is_empty(): _publish_earthworks()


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
