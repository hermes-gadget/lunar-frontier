extends Node3D
## Curved, moving lunar ground for local metre-scale flight and dock scenes.
## Put the camera and the ships near this node's origin. Local +Y is up.
## This node owns only the lunar surface. Lighting, sky and simulation stay outside.

const Span := preload("res://scripts/world/polar_span.gd")
const RADIUS := 1_737_400.0
const TERRACE := Vector2(1370.,850.)
const MORNING := Vector3(.9435,.1461,.2975)
const LIMB := preload("res://shaders/orbit.gdshader")
const CHARTS := {"highlands":3072, "uplands":2048, "terrace":1536, "secondaries":1024}
const SAMPLING := [Vector2i(168,96),Vector2i(256,144),Vector2i(416,226),Vector2i(640,323)]
const SHADOW_SAMPLES := [8,12,17,24]

var altitude := 110000.
var downrange := 0.
var heading := Vector2.UP
var launch := TERRACE
var sun := MORNING
var frame := Basis.IDENTITY
var detail := -1
var _body := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _loaded := false


func _init() -> void:
	_body.name = "LunarLimb"
	_body.ignore_occlusion_culling = true
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.custom_aabb = AABB(Vector3.ONE*-4096.,Vector3.ONE*8192.)
	_body.material_override = _material
	add_child(_body)


## Optional CPU preparation during a loading transition. Does no GPU or scene work.
## Pass the resulting dictionary to setup() on the main thread, then release it.
static func read_charts() -> Dictionary:
	var images := {}
	for label: String in CHARTS:
		var width: int = CHARTS[label]
		var raw := FileAccess.get_file_as_bytes("res://assets/orbit/"+label+".lfh")
		var offset := 0 if label == "secondaries" else width*width*2
		var size := width*width*4+offset
		var data := raw.decompress(size, FileAccess.COMPRESSION_DEFLATE)
		if data.size() != size:
			push_error("Missing or corrupt lunar chart "+label)
			return {}
		if offset > 0:
			images[label+"_height"] = Image.create_from_data(width,width,false,Image.FORMAT_RH,data.slice(0,offset))
		var chart := Image.create_from_data(width,width,false,Image.FORMAT_RGBA8,data.slice(offset))
		if chart.generate_mipmaps() != OK:
			push_error("Unable to filter lunar chart "+label)
			return {}
		images[label] = chart
	for band:String in Span.SPANS:
		images.merge(Span.read(band))
	return images


## An optional, already read PolarRegion supplies live one-metre heights near the field.
## The atlas is sufficient for an orbital shot without loading an entire campaign.
func setup(quality: int = 2, field = null, prepared: Dictionary = {}) -> bool:
	if not _loaded:
		var charts := read_charts() if prepared.is_empty() else prepared
		if charts.is_empty():
			return false
		_material.shader = LIMB
		for label: String in CHARTS:
			var channels := [label] if label == "secondaries" else [label,label+"_height"]
			for key: String in channels:
				if not charts.get(key) is Image:
					push_error("Missing prepared lunar chart "+key)
					return false
				_material.set_shader_parameter(key,ImageTexture.create_from_image(charts[key]))
		var ready := true
		for band:String in Span.SPANS:
			if not Span.has_chart(band,charts):
				ready=false
				break
		if ready:
			for band:String in Span.SPANS:Span.bind_chart(band,charts,_material)
		_material.set_shader_parameter("measured",ready)
		_loaded = true
	var survey:Texture2D=field.texture() if field!=null else null
	# Expedition relief is 6145 samples at 1 m. The larger field uses a 4 m grid.
	var spacing:=4. if survey and survey.get_width()==4001 else 1.
	var radius:=.5*spacing*(survey.get_width()-1) if survey else 3072.
	_material.set_shader_parameter("survey_radius",radius)
	_material.set_shader_parameter("survey_span",2.*radius+spacing)
	_material.set_shader_parameter("polar",survey)
	_material.set_shader_parameter("live_region",survey != null)
	set_detail(quality)
	stage(altitude,downrange,heading,sun,launch)
	return true


## Altitude is metres above the same zero datum as PolarRegion, not distance
## from the centre. Heading and origin are in X/Z map axes. Sun points to source.
func stage(altitude_m: float, downrange_m: float = 0., heading_xz: Vector2 = Vector2.UP,
		sun_to_source: Vector3 = MORNING, origin_xz: Vector2 = TERRACE) -> void:
	altitude = maxf(altitude_m,1.)
	downrange = downrange_m
	heading = heading_xz.normalized() if not heading_xz.is_zero_approx() else Vector2.UP
	sun = (sun_to_source if not sun_to_source.is_zero_approx() else MORNING).normalized()
	launch = origin_xz
	# Parallel transport along a great circle. Local up at every stop is still +Y.
	frame = _advance(launch,launch.length()) * _advance(heading,downrange)
	var inner := maxf(240.,altitude*1.24)
	var outer := minf(1_900_000.,1.29*sqrt(2.*RADIUS*(altitude+9000.)))
	_material.set_shader_parameter("height_m",altitude)
	_material.set_shader_parameter("shell",Vector2(inner,log(1.+outer/inner)))
	_material.set_shader_parameter("local_to_chart",frame)
	_material.set_shader_parameter("chart_sun",frame*sun)


func set_detail(quality: int) -> void:
	var q := clampi(quality,0,SAMPLING.size()-1)
	if q == detail:
		return
	detail = q
	_body.mesh = _rings(SAMPLING[q])
	_material.set_shader_parameter("shadow_samples",SHADOW_SAMPLES[q])


## Local position of a point on the original X/Z terrain chart, including height.
## Useful for keeping the same launch pad in a descending camera's sight line.
func local_point(point: Vector3) -> Vector3:
	var xz := Vector2(point.x,point.z)
	var radial := frame.transposed()*(_advance(xz,xz.length())*Vector3.UP)
	# Stable at small angles, where (cos(angle)-1) loses the entire curvature term.
	var sag := RADIUS*(radial.x*radial.x+radial.z*radial.z)/maxf(1.+radial.y,.000001)
	return Vector3(radial.x*(RADIUS+point.y),point.y*radial.y-sag-altitude,
			radial.z*(RADIUS+point.y))


## Angle below the horizon, in radians, before any local relief.
func limb_dip() -> float:
	return acos(RADIUS/(RADIUS+altitude))


static func _advance(xz: Vector2, distance: float) -> Basis:
	if is_zero_approx(distance) or xz.is_zero_approx():
		return Basis.IDENTITY
	return Basis(Vector3(xz.y,0.,-xz.x).normalized(),distance/RADIUS)


## Vertex data stores azimuth and a progress value, never planetary coordinates.
## A single centre and wrapped indices avoid radial cracks and a pole singularity.
static func _rings(counts: Vector2i) -> ArrayMesh:
	var n := counts.x
	var rows := counts.y
	var vertices := PackedVector3Array()
	var index := PackedInt32Array()
	vertices.resize(n*rows+1)
	index.resize(3*n*(2*rows-1))
	var next := 0
	for i in n:
		var direction := Vector2.from_angle(TAU*i/n)
		for j in rows:
			var a := 1+i+j*n
			var b := 1+(i+1)%n+j*n
			vertices[a] = Vector3(direction.x,float(j+1)/rows,direction.y)
			if j == 0:
				index[next] = 0
				index[next+1] = a
				index[next+2] = b
				next += 3
			else:
				index[next] = a-n
				index[next+1] = a
				index[next+2] = b-n
				index[next+3] = b-n
				index[next+4] = a
				index[next+5] = b
				next += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},0)
	return mesh
