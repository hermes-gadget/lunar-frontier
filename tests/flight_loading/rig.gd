extends SceneTree
## Use the production T01, F07, L01 handling frame and Harrier sockets.
const Site := preload("res://scripts/structures/launch_site.gd")
const Flight := preload("res://scripts/vehicles/flight_art.gd")
const Loader := preload("res://scripts/structures/flight_loading.gd")
const EPS := .00002
const EXPECTED := {"lift":3.08,"delivery":9.78,"booms":14.11}
var site := Site.make("launch",true) as Site
var loader := Loader.new()
var frame := Node3D.new()
var checks := 0
var errors := 0
var original_count := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, explanation: String) -> void:
	checks += 1
	if not ok:
		if errors < 12:
			push_error("%s at %.5f s" % [explanation, loader.elapsed])
		errors += 1


func _picture() -> Array:
	var records := []
	for parts: Dictionary in [site.parts,site.tanker.parts]:
		for part: Node3D in parts.values():
			records.append([part.transform,part.visible])
	var lamp := site.tanker.light
	records.append([site.sequence,site.tanker.transform,lamp.visible,lamp.light_energy])
	if loader.active:
		records.append([loader.cargo.transform,loader.carrier.transform,loader.view(loader.current_view())])
		records.append([loader._pads[0].visible,loader._lamp.transform,loader._lamp.light_energy])
		for i in 4:
			records.append(loader._pads[i].transform)
		for pair: Node3D in loader.carrier.wheels:
			records.append(pair.transform)
	return records


func _reject() -> void:
	var wrong := Site.new()
	wrong.kind = "gallery"
	check(not loader.setup(wrong,1),"Reject gallery")
	wrong.free()
	for key: String in Flight.HOLD:
		var partial := Flight.HOLD.duplicate()
		partial[key] -= 1
		site.show_load(partial,true,false)
		var entry := _picture()
		check(not loader.setup(site,1),"A missing "+key+" cannot be supplied by presentation")
		check(entry == _picture(),"No side effects after a rejected receipt")
	site.show_load(Flight.HOLD,true,true)
	check(not loader.setup(site,1),"Departed tanker")
	site.show_load(Flight.HOLD,true,false,true)
	site.tanker.position.x += .001
	check(not loader.setup(site,1),"Misaligned deck")
	site.tanker.position = site.parts.TankerRoot.position
	check(site.model.get_child_count()==original_count,"Nothing left behind")


func _cancel() -> void:
	var q := 0
	for cut: String in EXPECTED:
		site.sequence = q%2 == 1
		site.arm(.93,.66)
		site.tanker.command(.13,.42,.3,0.)
		var entry := _picture()
		check(loader.setup(site,q),"Start "+cut)
		loader.sample(EXPECTED[cut])
		check(loader.current_view()==cut,"Cancel during "+cut)
		check(site.sequence and loader.active,"Exclusive playback")
		var another := Loader.new()
		check(not another.setup(site,q),"No second carrier while busy")
		check(not loader.setup(site,q),"Double setup refused")
		var platform := loader.carrier
		var case := loader.cargo
		site.show_load({},false,true)
		check(site._load==Flight.HOLD and site.tanker.visible,"A field refresh cannot hide the tanker")
		loader.reset()
		loader.reset()
		check(not is_instance_valid(platform) and not is_instance_valid(case),"Release both temporary pieces")
		check(not loader.active and site.model.get_child_count()==original_count,"Clean cancellation")
		check(_picture()==entry,"Restore every part, light and reservation")
		q += 1
	site.tanker.command(0.,0.,0.,0.)
	site.arm(1.,1.,true)
	site.sequence = false
	var before := _picture()
	var transient := Loader.new()
	check(transient.setup(site,3),"Lifecycle start")
	transient.sample(4.5)
	transient = null
	check(_picture()==before and site.model.get_child_count()==original_count,
		"Discarding the controller safely cancels a pending hand-off")


func _delta(k: String) -> Vector3:
	return site.parts[k].position - site.origins[k].origin


func _visible(pose: Transform3D, point: Vector3, angle: float) -> bool:
	var local := pose.affine_inverse() * point
	var height := -local.z * tan(deg_to_rad(angle) * .5)
	return absf(local.x)<height*1.70 and absf(local.y)<height*.975 and local.z<-.1


