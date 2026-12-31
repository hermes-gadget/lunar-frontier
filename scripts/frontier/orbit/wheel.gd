extends RefCounted
## Local co-rotating geometry. The host supplies the wheel attitude and
## handles player motion, axial doors, access and the actual population.
const Assembly := preload("res://scripts/frontier/orbit/structure_module.gd")
const Drawing := preload("res://scripts/frontier/orbit/wheel_life.gd")
const People := preload("res://scripts/frontier/orbit/wheel_people.gd")


static func make(quality: int, solid: bool = true) -> Node3D:
	var station := Assembly.new()
	station.configure("wheel",quality,solid)
	var drawing := Drawing.new()
	drawing.unit = station
	drawing.steelwork()
	drawing.fit()
	var people := People.new()
	people.place(station,quality)
	station.sample(0.,true)
	return station


static func deck_pose(i: int, z: float = 0., height: float = 0.) -> Transform3D:
	return Drawing.pose(i,z,height)


static func set_residents(node: Node3D, count: int) -> void:
	var people := node.get_node("Residents") as People
	people.population(count)


static func animate(node: Node3D, t: float, powered: bool) -> void:
	var station := node as Assembly
	if not station:return
	station.sample(t,powered)
	var people := station.get_node("Residents") as People
	people.sample(t,powered)


static func adapter(solid: bool = true) -> Node3D:
	# Place at the seam, Z+ pointing from the spine toward the rotating hub.
	var ring := Assembly.new()
	ring.configure("adapter",0,solid)
	var shop := Drawing.new()
	shop.unit = ring
	shop.gasket()
	ring.sample(0.,true)
	return ring
