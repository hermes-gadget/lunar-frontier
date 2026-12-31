extends RefCounted
## Orbital art is view-owned. Inventory, doors and pressure live in the station.
const Assembly := preload("res://scripts/frontier/orbit/structure_module.gd")
const Cabins := preload("res://scripts/frontier/orbit/structure_rooms.gd")
const Yard := preload("res://scripts/frontier/orbit/structure_yard.gd")


static func make(kind: String, quality: int, solid: bool = true) -> Node3D:
	if kind=="farm":return preload("res://scripts/frontier/orbit/trade_farm.gd").make(quality,solid)
	var module := Assembly.new()
	module.configure(kind,quality,solid)
	if kind in ["wing","radiator","workshop","rack","gantry"]:
		var yard := Yard.new()
		yard.unit = module
		yard.build()
	else:
		var cabin := Cabins.new()
		cabin.unit = module
		if kind == "core":cabin.core()
		else:cabin.room()
	module.sample(0.,true)
	return module


static func animate(node: Node3D, kind: String, t: float, powered: bool) -> void:
	var module := node as Assembly
	if module and module.kind == kind:module.sample(t,powered)
