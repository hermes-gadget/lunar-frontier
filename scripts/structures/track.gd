class_name SledTrack
extends Node3D
## Two instanced meshes per level replace a scene tree per two metres of track.
## The separate bogie always follows the measured 3D arc length, even on grades.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Way := preload("res://scripts/sim/guideway.gd")
const Region := preload("res://scripts/world/region.gd")
const Solid := preload("res://scripts/structures/solid.gd")
const TRACK := [preload("res://assets/industry/rail.glb"),preload("res://assets/industry/rail_far.glb")]
const SLED := [preload("res://assets/industry/sled.glb"),preload("res://assets/industry/sled_far.glb")]
var route: Dictionary
var bogie := Node3D.new()
var car: Array[Node3D] = []
var boxes: Array[Node3D] = []
var wheels: Array[Node3D] = []
var groups: Array[MultiMeshInstance3D] = []
var bodies: StaticBody3D
var payload := ""
var _crate_cache := {}
var _distant := false
var _threshold := 65.


func make(plan: Dictionary, field: Region, quality: int, physical := true) -> void:
	name="Transfer track"
	route=plan
	var p: PackedVector3Array = plan.points
	var spans: Array[Transform3D] = []
	var legs: Array[Transform3D] = []
	if physical: bodies=Solid.fixed(self,"Track")
	for i in range(1,p.size()-2):
		var f := p[i].direction_to(p[i+1])
		var d := p[i].distance_to(p[i+1])
		var center := p[i].lerp(p[i+1],.5)
		var axle := Basis.looking_at(f,Vector3.UP)
		var mount := center-axle.y*Way.BED
		var flat := Vector3(f.x,0.,f.z).normalized()
		var bearing := Basis.looking_at(flat,Vector3.UP)
		var crown := center-axle.y*.304
		var drop := crown.y-field.height(crown.x,crown.z)
		var turn := maxf(p[i-1].direction_to(p[i]).angle_to(f),p[i+1].direction_to(p[i+2]).angle_to(f))
		var length_factor := (d+.015+minf(.16,.5*turn))/2.
		spans.append(Transform3D(axle.scaled_local(Vector3(1.,1.,length_factor)),mount))
		legs.append(Transform3D(bearing.scaled_local(Vector3(1.,maxf(.24,drop/.746),1.)),crown))
		if physical:
			var block := Solid.box(bodies,center-axle.y*.545,Vector3(1.06,1.105,d+.012))
			block.basis=axle
	for lod in 2:
		var sample: Node3D = TRACK[lod].instantiate()
		_instances(sample,"RailSpan",spans)
		_instances(sample,"RailSupport",legs)
		sample.free()
	add_child(bogie)
	bogie.name="Carrier"
	for lod in 2:
		var model: Node3D = SLED[lod].instantiate()
		bogie.add_child(model)
		car.append(model)
		if lod==0:
			for id in ["SledFrontRoller","SledRearRoller"]:
				wheels.append(model.find_child(id,true,false))
		model.visible = lod==0
	set_detail(quality)
	travel(0.)


func set_detail(quality: int) -> void:
	_threshold = [21.,36.,58.,88.][clampi(quality,0,3)]
	for i in groups.size():
		var g := groups[i]
		var cutoff: float = _threshold + route.length*.38
		if i<2:
			g.visibility_range_end = cutoff
			g.visibility_range_end_margin = 2.
		else:
			g.visibility_range_begin = cutoff
			g.visibility_range_begin_margin = 2.
			g.visibility_range_end = 490.+_threshold*6.


func _instances(sample: Node3D, id: String, group: Array[Transform3D]) -> void:
	var model: MeshInstance3D = sample.find_child(id,true,false)
	var set := MultiMesh.new()
	set.transform_format=MultiMesh.TRANSFORM_3D
	set.mesh=model.mesh
	set.instance_count=group.size()
	for i in group.size(): set.set_instance_transform(i,group[i])
	var series := MultiMeshInstance3D.new()
	series.multimesh=set
	series.name=id+str(groups.size())
	add_child(series)
	groups.append(series)


func load_carrier(cargo: String) -> void:
	if cargo==payload: return
	for box in boxes: box.hide()
	payload=cargo
	boxes=[]
	if cargo.is_empty(): return
	if not _crate_cache.has(cargo):
		var samples: Array[Node3D] = []
		for lod in 2:
			var src := load(Catalog.crate(cargo,lod>0)) as PackedScene
			var item: Node3D = src.instantiate()
			car[lod].add_child(item)
			item.position=Vector3(0.,1.35,0.)
			samples.append(item)
		_crate_cache[cargo]=samples
	boxes=_crate_cache[cargo]
	for box in boxes: box.show()


func travel(metres: float) -> void:
	bogie.transform=Way.sample(route,metres)
	if not _distant:
		var phase := fmod(-metres/.095,TAU)
		for pair in wheels: pair.rotation.x=phase


func observe(eye: Vector3) -> void:
	var distance := eye.distance_to(bogie.global_position)
	var far := distance>_threshold+(-2. if _distant else 2.)
	if far!=_distant:
		_distant=far
		car[0].visible=not far
		car[1].visible=far
