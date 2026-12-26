extends "res://tests/visual/flight.gd"
## Real grid, real T12 and S13 sockets, fixed landing profile.
const Yard := preload("res://scripts/sim/yard.gd")
const Camp := preload("res://scripts/structures/field_works.gd")
const Lead := preload("res://scripts/structures/lead.gd")
const Region := preload("res://scripts/world/region.gd")
const Rover := preload("res://scripts/vehicles/kestrel.gd")
const Service := preload("res://scripts/session/utilities.gd")
const Marks := preload("res://scripts/structures/roadside.gd")
var yard := Yard.new()
var works := Camp.new()
var field := Region.new()
var origin := Vector3.ZERO
var checks := 0
var errors := 0
var source := 0
var a := 0
var b := 0
var c := 0
var store := 0
var second_store := 0
var trunk := 0
var second := 0
var local := 0
var overpass := 0
var crossing := 0
var isolated := 0
var car: Rover
var reel: Lead


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors < 15: push_error(note)


func _place(kind: String, x: float, z: float, yaw := 0.) -> int:
	var id := yard.construct(kind, origin + Vector3(x, 0., z), yaw)
	_check(id > 0, "Could not place " + kind + " " + yard.last_error)
	return id


func _link(i: int, j: int) -> int:
	var id := yard.wire(i, j)
	_check(id > 0, "Could not connect %d to %d " % [i,j] + yard.last_error)
	return id


func _build(level := 0) -> void:
	_check(field.read(),"Load region")
	yard.setup(field, null, true, true)
	origin = field.site("Departure Terrace")
	source = _place("fission", 0.,0.)
	a = _place("pylon",-12.,-4.)
	b = _place("pylon",-25.,-12.)
	c = _place("pylon",-31.,5.)
	var light := _place("mast",-32.,-12.)
	store = _place("battery",-26.,-5.)
	second_store = _place("battery",-27.,11.)
	overpass = _place("overpass",15.,-24.)
	var cold := _place("battery",-3.,-14.)
	var probe := _place("mast",7.,-14.)
	if errors: return
	_link(source,a)
	trunk = _link(a,b)
	second = _link(c,a)
	local = _link(b,store)
	_link(b,light)
	_link(b,second_store)
	crossing = _link(a,overpass)
	isolated = _link(cold,probe)
	for u: Dictionary in yard.units.values(): u.deploy = 0.
	yard.units[store].energy = 1.
	yard.rebuild()
	root.add_child(works)
	works.setup(yard, level)
	works.update(0.,origin,origin)
	print("Mounted at ",origin," with ",works.wires.size()," harnesses")


func _switch(id: int, mode: int, label: String) -> void:
	var lead: Lead = works.wires[id]
	_check(lead.circuit == mode, label + " lead " + str(id) + " reported " + str(lead.circuit))
	_check(lead.coat.get_shader_parameter("circuit") == mode,label + " material")
	for end: Lead.Fitting in [lead.socket_a,lead.socket_b]:
		_check(end.material_override == lead.coat and end.plug.material_override == lead.coat,
			label + " matching hardware and cable state")


