extends Node3D
## One manufactured orbital assembly. The station owns time and power.
## A preview has the same geometry as a fitted unit, without lights or solids.
const Solid := preload("res://scripts/structures/solid.gd")
const Finish := preload("res://shaders/cabin_fittings.gdshader")
const Headline := preload("res://assets/identity/apogee.ttf")
const Index := preload("res://assets/identity/transit.ttf")
const WARM := Color("ffe8ce")
const COOL := Color("84e7ed")
const AMBER := Color("ff772a")
const INK := Color("142b37")
const PAPER := Color("fff8dd")

var kind := ""
var tier := 0
var body: StaticBody3D
var paint := ShaderMaterial.new()
var signal_paint := ShaderMaterial.new()
var alert_paint := ShaderMaterial.new()
var _pane := BoxMesh.new()
var _lamps: Array[OmniLight3D] = []
var _drives: Array[Drive] = []
var _live := false


class Drive:
	var part: Node3D
	var rest: Transform3D
	var axis: Vector3
	var rate: float
	var excursion: float
	var slide: bool

	func sample(t: float) -> void:
		var phase := fposmod(t * rate, TAU)
		var stroke := excursion * sin(phase)
		if slide:
			part.position = rest.origin + axis * stroke
		else:
			part.basis = rest.basis * Basis(axis, phase if excursion == 0. else stroke)


func configure(type: String, quality: int, solid: bool) -> void:
	name = type.capitalize()
	kind = type
	tier = clampi(quality, 0, 4)
	if solid:
		var room := type in ["core","gallery","lab","habitat","spine","dock"]
		body = Solid.fixed(self,"PressureHull" if room else "Frame")
	for surface: ShaderMaterial in [paint,signal_paint,alert_paint]:
		surface.shader = Finish
	var glass := StandardMaterial3D.new()
	glass.resource_name = "Orbital fused silica"
	glass.albedo_color = Color(.30,.64,.79,.082)
	glass.roughness = .14
	glass.metallic = .19
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.rim_enabled = true
	glass.rim = .32
	glass.rim_tint = .57
	_pane.material = glass


func lamp(at: Vector3) -> void:
	if not body:return
	var source := OmniLight3D.new()
	source.position = at
	source.omni_range = 6.1
	source.omni_attenuation = .93
	source.light_specular = .58
	source.distance_fade_enabled = true
	source.distance_fade_begin = 16. if tier < 2 else 30.
	source.distance_fade_length = 6.
	source.shadow_enabled = false
	add_child(source)
	_lamps.append(source)


func _power(online: bool) -> void:
	_live = online
	paint.set_shader_parameter("lamp", WARM if online else AMBER)
	paint.set_shader_parameter("power", 1.68 if online else .19)
	signal_paint.set_shader_parameter("lamp", COOL if online else AMBER)
	signal_paint.set_shader_parameter("power", 1.21 if online else .10)
	alert_paint.set_shader_parameter("lamp", AMBER)
	alert_paint.set_shader_parameter("power", 1.32 if online else .41)
	for light in _lamps:
		light.light_color = WARM if online else Color("ff8e44")
		light.light_energy = (1.18 if _lamps.size() > 1 else 1.64) if online else .34


func motor(part: Node3D, axis: Vector3, rate: float, excursion := 0., slide := false) -> void:
	var drive := Drive.new()
	drive.part = part
	drive.rest = part.transform
	drive.axis = axis
	drive.rate = rate
	drive.excursion = excursion
	drive.slide = slide
	_drives.append(drive)


func sample(t: float, powered: bool) -> void:
	if powered != _live:_power(powered)
	if powered:
		for drive in _drives:drive.sample(t)


func pane(at: Transform3D, dimensions: Vector3) -> void:
	# Panes need separate sorting origins on opposite sides of the cabin.
	var piece := MeshInstance3D.new()
	piece.mesh = _pane
	piece.transform = Transform3D(at.basis.scaled_local(dimensions),at.origin)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)


func print_plate(at: Transform3D, words: String, height: float, span: float,
		ink: Color, title: bool) -> void:
	var label := Label3D.new()
	var face: Font = Headline if title else Index
	label.text = words
	label.font = face
	label.font_size = 80
	label.outline_size = 0
	var width := face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,80).x
	label.pixel_size = minf(height / 80.,span / maxf(1.,width))
	label.modulate = ink
	label.double_sided = false
	label.visibility_range_end = clampf(height * 158.,8.,45.)
	label.visibility_range_end_margin = 1.2
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.transform = at
	add_child(label)
