extends Node3D
## One visual payload scale on each top rail and a third at the tailgate.
## Read the same store as the manifest. No polling or simulated inventory.
const Yard := preload("res://scripts/sim/yard.gd")
const FONT := preload("res://assets/identity/transit.ttf")
const MODEL := "res://assets/weighbridge/gauge.glb"
const NAMES := ["PortDial", "StarboardDial", "RearDial"]
const CELL_COUNT := 12
const PITCH := 0.078
const AMBER := 0.85
const EMPTY := Color("c0d2de")
const WORKING := Color("51f4db")
const NEAR_FULL := Color("ffac43")
const SHORT := {"ore":"ORE", "frame":"FRAMES", "ice":"ICE", "silica":"SILICA",
	"ilmenite":"ILMENITE", "water":"WATER", "oxygen":"OXYGEN", "hydrogen":"H2",
	"basalt":"BASALT", "glass":"GLASS", "titanium":"TITANIUM", "valves":"VALVES", "lenses":"LENSES"}

var model: Node3D
var mass_kg := 0.0
var rated_kg := 0.0
var product := ""
var mixed := false
var bars := 0
var state := "empty"
var mass_labels: Array[Label3D] = []
var stock_labels: Array[Label3D] = []
var lamps: MultiMeshInstance3D
var _lit := StandardMaterial3D.new()
var _shown := false


func _label(socket: Node3D, x: float, id: String) -> Label3D:
	var label := Label3D.new()
	label.name = id
	label.font = FONT
	label.font_size = 100
	label.pixel_size = .00113
	label.outline_size = 0
	label.double_sided = false
	label.shaded = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end = 34.
	label.visibility_range_end_margin = 3.
	label.position = Vector3(x, .031, .005)
	socket.add_child(label)
	return label


static func cell_transform(socket: Node3D, index: int) -> Transform3D:
	return socket.transform.translated_local(Vector3((index - 5.5) * PITCH, -.071, .004))


func make() -> void:
	if model:
		return
	name = "LoadGauge"
	model = (load(MODEL) as PackedScene).instantiate()
	add_child(model)
	var template := model.find_child("CellLens", true, false) as MeshInstance3D
	template.hide()
	var scale_strip := MultiMesh.new()
	scale_strip.transform_format = MultiMesh.TRANSFORM_3D
	scale_strip.mesh = template.mesh
	scale_strip.instance_count = CELL_COUNT * NAMES.size()
	for face in NAMES.size():
		var socket := model.find_child(NAMES[face], true, false) as Node3D
		socket.rotation.y = [-PI * .5, PI * .5, 0.][face]
		mass_labels.append(_label(socket, -.239, "Mass"))
		stock_labels.append(_label(socket, .239, "Product"))
		for i in CELL_COUNT:
			# Group by graduation so one count illuminates identical lamps
			# on all three faces in a single instanced draw.
			scale_strip.set_instance_transform(i * NAMES.size() + face, cell_transform(socket, i))
	lamps = MultiMeshInstance3D.new()
	lamps.name = "LitCells"
	lamps.multimesh = scale_strip
	_lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamps.material_override = _lit
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lamps)
	display({})


func _write(labels: Array[Label3D], text: String, tint: Color) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
	for label in labels:
		label.pixel_size = minf(.0012, .430 / maxf(width, 1.))
		label.text = text
		label.modulate = tint


func display(stock: Dictionary) -> void:
	if not model:
		return
	var biggest := 0.
	var count := 0
	var lead := ""
	for key: String in stock:
		var kg: float = Yard.Catalog.CARGO[key].kg * stock[key]
		if kg <= 0.:
			continue
		count += 1
		# Same first-in tie handling as the physical pallet on CargoAnchor.
		if kg > biggest:
			biggest = kg
			lead = key
	var label:String=SHORT.get(lead,Yard.Catalog.CARGO.get(lead,{}).get("code",lead))
	weigh(lead,label,count>1,Yard.Line.mass(stock),Yard.TRUCK_LIMIT)


static func kg_text(kg:float)->String:
	return ("%.2f"%kg).trim_suffix("0").trim_suffix(".0")


func weigh(lead:String,label:String,combined:bool,total:float,capacity:float)->void:
	if not model or capacity<=0.:return
	if _shown and lead == product and mixed == combined and mass_kg == total and rated_kg==capacity:
		return
	_shown = true
	product = lead
	mass_kg = total
	mixed = combined
	rated_kg = capacity
	var fraction := mass_kg / rated_kg
	var tint := EMPTY
	state = "empty"
	bars = 0
	var cargo := "EMPTY"
	if not product.is_empty():
		cargo = label
		if mixed:
			cargo += "+"
		tint = NEAR_FULL if fraction >= AMBER else WORKING
		state = "near_full" if fraction >= AMBER else "working"
		# Reserve the final segment for a truly full hold.
		bars = clampi(roundi(CELL_COUNT * fraction), 1, CELL_COUNT - 1)
		if fraction >= 1.:
			bars = CELL_COUNT
			state = "full"
	_lit.albedo_color = tint
	lamps.multimesh.visible_instance_count = bars * NAMES.size()
	_write(mass_labels, kg_text(mass_kg)+" KG", tint)
	_write(stock_labels, cargo, Color("ebf4ef") if bars else EMPTY)
