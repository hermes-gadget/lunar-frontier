extends SceneTree
## Compare actual tube vertices and flex tangents with the analytic terrain.
## Exercise a continuous profile, a short uphill reel and a full-length trunk.
const Region := preload("res://scripts/world/region.gd")
const Cable := preload("res://scripts/structures/lead.gd")
const Road := preload("res://scripts/routes/profile.gd")
const Traffic := preload("res://scripts/routes/traffic.gd")
const Bed := preload("res://scripts/structures/power_bed.gd")
const Roadside := preload("res://scripts/structures/roadside.gd")
var checks := 0
var errors := 0


class Rock extends Region:
	var rise := 0.
	var slab := 0.
	func height(x: float, z: float) -> float:
		return slab*smoothstep(0.,12.,x-785.) + rise*x + .035*z + .17*sin(.69*x) + .14*cos(.89*z) + 1.04*sin(.041*x+.1*z)


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, reason: String) -> void:
	checks += 1
	if condition: return
	errors += 1
	if errors < 8: push_error(reason)


func _port(soil: Region, point: Vector2, direction: Vector3, height: float) -> Transform3D:
	var p := Vector3(point.x, soil.height(point.x, point.y) + height, point.y)
	return Transform3D(Basis.looking_at(direction,Vector3.UP),p)


func _draw(soil: Region, a: Transform3D, b: Transform3D, detail: int, high := false, traffic = null) -> Cable:
	var c := Cable.new()
	root.add_child(c)
	c.make(a,b,soil,detail,null,traffic,high)
	_check(c.contact_a == a.origin and c.contact_b == b.origin,"Exact socket placement")
	_check(c.cable_length >= a.origin.distance_to(b.origin),"Arc length exceeds straight chord")
	return c


func _contact(c: Cable, soil: Region) -> void:
	var data := c.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var n := c.count + 1
	var lower := INF
	var upper := -INF
	var maximum_tilt := 0.
	var start := c.ground_start
	var finish := start + c.ground_run.size() - 1
	var near := c.sweep[0].direction_to(c.sweep[1])
	var far := c.sweep[-1].direction_to(c.sweep[-2])
	_check(near.dot(-c.socket_a.mouth.basis.z) > .94, "Near gland tangent")
	_check(far.dot(-c.socket_b.mouth.basis.z) > .94, "Far gland tangent")
	for i in c.sweep.size():
		var v := vertices[n*i] + c.position
		var center := v - normals[n*i]*c.jacket_radius
		_check(center.distance_to(c.sweep[i])<.0006,"Scanned centre follows sweep")
		_check(v.is_finite() and normals[n*i].is_normalized(),"Finite normal")
		if i>0 and i+1<c.sweep.size():
			var before := c.sweep[i-1].direction_to(c.sweep[i])
			var after := c.sweep[i].direction_to(c.sweep[i+1])
			maximum_tilt = maxf(maximum_tilt,before.angle_to(after))
			_check(before.dot(after) > .5, "No reversed span")
		if i<start or i>finish:continue
		var gap := INF
		for j in c.count:
			var p := vertices[n*i+j] + c.position
			gap = minf(gap,p.y-soil.height(p.x,p.z))
		lower = minf(lower,gap)
		upper = maxf(upper,gap)
		_check(gap > -.021 and gap < .004,"Natural contact on graded terrain")
	print("Length %.1f m. Gap %.2f to %.2f mm, largest joint %.1f deg." % [
		c.cable_length,lower*1000.,upper*1000.,rad_to_deg(maximum_tilt)])


func _slope() -> void:
	var field := Rock.new()
	for i in 4:
		var high := i%2==1
		var half := 682.5 if high else 71.75
		field.rise = (.032 if high else .273) * (1. if i<2 else -1.)
		var h := 6.291 if high else 1.05
		var p := _port(field,Vector2(800.-half,-442.),Vector3.RIGHT,h)
		var q := _port(field,Vector2(800.+half,-402.),Vector3.LEFT,h)
		var cable := _draw(field,p,q,i,high)
		_contact(cable,field)
		var plan := Cable.Connection.new(p,q,high)
		field.revision += 1
		_check(cable.fits(plan,field),"Unrelated construction leaves the route seated")
		field.slab = .13
		field.revision += 1
		_check(not cable.fits(plan,field),"New grade under an existing cable requires fresh relief")
		field.slab = 0.
		cable.free()


