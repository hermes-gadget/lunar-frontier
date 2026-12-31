extends "res://scripts/frontier/orbit/structure_drawing.gd"
## Cabin luminaires belong to the occupied model. No private clock, new
## simulation loads or environment edits. Isolate after fitting the circuit.
const Pressure := preload("res://scripts/frontier/orbit/structure_pressure.gd")
const KEY := &"working_light"
const ROOMS := ["core","lab","dock","spine","habitat","farm","gallery","wheel"]


class Circuit:
	var kind: String
	var fills: Array[OmniLight3D] = []
	var task: SpotLight3D
	var marks: ShaderMaterial
	var live := false
	var close := false
	var mask := 0
	var last := -1.


static func add_to(node: Node3D, kind: String, level: int) -> void:
	if not node or kind not in ROOMS or node.has_meta(KEY):return
	var model := node as Assembly
	if not model or not model.body or model._lamps.is_empty():return
	var circuit := Circuit.new()
	circuit.kind = kind
	circuit.fills = model._lamps
	if kind in ["core","lab","farm","dock","habitat"]:
		circuit.task = _pool(node,kind,level)
	if kind != "wheel":
		var shop := new()
		shop.unit = model
		circuit.marks = shop._departure(kind)
	node.set_meta(KEY,circuit)
	update(node,model._live,true,0.)


static func _pool(node: Node3D, kind: String, level: int) -> SpotLight3D:
	# The forward ECLSS bar spans x ±0.785 at y 2.414, z -3.18.
	# Aim across the controls instead of lighting the whole pressure hull.
	var source := SpotLight3D.new()
	source.name = "WorkBar"
	source.position = Vector3(-.37,2.282,-3.18)
	var aim := Vector3(.14,-.69,-2.96)
	if kind == "habitat":aim = Vector3(-.43,-1.14,-2.96)
	source.basis = Basis.looking_at(aim-source.position,Z)
	source.spot_angle = 56.
	source.spot_angle_attenuation = .84
	source.spot_attenuation = .88
	source.spot_range = 4.63
	source.shadow_enabled = false
	source.light_specular = .43
	source.distance_fade_enabled = true
	source.distance_fade_begin = 6.6 if level < 2 else 10.
	source.distance_fade_length = 3.7
	node.add_child(source)
	return source


func _departure(kind: String) -> ShaderMaterial:
	# Paired phosphor chevrons below the hand grips, outside the 2.8 m
	# opening. One instanced draw covers all four sides of the cabin.
	var material := unit.alert_paint.duplicate() as ShaderMaterial
	var copies := []
	for i in 4:
		var b: Basis = Pressure.PORTS[i]
		var reach := 2.36 if kind == "spine" else (2.8 if i%2 else 4.5)
		copies.append(Transform3D(b*AFT,b.z*reach))
	for side: float in SIDES:
		var base := Vector3(side*1.614,-1.397,.164)
		lid(base,Vector3(.316,.166,.107),.031,CARBON)
		for i in 2:
			var point := base+Vector3(side*(i-.5)*.125,0,.06)
			for signum: float in SIDES:
				var stroke := Basis(Z,side*signum*.69)
				block(point+Y*signum*.028,Vector3(.097,.021,.014),LENS,stroke)
	release("EgressMarkers",copies,19.,false,material)
	return material


static func _isolate(source: Light3D, mask: int) -> void:
	# The camera tests VisualInstance3D.layers. The lamp separately
	# tests lit geometry using light_cull_mask.
	source.layers = mask
	source.light_cull_mask = mask
	source.shadow_caster_mask = mask


static func update(node: Node3D, powered: bool, near: bool, t: float) -> void:
	if not node or not node.has_meta(KEY):return
	var circuit := node.get_meta(KEY) as Circuit
	var mask := circuit.fills[0].light_cull_mask
	if circuit.mask != mask or circuit.close != near or circuit.live != powered:
		circuit.mask = mask
		circuit.close = near
		circuit.live = powered
		circuit.last = -1.
		for source in circuit.fills:
			_isolate(source,mask)
			source.visible = near
			if circuit.kind == "wheel":continue
			var energy := 1.43 if circuit.fills.size() == 1 else 1.07
			if circuit.kind == "gallery":energy *= .65
			source.light_color = Color("fff2dd") if powered else Color("ff9c62")
			source.light_energy = energy if powered else .37
		if circuit.task:
			_isolate(circuit.task,mask)
			circuit.task.visible = near
			circuit.task.light_color = Color("ffd8a2") if powered else Color("ff8746")
			circuit.task.light_energy = 1.54 if powered else .27
		if circuit.marks:
			var tone := Color("96e5db") if powered else Color("ff8738")
			circuit.marks.set_shader_parameter("lamp",tone)
	if not circuit.marks:return
	# A steady lit state. During a power loss the battery strip breathes
	# slowly without ever going dark. Only update a nearby strip at 12 Hz.
	if circuit.last >= 0. and (powered or not near or absf(t-circuit.last)<.083):return
	var strength := .84 if powered else 1.11+.104*sin(t*1.37)
	circuit.marks.set_shader_parameter("power",strength)
	circuit.last = t
