class_name Guideway
extends RefCounted
## The centre line is the rail head, in metres. It is extended inside each
## station for loading. The same points drive supports, collision and traffic.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Crossing := preload("res://scripts/sim/crossing.gd")
const Region := preload("res://scripts/world/region.gd")
const MAX_LENGTH := 108.
const MIN_GAP := 1.6
const BED := 1.05
const LEAD := 1.35
const SPAN := 2.
const GRADE := .23
const MAX_TURN := .37


static func _fail(note: String, where: Vector3) -> Dictionary:
	return {"ok":false,"message":note,"at":where}


static func plan(a: Dictionary, b: Dictionary, region: Region, outlet := "B", inlet := "A") -> Dictionary:
	if not Catalog.CARDS[a.kind].get("rail",false) or not Catalog.CARDS[b.kind].get("rail",false):
		return _fail("Choose a machine with a rail socket.",b.position)
	if a.id==b.id or b.kind=="digger": return _fail("Choose a different intake.",b.position)
	var start := Catalog.port(a,outlet)
	var end := Catalog.port(b,inlet)
	var p := start
	var q := end
	p.y=0.
	q.y=0.
	var gap := p.distance_to(q)
	if gap<MIN_GAP: return _fail("Leave at least 1.6 m between sockets.",end)
	if b.kind=="overpass" and a.kind in ["junction","overpass"] and gap<Crossing.GAP:
		return _fail("Leave 2.25 m for the crossing intake.",end)
	if gap>MAX_LENGTH: return _fail("Too far. Add a depot along the route.",end)
	var output := Catalog.axis(a,outlet,false)
	var intake := Catalog.axis(b,inlet,true)
	var direct := p.direction_to(q)
	if output.dot(direct)<-.22 or intake.dot(direct)<-.22:
		return _fail("Face the orange output towards the blue intake.",end)
	var arm := minf(gap*.42,18.)
	var t0 := p+output*arm
	var t1 := q-intake*arm
	var path := PackedVector3Array([p])
	var measure := PackedFloat32Array([0.])
	var length := 0.
	var n := maxi(18,ceili(gap*2.))
	for i in range(1,n+1):
		var x := p.bezier_interpolate(t0,t1,q,float(i)/n)
		length += x.distance_to(path[-1])
		path.append(x)
		measure.append(length)
	if length>MAX_LENGTH: return _fail("Total rail length exceeds 108 m. Add a depot.",end)
	var count := maxi(1,roundi(length/SPAN))
	var pts := PackedVector3Array([start-output*(Crossing.LEAD if a.kind in ["junction","overpass"] else LEAD),start])
	var j := 1
	var prev := output
	for k in range(1,count+1):
		var m := length*k/count
		while j<measure.size()-1 and measure[j]<m: j+=1
		var here := path[j-1].lerp(path[j],inverse_lerp(measure[j-1],measure[j],m))
		# Soften metre-scale dips while keeping the socket elevations exact.
		var soil := region.height(here.x,here.z)
		var bed := lerpf(start.y,end.y,m/length)
		var ground_y := soil+BED
		here.y = lerpf(bed,ground_y,smoothstep(0.,3.5,minf(m,length-m)))
		if k==count: here=end
		var after := pts[-1].direction_to(here)
		var heading := Vector3(after.x,0.,after.z).normalized()
		if prev.angle_to(heading)>MAX_TURN or (k==count and heading.angle_to(intake)>MAX_TURN):
			return _fail("Bend too tight. Align the machines or separate them.",here)
		if absf(after.y)>GRADE:
			return _fail("Track grade exceeds the sled limit.",here)
		var middle := pts[-1].lerp(here,.5)
		var column := middle.y-region.height(middle.x,middle.z)
		if column<.55 or column>1.81: return _fail("Track needs flatter ground.",middle)
		pts.append(here)
		prev=heading
	pts.append(end+intake*(Crossing.LEAD if b.kind in ["junction","overpass"] else LEAD))
	var result := from_points(pts)
	if a.kind=="overpass":
		result.crossing_a=Transform3D(Basis(Vector3.UP,a.yaw),a.position)
	if b.kind=="overpass":
		result.crossing_b=Transform3D(Basis(Vector3.UP,b.yaw),b.position)
	return result


static func from_points(pts: PackedVector3Array) -> Dictionary:
	var metres := PackedFloat32Array([0.])
	var length := 0.
	for i in range(1,pts.size()):
		length += pts[i-1].distance_to(pts[i])
		metres.append(length)
	return {"ok":true,"points":pts,"metres":metres,"length":length,"message":"Rail ready"}


static func sample(rail: Dictionary, position: float) -> Transform3D:
	var pts: PackedVector3Array = rail.points
	var metres: PackedFloat32Array = rail.metres
	var m := clampf(position,0.,rail.length)
	var j := clampi(metres.bsearch(m),1,metres.size()-1)
	var t := clampf(inverse_lerp(metres[j-1],metres[j],m),0.,1.)
	var head := pts[j-1].direction_to(pts[j])
	var a := head
	var b := head
	if j>=2: a=(head+pts[j-2].direction_to(pts[j-1])).normalized()
	if j+1<pts.size(): b=(head+pts[j].direction_to(pts[j+1])).normalized()
	var rot := Basis.looking_at(a.slerp(b,t),Vector3.UP)
	var frame := Transform3D(rot,pts[j-1].lerp(pts[j],t)-rot.y*BED)
	# Fit the actual two-axle chord as the leading roller enters the rack.
	# Blend back to the adjacent guideway once the rear roller is clear.
	var apron := Crossing.AXLE + Crossing.LEAD
	if m < apron and rail.has("crossing_a"):
		var contact: Transform3D = rail.crossing_a * Crossing.pose(Crossing.EXIT + m)
		return contact.interpolate_with(frame, smoothstep(Crossing.LEAD, apron, m))
	var left: float = rail.length - m
	if left < apron and rail.has("crossing_b"):
		var contact: Transform3D = rail.crossing_b * Crossing.pose(Crossing.LEAD - left)
		return contact.interpolate_with(frame, smoothstep(Crossing.LEAD, apron, left))
	return frame
