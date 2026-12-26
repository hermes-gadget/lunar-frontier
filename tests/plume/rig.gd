extends SceneTree
## Physical and deterministic checks independent of any campaign clock.
const Region := preload("res://scripts/world/region.gd")
const Vehicle := preload("res://scripts/vehicles/flight_art.gd")
const Plume := preload("res://scripts/vehicles/plume.gd")
const LAUNCH := preload("res://assets/launchpad/launch.glb")

var field := Region.new()
var fx := Plume.new()
var pad: Node3D
var harrier
var checks := 0
var failures := 0
var source: Transform3D


func _initialize() -> void:
	call_deferred("trial")


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		if failures < 12:
			push_error(message)
		failures += 1


func offsets(vessel) -> void:
	for rec: Dictionary in vessel.manifest.nodes:
		var key: String = rec.name
		if key not in fx.outlets:
			continue
		var nozzle: MeshInstance3D = fx.outlets[key].field
		var axis: Vector3 = vessel.global_basis * Vehicle.vector(rec.socket.outward)
		check(nozzle.global_position.distance_to(vessel.socket(key)) < .0004,"Mouth at "+key)
		check(nozzle.global_basis.z.normalized().dot(axis) > .99999,"Flow along "+key)
		check(nozzle.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"No opaque shadow from gas")


func drive(rise: float, throttle: float, age: float) -> void:
	harrier.global_transform = source.translated(Vector3.UP*rise)
	harrier.command(0.,1.,0.,throttle)
	fx.sample(31.+age,throttle,Vector4.ZERO,age)


func signature() -> Array:
	var state := []
	for port: Plume.Outlet in fx.outlets.values():
		state.append([port.field.global_transform,port.field.visible,port.lamp.visible])
		if port.field.visible:
			state.append([port.material.get_shader_parameter("burn"),
				port.material.get_shader_parameter("clock_phase"),port.material.get_shader_parameter("reach"),
				port.lamp.light_energy])
	state.append([fx._grains.visible,(fx._grains.material_override as ShaderMaterial).get_shader_parameter("age")])
	return state


func ignition() -> void:
	check(fx.outlets.size()==7,"Bell, four attitude ports, two opposed channels")
	drive(0.,1.,.1)
	check(not fx.outlets.BellExit.field.visible,"Engine absent from bare keel")
	harrier.assemble(Vehicle.HOLD)
	drive(.0,.75,.12)
	offsets(harrier)
	check(fx.outlets.BellExit.field.visible and harrier.parts.EngineHot.visible,"Visible heat and gas")
	var guide := pad.find_child("FlameGuide",true,false) as Node3D
	var bell: Plume.Outlet = fx.outlets.BellExit
	var run: float = bell.material.get_shader_parameter("reach")*bell.radius
	check(absf(harrier.socket("BellExit").distance_to(guide.global_position)-run)<.0004,"Exhaust stops at splitter")
	for key: String in Plume.VENTS:
		var target := pad.find_child(key,true,false) as Node3D
		var vent: Plume.Outlet = fx.outlets[key]
		check(vent.field.visible and vent.lamp.visible,"Flow through "+key)
		check(target.global_position.distance_to(vent.lamp.global_position)<.0004,"Light at "+key)
		check(vent.field.global_basis.z.normalized().dot((target.global_position-vent.field.global_position).normalized())>.9999,
				"Flow aligned to channel")
	drive(3.523,.92,1.31)
	var exact := signature()
	drive(3.523,.92,1.31)
	check(exact == signature(),"Pause at fixed clock")
	drive(65.,1.,17.)
	check(not fx._grains.visible and not fx.outlets.VentSouth.field.visible,"No airborne regolith at altitude")
	drive(3.523,.92,1.31)
	check(signature() == exact,"Scrub back from ascent")
	drive(13.,.17,2.1)
	check(not fx.outlets.VentNorth.field.visible and fx._grains.visible,"Ballistic travel continues after pad clears")
	drive(0.,0.,-1.)
	check(not fx._grains.visible and not fx.outlets.BellExit.field.visible,"No residual ignition")
	fx.sample(10.,1.)
	check(not fx.outlets.BellExit.field.visible and not harrier.parts.EngineHot.visible,"Art command owns chamber")
	drive(7.,1.,1.)
	fx.sample(10.,0.)
	check(harrier.parts.EngineHot.visible and not fx.outlets.BellExit.field.visible,"No write to ship heat state")


