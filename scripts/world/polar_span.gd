extends Node3D
## Visual terrain outside the survey. The collision field, its horizon test
## and the map's limits remain in the original reference frame.
const SPANS := {"polar_range":512, "polar_cap":1536}
const RANGES := preload("res://shaders/polar_range.gdshader")
const SAMPLES := [Vector2i(66,21),Vector2i(93,32),Vector2i(144,53),Vector2i(204,81)]
var _surface := ShaderMaterial.new()
var _strip := PlaneMesh.new()
var _detail := -1


## Flight loads the two annuli on its existing terrain worker. A damaged or
## missing extra file leaves the authored charts available for navigation.
static func read(label:String) -> Dictionary:
	var path := "res://assets/orbit/"+label+".lfh"
	if not SPANS.has(label) or not FileAccess.file_exists(path):return {}
	var side:int = SPANS[label]
	var offset := 2*side*side
	var bytes := FileAccess.get_file_as_bytes(path).decompress(2*offset,FileAccess.COMPRESSION_DEFLATE)
	if bytes.size()!=2*offset:return {}
	var h := Image.create_from_data(side,side,false,Image.FORMAT_RH,bytes.slice(0,offset))
	var slope := Image.create_from_data(side,side,false,Image.FORMAT_RG8,bytes.slice(offset))
	if not h or not slope or slope.generate_mipmaps()!=OK:return {}
	var result:={}
	result[label]=slope
	result[label+"_height"]=h
	return result


static func has_chart(label:String, charts:Dictionary) -> bool:
	if not SPANS.has(label):return false
	for channel:String in [label,label+"_height"]:
		if not charts.get(channel) is Image:return false
		var bitmap:Image = charts[channel]
		var side:int = SPANS[label]
		if bitmap.get_size()!=Vector2i(side,side):return false
		if bitmap.get_format()!=(Image.FORMAT_RG8 if channel==label else Image.FORMAT_RH):return false
	return true


static func bind_chart(label:String, charts:Dictionary, target:ShaderMaterial) -> bool:
	if not has_chart(label,charts):return false
	for channel:String in [label,label+"_height"]:
		target.set_shader_parameter(channel,ImageTexture.create_from_image(charts[channel]))
	return true


func setup(relief:Texture2D, quality:int) -> void:
	name = "PolarRanges"
	_surface.shader = RANGES
	if not bind_chart("polar_range",read("polar_range"),_surface):return
	_surface.set_shader_parameter("bench",relief)
	set_detail(quality)
	for side in 4:
		var quad := MeshInstance3D.new()
		quad.mesh = _strip
		quad.material_override = _surface
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		quad.custom_aabb = AABB(Vector3(-100000.,-12000.,-100000.),Vector3(200000.,21000.,91900.))
		quad.rotation.y = side*PI*.5
		add_child(quad)


func set_detail(level:int) -> void:
	if level==_detail:return
	_detail = level
	var count:Vector2i = SAMPLES[_detail]
	_strip.subdivide_width = count.x-1
	_strip.subdivide_depth = count.y-1
	_surface.set_shader_parameter("samples",[3,5,9,13][_detail])


func illuminate(source:Vector3) -> void:
	_surface.set_shader_parameter("solar",source)
