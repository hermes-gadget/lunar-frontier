class_name SledTrack
extends Node3D
## Two instanced meshes per level replace a scene tree per two metres of track.
## The separate bogie always follows the measured 3D arc length, even on grades.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Way := preload("res://scripts/sim/guideway.gd")
const Region := preload("res://scripts/world/region.gd")
const Solid := preload("res://scripts/structures/solid.gd")
const TRACK := [preload("res://assets/industry/rail.glb"),preload("res://assets/industry/rail_far.glb")]
const Carrier := preload("res://scripts/structures/sled.gd")
const Line := preload("res://scripts/sim/production.gd")
var route: Dictionary
var carriers: Array[Carrier] = []
var _threshold := 65.
var groups: Array[MultiMeshInstance3D] = []
var bodies: StaticBody3D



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
	set_detail(quality)
	_add_carrier()


func _add_carrier() -> Carrier:
	var unit := Carrier.new()
	add_child(unit)
	unit.make(route,_threshold)
	unit.travel(0.)
	carriers.append(unit)
	return unit


func display(line: Dictionary, fraction: float, eye: Vector3) -> void:
	var cars: Array = line.cars
	var prev: float = route.length
	while carriers.size()<cars.size(): _add_carrier()
	for i in carriers.size():
		var unit := carriers[i]
		if i>=cars.size():
			unit.visible=i==0 and not line.get("deck_start",false)
			if unit.visible:
				unit.load_carrier("")
				unit.travel(0.)
				unit.observe(eye)
			continue
		var data: Dictionary=cars[i]
		unit.show()
		unit.load_carrier(data.item)
		var m: float = data.s
		if line.has("owner"):
			if line.running:
				m=clampf(m+fraction*Line.SLED_SPEED*(1. if data.to>0 else -1.),0.,route.length)
		elif line.running: m=minf(prev,m+fraction*Line.SLED_SPEED)
		unit.travel(m)
		unit.observe(eye)
		prev=m-Line.SLED_GAP


func set_detail(quality: int) -> void:
	_threshold = [21.,36.,58.,88.][clampi(quality,0,3)]
	for car in carriers: car._threshold=_threshold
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
