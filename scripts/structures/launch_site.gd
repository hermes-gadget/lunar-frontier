extends Node3D
## L01 and G01 are independent, powered buildings. Use the Blender pivots,
## collision schedule and service sockets in the released site manifests.
const Solid:=preload("res://scripts/structures/solid.gd")
const Vehicle:=preload("res://scripts/vehicles/flight_art.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
const TANKS:=["Oxygen","Hydrogen"]
const HATCH:=["GalleryInner","GalleryOuter"]
const TRAVEL:=.974
var kind:=""
var model:Node3D
var parts:={}
var origins:={}
var body:StaticBody3D
var shapes:={}
var offsets:={}
var lights:={}
var tanker:Vehicle
var hull:StaticBody3D
var sequence:=false
var sight_distance:=0.
var sight_angle:=0.
var sight_camera:=Transform3D.IDENTITY
var sight_fov:=7.
var _supply:=-1
var _quality:=1
var _inner:=-1.
var _outer:=-1.
var _load:={}
var _flown:=false
var _fill:=-1


static func make(type:String,physical:=true) -> Node3D:
	var rig:=new()
	rig.kind=type
	rig.name="Departure" if type=="launch" else "Observation"
	rig._make(physical)
	return rig


func _make(physical:bool) -> void:
	var path:=Catalog.model(kind)
	model=(load(path) as PackedScene).instantiate()
	add_child(model)
	var spec:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path.get_basename()+".json"))
	for key:String in spec.mesh.nodes:
		var part:=model.find_child(key,true,false) as Node3D
		assert(part,"Missing "+key)
		parts[key]=part
		origins[key]=part.transform
	if physical:
		body=Solid.fixed(self,"Shell")
		for box:Dictionary in spec.godot_collision_boxes:
			var shape:=Solid.box(body,Vehicle.vector(box.centre),Vehicle.vector(box.size))
			shape.name=box.name
			if box.has("rotation_degrees"):shape.rotation_degrees=Vehicle.vector(box.rotation_degrees)
			shapes[box.name]=shape
			if box.has("driver"):offsets[box.driver]=shape.position
		for key:String in spec.lights:_lamp(key,spec.lights[key])
	if kind=="launch":
		if physical:
			tanker=Vehicle.make("tanker")
			add_child(tanker)
			tanker.position=parts.TankerRoot.position
			_tanker_body()
		arm(0.,0.)
		show_load({},false,false)
	else:
		set_doors(0.,0.)
		cutoff(0.,0.)
	set_power(false)


func _lamp(key:String,spec:Dictionary) -> void:
	var source:Light3D
	if key in ["LiftLight","PanelLight","TowerLight"]:
		source=SpotLight3D.new()
		source.spot_range=spec.radius
		source.spot_angle=48.
		source.spot_attenuation=1.34
		source.basis=Basis.looking_at(Vehicle.vector(spec.target)-Vehicle.vector(spec.position))
	else:
		source=OmniLight3D.new()
		source.omni_range=spec.radius
		source.omni_attenuation=1.39
	source.light_color=Color(spec.colour_srgb)
	source.light_energy=spec.energy
	if key.begins_with("Instrument"):source.light_specular=.025
	source.position=Vehicle.vector(spec.position)
	source.name=key+"Emitter"
	source.distance_fade_enabled=true
	source.distance_fade_begin=38. if kind=="gallery" else 104.
	source.distance_fade_length=18.
	source.shadow_enabled=false
	lights[key]=source
	add_child(source)


func _tanker_body() -> void:
	# Only the four landing struts, lower guard, engine and cargo bay can
	# be reached from the deck. Remove this whole group on liftoff.
	hull=Solid.fixed(self,"TankerFootprint")
	for side:float in [-1.,1.]:
		for end:float in [-1.,1.]:
			var foot:=Vector3(side*3.72,1.2,end*3.72)
			Solid.column(hull,foot+Vector3.UP*.14,.61,.28)
			Solid.strut(hull,foot,Vector3(side*1.9,4.1,end*1.9),.24)
	Solid.column(hull,Vector3(0,6.24,0),2.46,9.63)
	Solid.box(hull,Vector3(-3.16,4.67,0),Vector3(1.81,2.48,3.09))


func socket(key:String) -> Vector3:
	if is_inside_tree():return parts[key].global_position
	return transform*model.transform*parts[key].position


