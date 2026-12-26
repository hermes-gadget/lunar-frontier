extends SceneTree
## Numerical checks with the real vehicle manifests and both orbital poses.
const Craft := preload("res://scripts/vehicles/flight_art.gd")
const Link := preload("res://scripts/vehicles/coupler.gd")
var frame := Node3D.new()
var harrier := Craft.make("tanker") as Craft
var halcyon := Craft.make("halcyon") as Craft
var link := Link.new()
var checks := 0
var errors := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 9:
			push_error(message)


func _initialize() -> void:
	call_deferred("_run")


func _mount(gap: float, latch := 1., capture := 1.) -> void:
	harrier.transform = halcyon.transform * Transform3D(Basis.IDENTITY, Vector3(0.,-14.6-gap,0.))
	harrier.command(0.,0.,capture,0.)
	halcyon.command(0.,0.,latch,0.)


func _bands(key: String) -> int:
	var value := 0
	for i in range(1,9):
		if harrier.parts[key+"%02d"%i].visible:
			value += 1
	return value


func _records() -> Dictionary:
	var state := {}
	for k: String in link.parts:
		var node := link.parts[k]
		state[k] = [node.transform, node.visible]
	for k in ["Oxygen","Hydrogen"]:
		state[k] = _bands(k)
	for light in link._lamps:
		state[light.name] = [light.light_energy,light.visible]
	return state


func _safety() -> void:
	for i in 81:
		var t := i/80.
		_mount(4. * t)
		link.sample(1.,0.,0.,t)
		check(link.engaged == (i==0), "Cannot bridge a physical gap")
		var delta := link.parts.FlightPlate.global_position.distance_to(harrier.socket("CaptureRing"))
		check(delta < .00002, "The receiver and seat stay on their own vessels")
		check(link.parts.Receiver.global_position.distance_to(halcyon.socket("DockRing")) < .00002,
			"The upper registers remain in Halcyon")
		var axial := link.view("approach")
		var forward := -axial.basis.z
		var guide := harrier.socket("CaptureRing")-axial.origin
		check(forward.dot(guide.normalized())>.99999, "Acquisition camera axis")
		_mount(0., t)
		link.sample(1.,0.,0.,t)
		check(link.contact, "Metal faces remain coincident during latch movement")
		check(link.engaged == (i==80), "No stroke before all latches close")
		check(link.parts.Verified.visible == link.engaged, "Only verified on full stroke")
	_mount(0.)
	harrier.position += halcyon.basis.x*.003
	link.sample(1.,0.,0.,0.)
	check(not link.contact and not link.latched, "Wrong lateral registration")
	_mount(0.)
	harrier.rotate_object_local(Vector3.UP,.002)
	link.sample(1.,0.,0.,0.)
	check(not link.latched, "Misclocked guides")
	_mount(0.)
	halcyon.parts.CaptureLatch04.position.x += .003
	link.sample(1.,0.,0.,0.)
	check(link.contact and not link.latched and not link.engaged, "One stalled dog prevents coupling")
	_mount(-.22,1.,0.)
	link.sample(1.,0.,0.,0.)
	check(not link.latched, "Ring extension is mandatory even with the planes together")
	_mount(0.)
	harrier.assemble({},false)
	link.sample(1.,0.,0.,0.)
	check(not link._incoming.visible and not link.engaged, "No detached fitting on an incomplete vehicle")
	check(_bands("Oxygen")==0 and _bands("Hydrogen")==0,"No lit bands without tanks")
	harrier.assemble(Craft.HOLD)
	check(not harrier.parts.EngineHot.visible, "Transfer never heats or drives an engine")


func _stroke() -> void:
	_mount(0.)
	for sample in 201:
		var progress := sample*.005
		link.sample(progress,0.,0.,4.17)
		check(link.contact and link.latched, "Capture preserved")
		check(link.engaged==(sample==200),"Only a complete turn enables the witness")
		var reach := smoothstep(0.,.78,progress)
		var yaw := smoothstep(.78,1.,progress)
		for line in Link.LINES:
			var s := 1. if line=="Oxygen" else -1.
			for index in range(1,4):
				var part := link.parts[line+"Stage"+str(index)]
				var stop := halcyon.to_local(part.global_position)
				check(absf(stop.x-.373*s)<.00001 and absf(stop.z)<.00001,"Clear stem axis")
				check(absf(stop.y + reach*.082*index/3.)<.000015,"Telescoping travel")
				var angle := deg_to_rad(43.) * yaw * s if index==2 else 0.
				check((part.basis.x-Basis(Vector3.UP,angle).x).length()<.000005, "Opposed key rotation")
			var pilot := link.parts[line+"Stage3"]
			var end := pilot.to_global(Vector3.UP*.041)
			var receiver := harrier.parts.CaptureRing as MeshInstance3D
			var seat := receiver.to_global(Vector3(s*.373,-.041,0.))
			check(absf(end.distance_to(seat)-.082*(1.-reach))<.000015, "No seat overtravel")


