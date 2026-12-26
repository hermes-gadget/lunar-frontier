extends SceneTree
## Sloping ground. Sweep both sides of a common bearing, especially a
## transverse lead next to a rearward lead and a bearing crossing ±π.
const Lead := preload("res://scripts/structures/lead.gd")
const Region := preload("res://scripts/world/region.gd")
const Service := preload("res://scripts/session/utilities.gd")
const Bed := preload("res://scripts/structures/power_bed.gd")
var checks := 0
var errors := 0
var tightest := INF


class Terrace extends Region:
	func height(x: float, z: float) -> float:
		return .06*x + .033*z


func _initialize() -> void:
	call_deferred("_run")


func _gaps(wires: Dictionary, label: String) -> void:
	Bed.seat(wires)
	for m: int in wires:
		var a: Lead = wires[m]
		for n: int in wires:
			if m >= n: continue
			var b: Lead = wires[n]
			var p := a._seated
			var q := b._seated
			var gap := INF
			var place := Vector3.ZERO
			for i in p.size()-1:
				for j in q.size()-1:
					if p[i].distance_squared_to(q[j]) > 2.: continue
					var pair := Geometry3D.get_closest_points_between_segments(p[i],p[i+1],q[j],q[j+1])
					var d := pair[0].distance_to(pair[1]) - a.jacket_radius - b.jacket_radius
					if d < gap:
						gap = d
						place = pair[0]
			tightest = minf(gap, tightest)
			checks += 1
			if gap < -.0006:
				errors += 1
				if errors <= 6:
					push_error("%s cables %d and %d intersect %.2f mm at %v" % [label,m,n,-gap*1000.,place])
	for item: Lead in wires.values(): item.free()


func _point(soil: Region, angle: float, distance: float, height: float) -> Transform3D:
	var goal := Vector3.FORWARD.rotated(Vector3.UP,-deg_to_rad(angle)) * distance
	goal.y = soil.height(goal.x,goal.z) + height
	return Transform3D(Basis.looking_at(Vector3(-goal.x,0.,-goal.z)),goal)


func _study(angles: Array, tower := false) -> void:
	var soil := Terrace.new()
	var h := 6.291 if tower else 1.05
	var center := Transform3D(Basis.IDENTITY,Vector3(0.,h,0.))
	var wires := {}
	for i in angles.size():
		var remote := _point(soil,angles[i],18.+(i%2)*4.,h)
		var link := Lead.Connection.new(center,remote,tower)
		link.left = Vector2i(i,angles.size())
		link.edge_a = Vector3(-.78,2.22,2.0)
		var lead := Lead.new()
		root.add_child(lead)
		lead.install(link,soil,0,null)
		wires[i+1] = lead
	_gaps(wires,str(angles))


func _stack(count: int) -> void:
	var soil := Terrace.new()
	var wires := {}
	for i in count:
		var angle := 180.*i/count
		var start := _point(soil,angle,17.,1.05)
		var finish := _point(soil,angle+180.,17.,1.05)
		var lead := Lead.new()
		root.add_child(lead)
		lead.install(Lead.Connection.new(start,finish,false),soil,0,null)
		wires[i+1] = lead
	_gaps(wires,"%d-way crossing" % count)


func _reel() -> void:
	# Rotate a pitched and banked chassis under a stationary contact. Even a
	# point ahead of the bow must pay out beyond the six tyre envelopes.
	var soil := Terrace.new()
	var rover := Node3D.new()
	root.add_child(rover)
	var destination := _point(soil,27.,9.,1.05)
	var tight := INF
	var sharp := 0.
	for i in 72:
		var yaw := Basis(Vector3.UP, TAU*i/72.)
		rover.basis = Basis(Vector3.RIGHT,-.041) * Basis(Vector3.BACK,.076) * yaw
		rover.position = Vector3.UP * (.067 + .21*(i%2))
		var frame := rover.global_transform
		var source := Transform3D(Basis.looking_at(frame.basis.z,frame.basis.y),frame*Service.SOCKET)
		var lead := Lead.new()
		root.add_child(lead)
		lead.make(source,destination,soil,0,rover)
		var points := lead._seated
		var closest := INF
		var largest := 0.
		for j in range(1,points.size()-1):
			var p := rover.to_local(points[j])
			var side := maxf(absf(p.x)-2.04,absf(p.z)-2.52)
			closest = minf(closest,side)
			var angle := points[j-1].direction_to(points[j]).angle_to(points[j].direction_to(points[j+1]))
			largest = maxf(largest,angle)
		tight = minf(tight,closest)
		sharp = maxf(sharp,largest)
		checks += 1
		if closest < lead.jacket_radius or largest > deg_to_rad(65.):
			errors += 1
			if errors <= 6:
				push_error("Reel at %d° clearance %.3f m, worst bend %.2f°" % [i*5,closest,rad_to_deg(largest)])
		lead.free()
	rover.free()
	print("Reel. Closest %.1f mm to wheel envelope, largest joint %.1f°" % [tight*1000.,rad_to_deg(sharp)])


func _run() -> void:
	_study([-165.,-113.,-74.,-20.,17.,52.,117.,163.])
	_study([-24.,-17.,-10.,-3.,3.,10.,17.,24.])
	_study([-166.,-136.,120.,172.])
	_study([-160.,-142.,-115.,-90.,-62.])
	_study([-10.,.4,4.,15.],true)
	_study([-67.,-12.,61.,81.],true)
	_study([132.,147.,161.,175.])
	_study([-81.,85.,100.,162.])
	_study([-179.,-147.,-102.,-33.,12.,117.,145.,179.])
	for count in range(2,8): _stack(count)
	_reel()
	print("Cable fan. Checks ",checks,"  errors ",errors,"  minimum gap %.2f mm" % (1000.*tightest))
	quit(int(errors>0))