func aim_scope(at:Vector3) -> void:
	# The raised tripod has two bearings at OpticalAxis. Align its barrel
	# about that axle, with the sight eye behind the eyecup, on any slope.
	var pivot:Vector3=parts.OpticalAxis.position
	var ray:=to_local(at)-pivot
	sight_distance=ray.length()
	sight_angle=atan2(ray.y,ray.z)
	var rotation_axis:=Basis(Vector3.RIGHT,-sight_angle)
	parts.GalleryOptic.transform=Transform3D(rotation_axis,pivot-rotation_axis*pivot)*origins.GalleryOptic
	var eye:=to_global(pivot-ray.normalized()*.63)
	sight_camera=Transform3D(Basis.looking_at(at-eye),eye)
	# Frame a 24 m vertical strip through the middle of the tower.
	sight_fov=rad_to_deg(2.*atan2(12.,sight_distance))


func at_scope(eye:Transform3D) -> bool:
	if sight_distance<=0.:return false
	var feet:=to_local(eye.origin)
	return absf(feet.x)<.78 and feet.z>1.68 and feet.z<3.38 and feet.y<2.65 and eye.basis.z.dot(sight_camera.basis.z)>.83


func set_quality(detail:int) -> void:
	_quality=detail
	if kind=="gallery":
		for key:String in lights:
			lights[key].shadow_enabled=key.begins_with("CabinLight") and detail>=2
	elif lights.has("TowerLight"):lights.TowerLight.shadow_enabled=detail>=2
	_light()


func _light() -> void:
	for key:String in lights:
		lights[key].visible=_supply>0 and (_quality>0 or not key.begins_with("Instrument"))


func set_power(on:bool) -> void:
	if _supply==int(on):return
	_supply=int(on)
	_light()
	if kind=="gallery":
		for key in ["GalleryLight","GalleryGuide","GalleryStatus"]:parts[key].visible=on
	else:
		parts.LaunchStatus.visible=on
		parts.LaunchFlood.visible=on


func set_doors(inner:float,outer:float) -> void:
	if inner==_inner and outer==_outer:return
	_inner=inner
	_outer=outer
	for key:String in HATCH:
		var opening:=inner if key=="GalleryInner" else outer
		parts[key+"Signal"].visible=opening>.93
		for side:String in ["Left","Right"]:
			var label:=key+side
			var shift:=Vector3(-TRAVEL if side=="Left" else TRAVEL,0,0)*opening
			parts[label].position=origins[label].origin+shift
			if offsets.has(label):shapes[label].position=offsets[label]+shift


func zone(feet:Vector3) -> String:
	var p:=to_local(feet)
	if p.y<.49 or p.y>3.518:return ""
	if p.z>-.698 and p.z<=4.544 and absf(p.x)<4.364:return "gallery"
	if p.y<3.113 and p.z>=-3.727 and p.z<=-.698 and absf(p.x)<1.25:return "airlock"
	return ""


func cutoff(open:float,pressed:float) -> void:
	var start:Transform3D=origins.CutoffGuard
	parts.CutoffGuard.basis=start.basis.rotated(Vector3.RIGHT,-1.72*open)
	parts.CutoffButton.position=origins.CutoffButton.origin-Vector3.BACK*.033*pressed
	parts.CutoffLight.visible=pressed>.2


func arm(oxygen:float,hydrogen:float,flow:=false) -> void:
	for element:String in TANKS:
		var amount:=oxygen if element=="Oxygen" else hydrogen
		var key:=element+"Boom"
		parts[key].position=origins[key].origin-Vector3.RIGHT*2.4*amount
		parts[element+"Flow"].visible=flow and amount>=.999


func _bar(key:String,amount:float) -> void:
	var bar:Node3D=parts[key]
	bar.visible=amount>0.
	bar.scale.x=clampf(amount,.001,1.)


func show_load(receipt:Dictionary,powered:bool,departed:bool,conditioning:=false) -> void:
	if sequence:return
	var status:=int(powered)+int(conditioning)*2
	if _flown==departed and _fill==status and _load==receipt:return
	_fill=status
	_load=receipt.duplicate()
	_flown=departed
	var material:=0.
	var fluid:=0.
	for k:String in Vehicle.HOLD:
		var count:=0 if departed else clampi(receipt.get(k,0),0,Vehicle.HOLD[k])
		if k.ends_with("_liquid"):fluid+=count
		else:material+=count
	_bar("LaunchFuelGauge",fluid/48.)
	_bar("LaunchCargoGauge",material/6.)
	parts.LaunchReady.visible=powered and not conditioning
	parts.LaunchHold.visible=conditioning
	arm(1. if not departed and receipt.get("tank",0)>=1 else 0.,
		1. if not departed and receipt.get("tank",0)>=2 else 0.,powered and conditioning)
	if hull:hull.collision_layer=0 if departed else 1
	if not tanker:return
	tanker.visible=not departed
	if not departed:tanker.assemble(receipt,powered)