func _cameras() -> void:
	var key := loader.current_view()
	var view := loader.view(key)
	var angle := loader.field_of_view(key)
	check(view.is_finite() and absf(view.basis.determinant()-1.)<EPS,"Rigid camera")
	check(loader.field_of_view(key,4./3.) > angle and loader.field_of_view(key,2.) == angle,
		"Narrow display compensation")
	if key=="booms":
		for fluid in ["Oxygen","Hydrogen"]:
			check(_visible(view,site.socket(fluid+"Port"),angle),"Socket remains in shot")
			check(_visible(view,site.socket(fluid+"Boom"),angle),"Boom remains in shot")
	else:
		var centre := loader.cargo.to_global(Vector3.UP*.48)
		check(_visible(view,centre,angle),"Case remains inside the lens projection")


func _sweep() -> void:
	var before := Flight.HOLD.duplicate()
	var parts := site.parts
	site.sequence = true
	check(loader.setup(site,2),"Real loaded tanker")
	check(loader.cargo.get_meta("product")=="transfer","Actual transfer inventory class")
	check(loader.carrier.wheels.size()==2,"Original rolling stock")
	var stencil := loader.cargo.find_child("ProductStencil",true,false) as Label3D
	check(stencil and stencil.text=="F07","Visible transfer case mark")
	var origin: Transform3D = site.tanker.origins.CargoShutter
	var cradle: Node3D = loader.carrier.car[0].find_child("LoadPad",true,false)
	var previous := loader.cargo.position
	var initial := _picture()
	for i in range(16*60+1):
		var t := i/60.
		loader.sample(t)
		_cameras()
		var case := loader.cargo
		check((case.position-previous).length()<.08,"Continuous physical trajectory")
		previous = case.position
		check(site._load==before and site.tanker.built.Transfer,"Unmodified paid manifest")
		check(not site.tanker.parts.EngineHot.visible,"No ignition on the service deck")
		check(site.hull.collision_layer==1,"The hatch shot leaves the spacecraft grounded")
		check(loader.carrier.car[0].visible and not loader.carrier.car[1].visible,"Only one visible T01")
		check(loader.carrier.boxes.is_empty() and case.visible,"One cargo actor")
		var table := _delta("LaunchTable")
		var sled := loader.carrier
		check(absf(sled.position.y-table.y)<EPS and table.y>=-EPS and table.y<=3.05+EPS,"Lift support")
		check(absf(sled.position.x+10.8)<EPS and sled.basis.is_equal_approx(parts.LaunchTable.basis),"Table bearing")
		if table.y>EPS:
			check(absf(sled.position.z)<EPS and sled.basis.z.distance_to(Vector3.LEFT)<EPS,"No turn while elevated")
		for n in range(1,8):
			check(_delta("LiftRam%d"%n).distance_to(table*n/7.)<EPS,"Ram extension "+str(n))
		var s := _delta("LaunchBeam").x
		var a := minf(3.75,s)
		var b := s-a
		var dip := _delta("LaunchBeam").y
		check(s>=-EPS and s<=7.41+EPS and dip>=-.238-EPS and dip<=EPS,"Stroke range")
		check((_delta("LaunchRack")-Vector3(a,dip,0.)).length()<EPS,"Rack support")
		check((_delta("LaunchShuttle")-Vector3(a,0.,0.)).length()<EPS,"Fixed-height shuttle")
		for n in 2:
			var k := "LaunchReachA" if n==0 else "LaunchReachB"
			check((_delta(k)-Vector3(a+b*(n+1)/3.,dip,0.)).length()<EPS,"Nested "+k)
		var front := _delta("LaunchJawFront")
		var rear := _delta("LaunchJawRear")
		check((front+rear).distance_to(Vector3(s,dip,0.)*2.)<EPS,"Symmetric jaws")
		check(rear.z>=-EPS and rear.z<=.265+EPS and (t>=Loader.DROP or rear.z<=EPS),
			"Jaws open only after set-down")
		check(loader._pads[0].visible==(t>Loader.PICK and t<9.46),"Only grip once seated")
		if t>=5.24 and t<=Loader.DROP:
			for shoe in loader._pads:
				var contact := shoe.position - case.position
				var half_width := shoe.mesh.get_aabb().size.x*.5
				check(absf(absf(contact.x)-half_width-.532)<EPS, "Pad touches the actual end wall")
				check(absf(contact.y-.0845)<EPS and absf(absf(contact.z)-.232)<EPS,"Pad centred on enamel")
		if t<Loader.PICK:
			check(case.position.distance_to(sled.transform*cradle.position)<EPS,"On carrier deck")
			check(case.basis.is_equal_approx(sled.basis),"Turn together")
		elif t<Loader.DROP:
			check(case.position.distance_to(parts.LaunchBeam.position)<EPS,"Suspended from beam")
			check((case.basis.z-Vector3.LEFT).length()<EPS,"Keep the keyed yaw")
			if s>.001 and s<7.409:
				check(absf(case.position.y-4.638)<EPS,"Clear cradle and lip during horizontal travel")
		else:
			check(case.position.distance_to(parts.Delivery.position)<EPS,"Case remains aboard")
			check(case.global_position.distance_to(site.tanker.socket("LoadPad"))<.00045,"Live ship socket")
		var shutter: Vector3 = site.tanker.parts.CargoShutter.position-origin.origin
		check(shutter.y>=-EPS and shutter.y<=1.60+EPS and absf(shutter.x)+absf(shutter.z)<EPS,"Door limits")
		if parts.LaunchBeam.position.x > -4.9:
			check(absf(shutter.y-1.60)<EPS,"No arm inside a closing door")
		for fluid in ["Oxygen","Hydrogen"]:
			var boom: Node3D = parts[fluid+"Boom"]
			var port: Node3D = parts[fluid+"Port"]
			var gap := boom.position-port.position
			check(gap.x>=-EPS and gap.x<=2.4+EPS and absf(gap.y)+absf(gap.z)<EPS,"Seated coupling axis")
			if parts[fluid+"Flow"].visible:
				check(gap.length()<EPS,"No flow with an open connection")
			if gap.x>EPS:
				check(shutter.y<EPS,"Shutter secured before disconnect")
	check(site._load==before,"No debit on completion")
	var final := _picture()
	loader.sample(-2.)
	check(_picture()==initial,"Rewind does not accumulate transforms")
	loader.sample(NAN)
	check(_picture()==initial,"Invalid clock fallback")
	loader.sample(8.749)
	var target := _picture()
	loader.sample(15.1)
	loader.sample(2.75)
	loader.sample(8.749)
	check(_picture()==target,"Exact pause and seek")
	loader.sample(75.)
	check(_picture()==final,"Forward seek")
	loader.finish()
	var complete := _picture()
	loader.finish()
	loader.reset()
	check(_picture()==complete and site.sequence,"Respect a caller's reservation")
	check(site.model.get_child_count()==original_count and not loader.active,"Remove temporary gear")
	for k in Loader.MOTION + Loader.STAGES:
		check(site.parts[k].transform.is_equal_approx(site.origins[k]),"Parked "+k)
	for name in ["OxygenFlow","HydrogenFlow"]:
		check(not parts[name].visible,"Extinguish flow")
	check(site.tanker.parts.CargoShutter.transform==origin and not site.tanker.light.visible,"Sealed")
	site.arm(1.,1.,true)
	check(loader.setup(site,0),"Restart")
	loader.sample(7.)
	loader.finish()
	check(_picture()==complete,"Skip to flight from a moving mechanism")


func _run() -> void:
	frame.add_child(site)
	site.position = Vector3(1370.,57.6,850.)
	site.rotation.y = -.73
	frame.transform = Transform3D(Basis(Vector3.UP,.19),Vector3(-9.,3.,7.))
	original_count = site.model.get_child_count()
	site.set_power(true)
	_reject()
	root.add_child(frame)
	_cancel()
	_sweep()
	check(loader.setup(site,0),"Teardown")
	loader.sample(6.99)
	frame.free()
	loader.sample(7.5)
	check(not loader.active,"Scene exited during playback")
	print("L01 transfer. Checks ",checks,"  errors ",errors)
	quit(int(errors>0))
