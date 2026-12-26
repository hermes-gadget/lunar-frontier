class_name SledCarrier
extends Node3D
## Bodies travel the same positional curve as the simulation. The load
## originates at the top of the cradle, 30 cm above rail height.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Way := preload("res://scripts/sim/guideway.gd")
var route: Dictionary
const SLED := [preload("res://assets/industry/sled.glb"),preload("res://assets/industry/sled_far.glb")]
var car: Array[Node3D] = []
var boxes: Array[Node3D] = []
var wheels: Array[Node3D] = []
var payload := ""
var _crate_cache := {}
var _distant := false
var _threshold := 65.


func make(plan: Dictionary, threshold: float) -> void:
	route = plan
	_threshold = threshold
	for lod in 2:
		var model: Node3D = SLED[lod].instantiate()
		add_child(model)
		car.append(model)
		if lod==0:
			for id in ["SledFrontRoller","SledRearRoller"]:
				wheels.append(model.find_child(id,true,false))
		model.visible = lod==0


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
	transform=Way.sample(route,metres)
	if not _distant:
		var phase := fmod(-metres/.095,TAU)
		for pair in wheels: pair.rotation.x=phase


func observe(eye: Vector3) -> void:
	var distance := eye.distance_to(global_position)
	var far := distance>_threshold+(-2. if _distant else 2.)
	if far!=_distant:
		_distant=far
		car[0].visible=not far
		car[1].visible=far