func _facing() -> void:
	var soil := Rock.new()
	for span: float in [.21,.53,.76,.93,1.06,1.25,1.53,1.86]:
		var p := _port(soil,Vector2.ZERO,Vector3.FORWARD,1.05)
		var q := _port(soil,Vector2(0.,-span),Vector3.BACK,1.05)
		var link := _draw(soil,p,q,1)
		var bed := Bed.seat({3:link})
		var suspended := span < 1.36
		_check(link.ground_run.is_empty() == suspended,"Compact jumper only on the short span")
		_check(bed.is_empty() == suspended,"Only ground runs contribute to crossing support")
		var points := link._seated
		for i in range(1,points.size()-1):
			var before := points[i-1].direction_to(points[i])
			var after := points[i].direction_to(points[i+1])
			_check(before.dot(after)>.5, "Close facing cabinets have no reversed bend")
			_check(points[i].z<0. and points[i].z> -span,"Sweep stays between its cabinets")
		for end: Cable.Fitting in [link.socket_a,link.socket_b]:
			var nose := end.plug.to_global(Vector3.FORWARD * Cable.Fitting.THROW)
			_check(nose.distance_to(end.mouth.origin)<.0001,"Recessed boot stays seated")
		link.free()


func _trench() -> void:
	var field := Rock.new()
	var ribbon := PackedVector2Array()
	for i in 150: ribbon.append(Vector2(403.,425.+i))
	var traffic := Traffic.new()
	traffic.rebuild({17:{"id":17,"road":Road.build(ribbon,field)}})
	var p := _port(field,Vector2(341.,497.),Vector3.RIGHT,1.05)
	var q := _port(field,Vector2(482.,506.),Vector3.LEFT,1.05)
	var c := _draw(field,p,q,1,false,traffic)
	_check(c.requires_trench(traffic) and c.buried.size()>9,"Real road trench under loaded lane")
	for i in c.buried:
		var actual := c.sweep[c.ground_start+i]
		var top := actual.y + c.jacket_radius
		_check(top < field.height(actual.x,actual.z)-.026,"Buried sleeve clears wheel path")
	traffic.rebuild({})
	_check(not c.requires_trench(traffic),"Lane released")
	c.free()


func _crossing() -> void:
	var field := Rock.new()
	var a := _draw(field,_port(field,Vector2(-23.,0.),Vector3.RIGHT,1.05),
		_port(field,Vector2(24.,0.),Vector3.LEFT,1.05),0)
	var b := _draw(field,_port(field,Vector2(0.,-22.),Vector3.BACK,1.05),
		_port(field,Vector2(0.,26.),Vector3.FORWARD,1.05),0)
	Bed.seat({29:b,17:a})
	var narrow := INF
	for i in a._seated.size()-1:
		if absf(a._seated[i].x)>1.:continue
		for j in b._seated.size()-1:
			if absf(b._seated[j].z)>1.:continue
			var pair := Geometry3D.get_closest_points_between_segments(
				a._seated[i],a._seated[i+1],b._seated[j],b._seated[j+1])
			narrow = minf(narrow,pair[0].distance_to(pair[1]))
	_check(narrow >= a.jacket_radius+b.jacket_radius,"No jacket intersection")
	_check(narrow < .135,"Clearance has a physical support")
	var same := b.mesh.get_instance_id()
	Bed.seat({17:a,29:b})
	_check(b.mesh.get_instance_id()==same,"Stable rebuild and dictionary order")
	Bed.seat({29:b})
	_check(b._seated == b.sweep,"Released run returns to the ground")
	print("Cable crossing centreline separation %.2f mm" % (narrow*1000.))
	a.free()
	b.free()


func _marks() -> void:
	var planner := Roadside.new()
	var bent := PackedVector3Array([Vector3(0,0,0),Vector3(0,0,6),Vector3(2,0,8),
		Vector3(28,0,8),Vector3(39,0,8.08),Vector3(61,0,8)])
	planner._ground_lead(bent)
	var spans: Array = planner._nearby[Vector2i.ZERO]
	_check(spans.size()==3,"Reserve both shoulders and simplify the straight")
	_check(spans[0].position.distance_to(Vector3(0,0,3))<.001,"First shoulder protected")


func _run() -> void:
	_slope()
	_facing()
	_trench()
	_crossing()
	_marks()
	print("Harness clearance. Checks ", checks, "  errors ", errors)
	quit(int(errors>0))