func _hardware() -> void:
	var plan := Lead.layout(yard.leads,yard.units,works.rigs)
	var tower: Lead = works.wires[trunk]
	var rack: Lead = works.wires[crossing]
	var outer: Vector3 = works.rigs[a].socket("FeederLeft")
	_check(tower.contact_a.distance_to(outer)<.0005,"Original T12 left insulator")
	_check(tower.contact_b.distance_to(works.rigs[b].socket("FeederRight"))<.0005,"Original T12 right insulator")
	_check(rack.contact_a.distance_to(works.rigs[a].socket("PowerPort"))<.0005,"T12 local cabinet")
	_check(rack.contact_b.distance_to(works.rigs[overpass].socket("PowerPort"))<.0005,"Actual intake mount")
	_check(rack.contact_b.distance_to(Yard.Catalog.power_point(yard.units[overpass]))<.001,"S13 survey datum")
	var other: Lead = works.wires[second]
	var spacing := tower.socket_a.axis.origin.distance_to(other.socket_b.axis.origin)
	_check(absf(spacing-Lead.Fitting.PITCH*Lead.Fitting.HV_SCALE)<.0005,"One transmission saddle, two bearings")
	var blade: Mesh = tower.socket_a.plug.mesh
	var uv2: PackedVector2Array = blade.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var channels := {}
	for p: Vector2 in uv2: channels[floori(p.y*8.)]=true
	_check(channels.has_all([0,1,2,3]),"Imported bridge, blade and both terminals")
	var offsets := {}
	for key: int in works.wires:
		var line: Lead = works.wires[key]
		_check(line.fits(plan[key],field),"Stable fixture position")
		for end: Lead.Fitting in [line.socket_a,line.socket_b]:
			var tip := end.axis.origin - end.mouth.basis.z * Lead.Fitting.THROW * end.size
			_check(end.mouth.origin.distance_to(tip)<.0005,"Correct authored throw")
			_check(not offsets.has(end.axis.origin),"No coincident shared bearings")
			offsets[end.axis.origin]=true
			_check(end.mesh.get_surface_count()==1 and end.plug.mesh.get_surface_count()==1,"Combined materials")
	var before := tower._seated
	works.resolution(3)
	_check(tower.count==16 and tower._seated==before,"Higher quality refines radial detail only")
	works.resolution(0)
	_check(tower.count==8 and tower._seated==before,"Low retains the certified sweep")


func _states() -> void:
	var original: Lead = works.wires[trunk]
	var old_id := original.get_instance_id()
	_switch(trunk,Lead.LIVE,"Supply")
	_switch(local,Lead.LIVE,"Local pickup")
	_switch(second,Lead.LIVE,"Companion circuit")
	_switch(crossing,Lead.LIVE,"S13 under load")
	_switch(isolated,Lead.COLD,"Disconnected bus")
	yard.toggle(trunk)
	_switch(trunk,Lead.OPEN,"Manual breaker open")
	_switch(local,Lead.LIVE,"Reserve carries isolated equipment")
	yard.toggle(store)
	yard.toggle(second_store)
	_switch(local,Lead.COLD,"No supply on isolated side")
	_switch(second,Lead.LIVE,"Neighbour still energised")
	yard.toggle(trunk)
	_switch(trunk,Lead.LIVE,"Manual breaker reclosed")
	yard.toggle(a)
	_switch(trunk,Lead.OPEN,"T12 isolator open")
	_switch(second,Lead.OPEN,"T12 second feeder isolated")
	_switch(crossing,Lead.LIVE,"T12 field contacts still connected")
	_switch(local,Lead.COLD,"Remote unserved contact")
	_check(yard.leads[trunk].closed,"Manual closure unaffected")
	yard.toggle(a)
	_switch(second,Lead.LIVE,"Supply restored")
	_check(works.wires[trunk].get_instance_id() == old_id, "Only indicator state changes")


func _pickup() -> Transform3D:
	var frame := car.global_transform
	return Transform3D(Basis.looking_at(frame.basis.z,frame.basis.y),frame*Service.SOCKET)


func _mount_reel(side: float) -> void:
	var target: Vector3 = works.wires[local].contact_a
	car = Rover.new()
	car.make(works.quality)
	car.freeze = true
	root.add_child(car)
	var p := target + Vector3(side*4., 0., -7.75)
	p.y = field.height(p.x,p.z) + .093
	car.global_transform = Transform3D(Basis(Vector3.UP, -.32*side), p)
	yard.grid.service.attach(b, Service.Converter.SINK)
	yard._balance(0.)
	var source := _pickup()
	var partner := Lead.terminal(works.rigs[b], "pylon", source.origin)
	reel = Lead.new()
	works.add_child(reel)
	reel.make(source, partner, field, works.quality, car)