func _dials() -> void:
	for q in range(-1,5):
		link.set_quality(q)
		for part: MeshInstance3D in link.parts.values():
			check(part.visibility_range_end==Link.RANGES[clampi(q,0,3)], "Visible only at inspection range")
		for i in 25:
			link.sample(1., i, 24.-i, i*.47)
			for line in Link.LINES:
				var units := i if line=="Oxygen" else 24-i
				var wheel := link.parts[line+"Ones"]
				var tens := link.parts[line+"Tens"]
				var scale_bar := link.parts[line+"Scale"]
				var numeral := Basis(Vector3.RIGHT,units*PI/5.)
				var high_digit := Basis(Vector3.RIGHT,floorf(units*.1)*PI/5.)
				check((wheel.basis.y-numeral.y).length()<.00001, "Count every unit")
				check((tens.basis.y-high_digit.y).length()<.00001, "Decimal carry")
				check(scale_bar.visible==(units>0),"Clear empty bar")
				check(absf(scale_bar.scale.x-maxf(.0001,units/24.))<.00001,"Independent calibrated scales")
				check(_bands(line)==floori((24.-units)/3.),"Complementary vessel fill")
	link.sample(1.,9.92,13.4,.54)
	var moving := link.parts.OxygenTens.rotation.x
	check(moving>0. and moving<PI/5., "Carry is visibly in progress")
	link.sample(.478, 16.,9.,1.97)
	var before := _records()
	_mount(2.,0.,.23)
	link.sample(0.,24.,24.,47.)
	_mount(0.)
	link.sample(.478,16.,9.,1.97)
	check(before==_records(),"Seeking back to the same state is deterministic")
	link.sample(0.,24.,24.,1.97)
	_mount(.683,0.)
	link.sample(0.,24.,24.,2.63)
	check(not link.engaged and _bands("Oxygen")==0 and _bands("Hydrogen")==0, "Empty carrier on release")
	check(link.parts.OxygenScale.scale.x==1. and link.parts.HydrogenScale.scale.x==1.,"The receipt persists at separation")
	link.sample(NAN, INF, -4., NAN)
	check(not link.engaged and not link.parts.OxygenScale.visible, "Finite input fallback")
	check(not link.parts.HydrogenScale.visible and link.parts.HydrogenScale.basis.determinant()>0.,"No singular hidden mesh")
	for lamp in link._lamps:
		check(is_finite(lamp.light_energy) and not lamp.shadow_enabled, "Bounded inspection task light")


func _cameras() -> void:
	_mount(0.)
	link.sample(1.,10.,12.,1.)
	for s: String in ["approach","ports","hydrogen","oxygen"]:
		check(link.camera_mounts.has(s), "The camera is in the manifest")
		check(link.view(s).is_finite(), "View is a rigid absolute transform")
		check(link.view(s).basis.is_conformal() and absf(link.view(s).basis.determinant()-1.)<.00001, "Camera handedness")
		check(link.camera_mounts[s].near_m<.006,"Close optics")
		var standard := link.field_of_view(s)
		var narrow := link.field_of_view(s,4./3.)
		check(narrow > standard and standard == link.field_of_view(s,21./9.), "Narrow crop protection")
		check(absf(tan(deg_to_rad(narrow*.5))*4./3. - tan(deg_to_rad(standard*.5))*16./9.)<.00001,
			"Preserve both sides of the frame on narrow displays")
	for s in 24:
		frame.transform = Transform3D(Basis(Vector3.FORWARD,s*.137)*Basis(Vector3.UP,-s*.713),
			Vector3(.91*s,3.91,.192*s))
		link.sample(1.,24.,24.,s)
		check(link.engaged and link.latched, "Rotated close flight frame")
		for key in ["Oxygen","Hydrogen"]:
			var eye := link.view(key.to_lower())
			var plug := link.parts[key+"Stage2"]
			check((-eye.basis.z).dot((plug.global_position-eye.origin).normalized())>.996, "Lens returns to the same plug")
		check(link.view("ports").origin.distance_to(link.view("oxygen").origin)<.00001, "One inspection lens")


func _run() -> void:
	frame.add_child(harrier)
	frame.add_child(halcyon)
	frame.add_child(link)
	frame.transform=Transform3D(Basis(Vector3.FORWARD,.179),Vector3(12.,4.,27.))
	halcyon.transform=Transform3D(Basis(Vector3.RIGHT,.43),Vector3(.53,5.272,-1.824))
	link.transform=Transform3D(Basis(Vector3.LEFT,.17),Vector3(1.,1.,2.))
	harrier.assemble(Craft.HOLD)
	_mount(0.)
	check(not link.setup(halcyon,harrier), "Reject reversed argument order")
	if not link.setup(harrier,halcyon,2):
		fail_now()
		return
	link.sample(1.,2.,4.,.5)
	check(link.latched and link.engaged and link.view("ports").is_finite(),"Valid before tree entry")
	root.add_child(frame)
	var frozen := harrier.transform
	check(link.get_child_count()==2 and link.parts.size()==16, "One source model split over two datums")
	check(not link.is_processing() and not link.is_physics_processing(), "No hidden clock")
	check(not link.find_children("*","SubViewport",true,false).size(), "Use the existing flight camera")
	_safety()
	_stroke()
	_dials()
	_cameras()
	check(harrier.transform.is_equal_approx(frozen),"No cumulative flight offsets")
	link.clear()
	check(link.get_child_count()==0 and link.parts.is_empty() and link.camera_mounts.is_empty(), "Clean release")
	check(link.setup(harrier,halcyon,0),"Reinitialise with the same craft")
	check(link.get_child_count()==2 and link._lamps.size()==3,"No extra models or lights after restart")
	frame.free()
	print("Port 01. Checks ",checks,"  errors ",errors)
	quit(int(errors>0))


func fail_now() -> void:
	push_error("Could not instantiate Port 01")
	frame.free()
	quit(1)