func ballistic() -> void:
	var prefix := fx.packets.slice(0,Plume.COUNT[0])
	for q in [0,1,3,2]:
		fx.set_detail(q)
		check(fx.packets.size() == Plume.COUNT[q],"Correct grain density")
		check(fx.packets.slice(0,prefix.size()) == prefix,"Same grains in every preset")
		check(fx.outlets.BellExit.material.get_shader_parameter("taps") == Plume.TAPS[q],"Optical sample budget")
	fx.set_detail(3)
	var error := 0.
	for packet: Dictionary in fx.packets:
		var start: Vector3 = packet.start
		var v: Vector3 = packet.velocity
		var t: float = packet.duration
		var radius: float = packet.radius
		check(absf(start.z)>13. and v.z*start.z>0.,"Only loose terrain beyond the two vents")
		check(t > 0. and t < 24. and v.y>0.,"Finite launch packet")
		var world := pad.to_global(start)
		check(absf(world.y-field.height(world.x,world.z)-radius-.008)<.0005,"Original ground height")
		for f in [.25,.5,.75]:
			var mid := pad.to_global(Plume._at(start,v,t*f))
			check(mid.y>field.height(mid.x,mid.z)-.01,"Trajectory above ground")
		var end := pad.to_global(Plume._at(start,v,t))
		var residual := absf(end.y-field.height(end.x,end.z)-radius)
		error = maxf(error,residual)
		check(residual<.016,"Impact meets the sloping terrain")
	print("Maximum contact residual ",snappedf(error,.00001)," m")


func orbital() -> void:
	pad.hide()
	harrier.global_transform = Transform3D(Basis.from_euler(Vector3(.4,-.3,.8)),Vector3(0.,-19.,0.))
	harrier.command(0.,.2,1.,0.)
	for i in 4:
		var jet := Vector4.ZERO
		jet[i] = .89
		fx.sample(48.25,0.,jet)
		check(not fx._deck.visible,"Launch deck retired")
		for j in 4:
			check(fx.outlets[Plume.JETS[j]].field.visible == (i==j),"Independent attitude valves")
		offsets(harrier)
	harrier.hide()
	fx.sample(48.25,0.,Vector4.ONE)
	check(not fx._bank.visible,"Hidden ship cannot emit")
	var halcyon = Vehicle.make("halcyon")
	root.add_child(halcyon)
	halcyon.global_basis = Basis.from_euler(Vector3(.46,-.26,.19))
	check(fx.setup(halcyon,0),"Rebind to Halcyon")
	check(fx.outlets.size()==3 and fx.packets.is_empty(),"Cruise needs no grains or valve nodes")
	halcyon.command(0.,0.,0.,1.)
	fx.sample(213.,1.)
	offsets(halcyon)
	for key: String in Plume.CRUISE:
		check(fx.outlets[key].field.visible,"Live exhaust "+key)
	halcyon.command(0.,0.,0.,0.)
	fx.sample(212.,0.)
	for key: String in Plume.CRUISE:
		check(not fx.outlets[key].field.visible,"Coast "+key)
	halcyon.free()
	fx.sample(214.,1.)
	check(not fx._bank.visible and not fx._deck.visible,"Freed vehicle safely detaches")


func trial() -> void:
	if not field.read():
		quit(1)
		return
	pad = LAUNCH.instantiate()
	root.add_child(pad)
	pad.position = field.site("Departure Terrace")
	pad.rotation.y = .674
	field.grade([{"center":pad.position,"size":Vector2(26.,26.),"yaw":pad.rotation.y}])
	source = (pad.find_child("TankerRoot",true,false) as Node3D).global_transform
	harrier = Vehicle.make("tanker")
	root.add_child(harrier)
	harrier.global_transform = source
	root.add_child(fx)
	if not fx.setup(harrier,2,pad,field.height):
		quit(1)
		return
	ignition()
	ballistic()
	orbital()
	print("Launch and vacuum effects. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
