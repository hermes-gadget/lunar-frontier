class_name FoundationSurvey
extends RefCounted
## Placement, conveyors and route validation share the same oriented footprint
## calculation. A plan carries its exact datum from ghost to construction.
const Region := preload("res://scripts/world/region.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const Clearance := preload("res://scripts/routes/clearance.gd")
const Crossing := preload("res://scripts/sim/crossing.gd")
const TRACK_WIDTH := .77
const RESERVES := [
	{"position":Vector3(0,0,0),"size":Vector2(13.7,13.6),"yaw":0.,"id":-1,"reason":"Shearwater landing gear"},
	{"position":Vector3(0,0,-10.2),"size":Vector2(4.,8.4),"yaw":0.,"id":-2,"reason":"Shearwater ramp"},
	{"position":Vector3(6.9,0,0),"size":Vector2(5.6,4.),"yaw":0.,"id":-3,"reason":"Crane clearance"}
]
var field: Region
var survey := Clearance.new()
var _immutable: Array = []


func setup(region: Region, geology) -> void:
	field=region
	survey.setup(geology)
	_immutable=RESERVES.duplicate()
	_immutable.append_array(preload("res://scripts/sim/polar_archive.gd").reserves())


static func xz(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)


static func collision_area(unit: Dictionary) -> Dictionary:
	var kind: String = unit.kind
	return {"position":Catalog.footprint_center(kind,unit.position,unit.yaw),
		"yaw":unit.yaw,"size":Catalog.CARDS[kind].size,"id":unit.id,"reason":Catalog.CARDS[kind].name}


static func bed(unit: Dictionary) -> Dictionary:
	var data := collision_area(unit)
	data.center=data.position
	return data


static func beds(units: Dictionary) -> Array:
	var active := []
	for unit in units.values(): active.append(bed(unit))
	return active


static func inside(point: Vector3, unit: Dictionary, margin := 0.) -> bool:
	var v := xz(point-unit.position).rotated(unit.yaw).abs()
	var half: Vector2 = unit.size*.5
	return v.x<half.x+margin and v.y<half.y+margin


static func track_obstacles(track: Dictionary, id: int, label := "Sled conveyor") -> Array:
	var p: PackedVector3Array = track.points
	var list := []
	for i in range(1,p.size()-2):
		var delta := p[i+1]-p[i]
		list.append({"id":-10000-id,"position":p[i].lerp(p[i+1],.5),
			"size":Vector2(1.36,delta.length()+.05),"yaw":atan2(delta.x,delta.z),"reason":"Sled track","label":label})
	return list


func obstacles(units: Dictionary, links: Dictionary) -> Array:
	var list := _immutable.duplicate()
	for u: Dictionary in units.values():
		list.append(collision_area(u))
	for r: Dictionary in links.values():
		var label:="Sled conveyor"
		if units.has(r.get("a",0)) and units.has(r.get("b",0)):
			label="Conveyor %02d from %s / %02d to %s / %02d"%[r.id,
				Catalog.CARDS[units[r.a].kind].code,r.a,Catalog.CARDS[units[r.b].kind].code,r.b]
		list.append_array(track_obstacles(r.path,r.id,label))
	return list


func blocker(center: Vector3, yaw: float, size: Vector2, others: Array, clearance := .14) -> String:
	var mid := xz(center)
	var half := size*.5+Vector2.ONE*clearance
	var direction := Vector2(sin(yaw),cos(yaw))
	if survey.rock_at(mid,direction,half): return "Boulder"
	for candidate: Dictionary in others:
		var other := xz(candidate.position)
		var outer: Vector2 = candidate.size*.5
		if other.distance_squared_to(mid)>pow(outer.length()+half.length(),2.): continue
		var shape := Clearance.Box.new()
		shape.center=other
		shape.half=outer
		shape.right=Vector2(cos(candidate.yaw),-sin(candidate.yaw))
		shape.back=Vector2(-shape.right.y,shape.right.x)
		if shape.overlaps(mid,direction,half.x,half.y): return candidate.reason
	return ""


func veins(point: Vector3) -> String:
	for mineral: String in Catalog.SEAMS:
		var site := field.site(Catalog.SEAMS[mineral])
		if xz(point-site).length()<=Catalog.SEAM_RADIUS: return mineral
	return ""


func _relief(mid: Vector3, size: Vector2, yaw: float) -> Vector2:
	var half := size*.5
	var low := INF
	var high := -INF
	var nx := ceili(size.x*.6)
	var nz := ceili(size.y*.6)
	for i in nx+1:
		for j in nz+1:
			var p := xz(mid)+(size*Vector2(float(i)/nx,float(j)/nz)-half).rotated(-yaw)
			var alt := field.height(p.x,p.y)
			low=minf(low,alt)
			high=maxf(high,alt)
	return Vector2(low,high)


func plan(kind: String, position: Vector3, yaw: float, other: Array, locked_y := false) -> Dictionary:
	var size: Vector2 = Catalog.CARDS[kind].size
	var mid := Catalog.footprint_center(kind,position,yaw)
	var info := {"kind":kind,"position":position,"yaw":yaw,"mineral":"","center":mid,
		"size":size,"ok":false,"message":"","grade":0.}
	if maxf(absf(mid.x),absf(mid.z))+size.length()*.5>field.SAFE_LIMIT-2.:
		info.message="Outside the survey boundary."
		return info
	var heights := _relief(mid,size,yaw)
	var rise := heights.y-heights.x
	info.grade=rise
	var y := position.y if locked_y else snappedf((heights.y+heights.x)*.5,.01)
	var limit := minf(.86,minf(size.x,size.y)*.152)
	if kind=="hearth": limit=1.16
	if kind=="overpass":
		# The long rack can accept a moderate cut at either end. Keep the
		# road close to its surveyed grade so the entry lips stay gentle.
		limit=1.16
		var lane:=_relief(mid,Vector2(2.*Crossing.ROAD,size.y),yaw)
		if not locked_y:y=snappedf((lane.x+lane.y)*.5,.01)
		if maxf(absf(lane.x-y),absf(lane.y-y))>.32:
			info.message="Find a flatter road under the raised span."
			return info
	info.position.y=y
	info.center.y=y
	var obstacle := blocker(info.center,yaw,size,other)
	if not obstacle.is_empty():
		info.message=obstacle+" in the way."
		return info
	if rise>limit or maxf(absf(heights.x-y),absf(heights.y-y))>limit*.78:
		info.message="Ground varies by %.1f m. Find a level site." % maxf(rise,absf(heights.x-y))
		return info
	if kind=="digger":
		info.mineral=veins(info.position)
		if info.mineral.is_empty():
			info.message="No seam here. Check the survey map for mineral sites."
			return info
	info.ok=true
	info.message="Clear ground" if rise<.08 else "Automatic levelling   /   %.2f m" % (rise*.5)
	return info


func track_clear(path: Dictionary, other: Array) -> Dictionary:
	for part: Dictionary in track_obstacles(path,-1):
		var block := blocker(part.position,part.yaw,part.size,other,.04)
		if block.is_empty(): continue
		return {"ok":false,"message":block+" blocks the route.","at":part.position}
	return path