func _release() -> void:
	yard.grid.service.unplug()
	yard._balance(0.)
	reel.free()
	car.free()


func _separation(p: Lead, q: Lead) -> float:
	var lhs := p._seated
	var rhs := q._seated
	var minimum := INF
	for i in lhs.size()-1:
		for j in rhs.size()-1:
			if lhs[i].distance_squared_to(rhs[j]) > 2.: continue
			var pair := Geometry3D.get_closest_points_between_segments(lhs[i],lhs[i+1],rhs[j],rhs[j+1])
			var d := pair[0].distance_to(pair[1])
			minimum = minf(minimum, d)
	return minimum


func _service() -> void:
	for side: float in [-1.,1.]:
		_mount_reel(side)
		var end := reel.socket_b
		var reference := car.global_transform
		var other: Lead = works.wires[local]
		_check(reel.socket_b.fan.y == 5 and reel.socket_b.link_sign == -int(side),"End tap on shared three-way rail")
		_check(other.contact_a == reel.contact_b,"Piggyback uses permanent measured mount")
		var run_center := other.socket_a.port.affine_inverse() * end.axis.origin
		_check(absf(side*run_center.x - 2.*Lead.Fitting.PITCH)<.001,"Exactly one new station pitch")
		for k: int in works.wires:
			var fixed: Lead = works.wires[k]
			var narrow := _separation(reel,fixed)
			_check(narrow>=reel.jacket_radius+fixed.jacket_radius,"Reel rises clear of permanent jackets")
		var id := reel.get_instance_id()
		for j in 35:
			var t := float(j) / 34.
			var attitude := Basis(Vector3.RIGHT,.047*t)*Basis(Vector3.BACK, -.085*t)
			var raised := Vector3(.044, .318, .019)*t
			car.global_transform = Transform3D(attitude * reference.basis, reference.origin+raised)
			works.update(1./60.,car.position,car.position)
			var real := _pickup()
			_check(reel.contact_a.distance_to(real.origin)<.0016, "Jack lift follows rear shoe")
			_check(reel.socket_a.port.basis.z.dot(real.basis.z)>.9999, "Plug turns with rear deck")
			_check(reel.contact_b == other.contact_a,"Stationary end does not slide")
			_check(reel.get_instance_id()==id and reel.get_child_count()==2, "Reuse moving presentation")
			if j%7==0:
				_check(_separation(reel,other) >= reel.jacket_radius+other.jacket_radius, "Jack motion preserves the crossing")
		var wire := _link(b,yard.leads[isolated].a)
		_check(reel.socket_b.fan.y == 6,"Crowded socket makes room for permanent lead")
		yard.dismantle(wire)
		_check(reel.socket_b.fan.y == 5,"Withdrawal seats the reel against its neighbour")
		works.resolution(3)
		_check(end.visibility_range_end == Lead.Fitting.RANGE[3],"Quality switch propagates")
		works.resolution(0)
		_release()
		works.update(0.,origin,origin)
		_check(not is_instance_valid(works._reel),"Reel lifetime owned by service")


func _jumper() -> Lead:
	# Two opposed B01 service panels separated by 530 mm. Their off-axis
	# contacts are directly opposite each other, 1.221 m from each centre.
	var first := _place("battery",16.,7.)
	var last := _place("battery",13.558,4.5,PI)
	if errors: return null
	var id := _link(first,last)
	if errors: return null
	var line: Lead = works.wires[id]
	_check(line.ground_run.is_empty(),"Two opposing cabinets use the compact jumper")
	_check(line.socket_a.depth < .6,"Recessed strain relief")
	_check(line._seated[0].z > line._seated[-1].z,"No reversed link")
	return line


func _run() -> void:
	_build()
	if not errors:
		_hardware()
		_states()
		_service()
		_jumper()
	works.free()
	await process_frame
	print("Power cable geometry checks ",checks,"  errors ",errors)
	quit(int(errors>0))
