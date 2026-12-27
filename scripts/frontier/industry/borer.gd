extends Node3D
## G12. The two vertical flights rotate in opposite hands and the moving
## pressure block follows the batch. Its pose is reconstructible after reload.
const Plant=preload("res://scripts/structures/plant.gd")
const Solid=preload("res://scripts/structures/solid.gd")
const Detail=preload("res://scripts/frontier/industry/detail.gd")
const HIGH:="res://assets/borer/borer.glb"
const LOW:="res://assets/borer/borer_low.glb"
const FAR:="res://assets/borer/borer_far.glb"
static var _kits:={}
static var _base:PackedScene
static var _finish:=ShaderMaterial.new()
var _lights:Array[OmniLight3D]=[]
var _pilot:=StandardMaterial3D.new()
var _state:=""


static func _drawing(path:String)->Dictionary:
	if path in _kits:return _kits[path]
	var source:PackedScene=load(path)
	var drawing:=source.instantiate()
	var meshes:={}
	for part:MeshInstance3D in drawing.find_children("*","MeshInstance3D",true,false):
		meshes[part.name]=part.mesh
		if path!=HIGH:continue
		# Use existing stock maps in metric UV space. The Low and distance
		# drawings carry all of their pigment and local shading per vertex.
		for i in part.mesh.get_surface_count():
			var mat:=part.mesh.surface_get_material(i) as StandardMaterial3D
			if mat.normal_enabled or mat.resource_name not in ["GallerySteel","GalleryCeramic"]:continue
			var kind:="CutMetal" if mat.resource_name=="GallerySteel" else "Machine"
			var stock:="res://assets/industry/digger_LFI_"+kind
			mat.normal_enabled=true
			mat.normal_texture=load(stock+"_N.png")
			mat.normal_scale=.62
			mat.roughness_texture=load(stock+"_ORM.png")
			mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			mat.roughness=.99
	drawing.free()
	_kits[path]=meshes
	return meshes


func _light(at:Vector3,tint:Color,strength:float)->void:
	var task:=OmniLight3D.new()
	task.position=at
	task.light_color=tint
	task.light_energy=strength
	task.light_specular=.54
	task.omni_range=4.1
	task.omni_attenuation=1.23
	task.distance_fade_enabled=true
	task.distance_fade_begin=19.
	task.distance_fade_length=8.
	task.shadow_enabled=false
	add_child(task)
	_lights.append(task)


func build(size:Vector3,preview:bool,quality:int)->void:
	name="Gallery borer"
	# This inexpensive drawing also holds the installation and joint datums.
	if not _base:_base=load(LOW)
	var drawing:=_base.instantiate()
	for part in drawing.get_children():
		part.owner=null
		drawing.remove_child(part)
		add_child(part)
	drawing.free()
	$Pilot.material_override=_pilot
	_pilot.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	if not _finish.shader:_finish.shader=Detail.Finish
	if not preview:
		for key in _drawing(FAR):
			var part:=get_node(NodePath(key)) as MeshInstance3D
			var shell:=MeshInstance3D.new()
			shell.name="DistanceShell"
			shell.mesh=_kits[FAR][key]
			shell.material_override=_finish
			part.add_child(shell)
			Detail.pair(self,[part],shell)
		# Retain the M01 contact shapes for already-built rigs, including
		# the forward guard. The industrial view attaches the piece tags.
		var body:=Solid.fixed(self,"Field installation")
		Solid.box(body,Vector3(0,.56,0),Vector3(size.x-.11,1.12,size.z-.16))
		Solid.box(body,Vector3(0,(size.y+1.)*.5,.02),Vector3(size.x-.46,size.y-1.,size.z-.30))
		Solid.column(body,Vector3(.1,1.,-1.99),.52,2.)
		for s:float in [-1.,1.]:
			_light(Vector3(s*1.17,2.82,s*2.56),Color("ffe8c6"),1.34)
			_light(Vector3(-s*.964,2.12,s*2.508),Color("c5e9ff"),.86)
	set_quality(quality)
	sample(0.,20.,"off")


func set_quality(level:int)->void:
	var hero:=level>=2
	var meshes:=_drawing(HIGH if hero else LOW)
	for key in meshes:
		var part:=get_node(NodePath(key)) as MeshInstance3D
		part.mesh=meshes[key]
		if key not in [&"Work",&"Pilot"]:part.material_override=null if hero else _finish
	for pair in get_meta(Detail.PARTS,[]):
		var fine:MeshInstance3D=pair[0][0]
		var coarse:MeshInstance3D=pair[1]
		var box:=fine.mesh.get_aabb().merge(coarse.mesh.get_aabb()).grow(.045)
		fine.custom_aabb=box
		coarse.custom_aabb=box
	var extent:float=Detail.RANGE[clampi(level,0,3)]
	$GaugeA.visibility_range_end=extent
	$GaugeB.visibility_range_end=extent


func sample(phase:float,heat:float,lamp:String)->void:
	# Eight turns per batch. Integer turns meet at the discharge boundary
	# and a power interruption freezes the tool at the exact working angle.
	var angle:=fmod(phase*TAU*8.,TAU)
	$RotorA.rotation.y=-angle
	$RotorB.rotation.y=angle
	$Headstock.position.y=-.264*smoothstep(.01,.79,phase)*(1.-smoothstep(.82,.994,phase))
	$Hatch.position.x=-1.21*smoothstep(.79,.87,phase)*(1.-smoothstep(.92,1.,phase))
	var needle:=lerpf(2.17,-2.17,clampf((heat-20.)*.01,0.,1.))
	$GaugeA.rotation.z=needle
	$GaugeB.rotation.z=-needle
	if _state==lamp:return
	_state=lamp
	_pilot.albedo_color=Plant.LAMPS[lamp]
	_pilot.emission_enabled=lamp!="off"
	_pilot.emission=Plant.LAMPS[lamp]
	_pilot.emission_energy_multiplier=1.84
	$Work.visible=lamp=="live"
	for light in _lights:light.visible=$Work.visible
