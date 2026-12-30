extends Node3D
## Two short throw inspection lamps carried by the middle fenders.
## All measurements in the local Steer_ML / Steer_MR frames, in metres.
const WARM:=Color("ffd5aa")
const OPTIC:=Vector3(.366,.660,0.)
const CASES:=[
	# Anchor on the crown (outer rail x .168, y .716), cantilever past
	# the tyre face (x .298), then drop the lens clear of the ceramic lip.
	[Vector3(.243,.725,0.),Vector3(.228,.032,.118),Color("424a51")],
	[Vector3(.260,.747,0.),Vector3(.204,.016,.093),Color("dcd9cb")],
	[Vector3(.358,.709,0.),Vector3(.096,.062,.147),Color("dedbd0")],
	[Vector3(.362,.678,0.),Vector3(.093,.016,.132),Color("272c34")],
]
var spots:Array[SpotLight3D]=[]
var cases:MultiMesh
var lenses:MultiMesh
var glass:=StandardMaterial3D.new()
var _drive:=0.
var _weight:=0.
var _quality:=0
var _last:Array[Transform3D]=[Transform3D.IDENTITY,Transform3D.IDENTITY]


func _bank(label:String,count:int,material:StandardMaterial3D)->MultiMesh:
	var cube:=BoxMesh.new()
	cube.material=material
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=cube
	batch.instance_count=count
	var node:=MultiMeshInstance3D.new()
	node.name=label
	node.multimesh=batch
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return batch


func make(level:int)->void:
	name="FenderInspection"
	visible=false
	set_process(false)
	set_detail(level)
	var ceramic:=StandardMaterial3D.new()
	ceramic.vertex_color_use_as_albedo=true
	ceramic.roughness=.42
	cases=_bank("Saddles",2*CASES.size(),ceramic)
	glass.albedo_color=Color("574638")
	glass.emission_enabled=true
	glass.emission=WARM
	glass.emission_energy_multiplier=0.
	lenses=_bank("Diffusers",2,glass)
	for i in 2:
		for j in CASES.size():cases.set_instance_color(i*CASES.size()+j,CASES[j][2])
		var lamp:=SpotLight3D.new()
		lamp.name="InspectionPort" if i==0 else "InspectionStarboard"
		lamp.shadow_enabled=false
		lamp.light_color=WARM
		lamp.light_energy=0.
		lamp.light_indirect_energy=0.
		lamp.light_specular=.22
		lamp.spot_range=2.12
		lamp.spot_angle=58.
		lamp.spot_angle_attenuation=1.25
		lamp.spot_attenuation=.72
		spots.append(lamp)
		add_child(lamp)


func follow(i:int,knuckle:Transform3D)->void:
	if _last[i]==knuckle:return
	_last[i]=knuckle
	var mirror:=Vector3(-1. if i==0 else 1.,1.,1.)
	for j in CASES.size():
		var centre:Vector3=CASES[j][0]
		var size:Vector3=CASES[j][1]
		cases.set_instance_transform(i*CASES.size()+j,knuckle*Transform3D(Basis.from_scale(size),centre*mirror))
	var lens:=OPTIC*mirror
	lenses.set_instance_transform(i,knuckle*Transform3D(Basis.from_scale(Vector3(.086,.024,.108)),lens))
	# Local -Z straight down. At full bump the cone clears the pressure liner.
	spots[i].transform=knuckle*Transform3D(Basis(Vector3.RIGHT,-PI*.5),lens+Vector3.DOWN*.016)


func set_detail(level:int)->void:
	_quality=clampi(level,0,3)


func motion(mps:float)->void:
	_drive=smoothstep(.15,1.65,absf(mps))
	if _drive>0.:set_process(true)


func _process(delta:float)->void:
	var eye:=get_viewport().get_camera_3d()
	var distance:=global_position.distance_to(eye.global_position) if eye else INF
	_advance(delta,distance)


func _advance(delta:float,distance:float)->void:
	var end:=22.+4.*_quality
	var target:=_drive*(1.-smoothstep(end-9.,end,distance))*(.83+.055*_quality)
	if _weight==target:
		if _drive==0.:set_process(false)
		return
	_weight=move_toward(_weight,target,delta*2.6)
	visible=_weight>0.
	for lamp in spots:lamp.light_energy=.95*_weight
	glass.emission_energy_multiplier=2.5*_weight
	if not visible and _drive==0.:set_process(false)
