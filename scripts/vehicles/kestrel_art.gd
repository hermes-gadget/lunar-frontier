class_name KestrelArt
extends Node3D
## The cockpit, displays and wheel pivots survive save/load and chassis changes.
## Local origin is ground level at nominal suspension load.

const Gauge:=preload("res://scripts/vehicles/load_gauge.gd")
const MODEL := preload("res://assets/rover/kestrel_s6.glb")
const GLAZING := preload("res://assets/rover/glazing.gdshader")
const Freight := preload("res://scripts/structures/freight.gd")
const WHEEL_IDS := ["FL","FR","ML","MR","RL","RR"]
const RADIUS := 0.625
var model: Node3D
var wheels: Array[Node3D] = []
var bogies: Array[Node3D] = []
var arms: Array[Node3D] = []
var pivots: Array[Node3D] = []
var lights: Array[SpotLight3D] = []
var cabin: OmniLight3D
var door: Node3D
var eye: Node3D
var entry: Node3D
var exit: Node3D
var speed: Label3D
var stowed: Node3D
var current_cargo:=""
var gauge:Gauge


func make() -> void:
	model = MODEL.instantiate()
	name = "KestrelS6"
	add_child(model)
	gauge=Gauge.new()
	add_child(gauge)
	gauge.make()
	door = _part("GullWing_L")
	eye = _part("DriverEye")
	entry = _part("Boarding")
	exit = _part("Exit")
	for key in WHEEL_IDS:
		wheels.append(_part("Wheel_"+key))
		pivots.append(_part("Steer_"+key))
		bogies.append(_part("Suspension_"+key))
		arms.append(_part("Wishbone_"+key))

	var dial := _part("PilotDisplay")
	speed = Label3D.new()
	speed.text = "0.0"
	speed.pixel_size=.00078
	speed.font_size=76
	speed.outline_size=0
	speed.modulate=Color("c3ffff")
	speed.position.z=.004
	dial.add_child(speed)
	var pane := ShaderMaterial.new()
	pane.shader = GLAZING
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if part.name in ["Windshield","Port_Pane","Starboard_Pane"]:
			part.material_override = pane
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Hold the two small navigation plates at full detail over the last
		# metres of an approach. Imported coarse LODs erase engraved strokes.
		elif part.name in ["StarboardHatchDetails","PortHatchDetails"]:
			part.lod_bias = 10.
		elif part.name in ["CommandDeck","VacuumInterfaces","PaneFittings","TowCoupler","LoadRails","SampleCase_0","SampleCase_1"]:
			part.lod_bias = 3.
		if part.name in ["CommandDeck","Console","PressureLiner","PilotSeat","ObserverSeat","HandController","StarboardHatchDetails","PortHatchDetails"]:
			part.layers |= 4
	cabin = OmniLight3D.new()
	cabin.light_energy=.69
	cabin.light_color=Color("b8e3ff")
	cabin.light_cull_mask=4
	cabin.position=Vector3(0,2.54,-.62)
	cabin.omni_range=2.55
	cabin.light_specular=.21
	add_child(cabin)
	for side: float in [-1.,1.]:
		var beam := SpotLight3D.new()
		beam.name = "BeamPort" if side<0 else "BeamStarboard"
		beam.position = _part("Beam_L" if side < 0 else "Beam_R").position
		beam.rotation=Vector3(deg_to_rad(-4.65),deg_to_rad(side*-4.),0)
		beam.light_energy=34.5
		beam.light_color=Color("fafff1")
		beam.spot_range=86
		beam.spot_angle=32
		beam.spot_attenuation=1.18
		beam.spot_angle_attenuation=1.64
		lights.append(beam)
		add_child(beam)
	set_lights(false)


func set_lights(on: bool) -> void:
	for beam in lights:
		beam.visible = on


func display_speed(mps: float) -> void:
	speed.text = "%.1f" % absf(mps)


func move_wheel(index: int, height: float, steer: float, phase: float) -> void:
	bogies[index].position.y = height
	pivots[index].rotation.y = steer
	wheels[index].rotation.x = -phase
	var side := 1.0 if index % 2 else -1.0
	arms[index].rotation.z = asin(clampf((height - RADIUS) / (side * 0.566), -1.0, 1.0))


func set_hatch(amount: float) -> void:
	door.rotation.z = -deg_to_rad(102.0) * clampf(amount,0,1)


func _part(id: String) -> Node3D:
	var node := model.find_child(id,true,false) as Node3D
	assert(node != null,"Kestrel connector missing: "+id)
	return node


func show_load(stock:Dictionary) -> void:
	# The rack shows the heaviest cargo class. Repacked bulk cargo in the
	# hold is accounted by mass and detailed in the field desk manifest.
	var key:=""
	var biggest:=0.
	for item:String in stock:
		var amount:float=Freight.Catalog.CARGO[item].kg*stock[item]
		if amount<=biggest:continue
		key=item
		biggest=amount
	gauge.display(stock)
	if key==current_cargo: return
	current_cargo=key
	if is_instance_valid(stowed):
		stowed.hide()
		stowed.queue_free()
		stowed=null
	for i in 2:
		_part("SampleCase_"+str(i)).visible=key.is_empty()
	if key!="":
		stowed=Freight.item(key)
		_part("CargoAnchor").add_child(stowed)
