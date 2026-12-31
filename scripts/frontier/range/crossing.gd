extends RefCounted
## The public bore is a normal persistent terrain cut. Its four contiguous
## sections follow the same datum on each side of a tile boundary. The
## cutting train carries the spoil off-site. It cannot be mined again.
const Bed:=preload("res://scripts/frontier/geo/bedrock.gd")
const WEST:=Vector3(6974.,140.27,6719.)
const EAST:=Vector3(7442.,134.86,6844.)
const DIAMETER:=13.
const LIFT:=8.
const COUNT:=4

static func sections()->Array:
	var delta:Vector3=EAST-WEST
	var run:=delta.slide(Vector3.UP).length()
	var pieces:=[]
	for j in COUNT:
		pieces.append({"pos":WEST.lerp(EAST,(j+.5)/COUNT),"size":Vector3(DIAMETER,LIFT,run/COUNT+.36),
			"mode":"tunnel","yaw":atan2(-delta.x,-delta.z),"slope":delta.y/run})
	return pieces

static func _overlap(edge:Dictionary,bounds:AABB)->bool:
	var track:PackedVector3Array=edge.get("path",PackedVector3Array())
	for i in range(1,track.size()):
		if bounds.intersects_segment(track[i-1],track[i])!=null:return true
	return false

static func issue(w)->String:
	for op in sections():
		var b:AABB=Bed.prepare(op).bounds.grow(2.)
		for item in w.works.sites.values():
			if b.intersects(w.works.box(item)):return "Move %s %03d clear of the crossing"%[w.works.site_name(item.id),item.id]
		for item in w.net.links.values():
			if _overlap(item,b):return "Reroute link %03d clear of the crossing"%item.id
		for route in w.freight.transit.lines.values():
			if _overlap(route,b):return "Move line %03d clear of the crossing"%route.id
		for kit in w.expeditions.kit.values():
			if b.has_point(kit.p):return "Pack the field equipment in the crossing"
		for box in w.caches.values():
			if b.has_point(box.pos):return "Collect the case in the crossing"
		for actor in [w.actor,w.freight.rover,w.freight.carrier]:
			if actor and b.grow(6.).has_point(actor.position):return "Move vehicles and people away from the crossing"
	return ""

static func valid(edits:Array)->bool:
	var need:=sections()
	for op in edits:
		if not op is Dictionary or op.get("mode")!="tunnel":continue
		for expected in need.duplicate():
			if is_same(op.get("pos"),expected.pos) and is_same(op.get("size"),expected.size) and is_same(op.get("yaw"),expected.yaw) and is_same(op.get("slope"),expected.slope):
				need.erase(expected)
				break
	return need.is_empty()

static func open(geo)->void:
	# No await or mutable transaction between the final obstruction check,
	# payment and all four placements. No generated cargo or terrain fill.
	var touched:Dictionary[Vector2i,bool]={}
	for op in sections():
		var brush:=Bed.prepare(op)
		geo.bed.add(brush)
		for cell in Bed.tiles(brush.bounds):touched[cell]=true
	geo.survey.settle()
	var tiles:Array[Vector2i]=[]
	tiles.assign(touched.keys())
	if geo._surface:geo._surface.changed(tiles)
	if geo._geology:geo._geology.invalidate(tiles)
