extends "res://tests/visual/flight.gd"
## The rig inspection stage uses the future launch apron for its level surface.
## The normal production cameras remain in the expedition scene.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Field := preload("res://scripts/world/region.gd")
const Valley := preload("res://scripts/world/valley.gd")
const Plant := preload("res://scripts/structures/plant.gd")
const Track := preload("res://scripts/structures/track.gd")
const Lead := preload("res://scripts/structures/lead.gd")
const Carrier := preload("res://scripts/vehicles/hauler_art.gd")
const Way := preload("res://scripts/sim/guideway.gd")
const Options := preload("res://scripts/core/options.gd")
var field := Field.new()
var valley: Valley
var camera: Camera3D
var base: Vector3
var origin := Node3D.new()
var stands := {}
var plants := {}
var carrier := Carrier.new()
var prefs := Options.new()
var checks := 0


func check(ok: bool, why: String) -> void:
	checks+=1
	if not ok: fail(why)


func stage(kind: String, x: float, z: float, mineral := "") -> Plant:
	var rig := Plant.new()
	var at := base+Vector3(x,0,z)
	origin.add_child(rig)
	rig.position = at
	rig.make(kind,mineral)
	stands[kind]={"kind":kind,"position":at,"id":plants.size()+1,"yaw":0.}
	plants[kind]=rig
	check(rig.lamp!=null,kind+" status material")
	check(rig.body.get_child_count()>=2,kind+" collision")
	check(rig.hinge.has("PowerPort"),kind+" power socket")
	if Catalog.CARDS[kind].get("rail",false):
		for inlet in [true,false]:
			var port := Catalog.rail_port(at,0.,inlet)
			check(rig.socket("RailLeft" if inlet else "RailRight").distance_to(port)<.001,kind+" gauge")
	for i in 17:
		var t := float(i)/16.
		rig.set_unfolded(t)
		rig.sample(t*9.,t,true,t,"live",1.-t)
		for node: Node3D in rig.hinge.values(): check(node.transform.is_finite(),kind+" pivot "+node.name)
	rig.sample(4.56,.53,true,.66,"live",.39)
	return rig


func span(source: String, destination: String, material: String) -> Track:
	var plan := Way.plan(stands[source],stands[destination],field)
	check(plan.ok,source+" track "+plan.message)
	if not plan.ok: return null
	var line := Track.new()
	origin.add_child(line)
	line.make(plan,field,prefs.quality())
	var t := Way.sample(plan,0.)
	check((-t.basis.z).dot(Vector3.RIGHT)>.999,"Track heading")
	check(is_equal_approx(t.origin.y,base.y),"Track bed")
	var at := Way.sample(plan,Way.LEAD)
	var port: Vector3 = plants[source].socket("RailRight")
	check((at*(Vector3.UP*Way.BED)).distance_to(port)<.002,"Sled outlet")
	check(line.groups.size()==4,"Combined LOD instances")
	var visited := {}
	for cargo in Catalog.CARGO:
		var art := Catalog.crate(cargo)
		if visited.has(art): continue
		visited[art]=true
		line.carriers[0].load_carrier(cargo)
		line.carriers[0].observe(Vector3.ZERO)
		check(not line.carriers[0].car[0].visible and line.carriers[0].car[1].visible,"Distant freight")
		line.carriers[0].observe(base)
		check(line.carriers[0].car[0].visible and not line.carriers[0].car[1].visible,"Near freight")
		check(line.carriers[0].boxes[0].position.y>=1.349,"Load pad")
	for i in 61:
		line.carriers[0].travel(plan.length*i/60.)
		check(line.carriers[0].transform.is_finite(),"Carrier travel")
	line.carriers[0].load_carrier(material)
	line.carriers[0].travel(plan.length*.53)
	return line


func shot(id: String, eye: Vector3, look: Vector3, fov: float) -> void:
	if not captures: return
	if not selection.is_empty() and id not in selection: return
	camera.fov=fov
	camera.position=base+eye
	camera.look_at(base+look,Vector3.UP)
	valley.update_view(camera.position,camera.position)
	await tick(5)
	capture(id)


func join_bus(a: Plant, b: Plant) -> void:
	var cable := Lead.new()
	origin.add_child(cable)
	var left := Lead.terminal(a,a.kind,b.position)
	var right := Lead.terminal(b,b.kind,a.position)
	cable.make(left,right,field,prefs.quality())
	check(cable.mesh.get_aabb().size.length()>1.,"Armoured lead")
	check(cable.cable_length>=left.origin.distance_to(right.origin),"Harness reaches socket")
	var mesh := cable.mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = mesh[Mesh.ARRAY_NORMAL]
	for normal in normals:
		if not normal.is_normalized():
			fail("Harness normal")
			break


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			out=arg.trim_prefix("--frames=")
			captures=DisplayServer.get_name()!="headless"
			DirAccess.make_dir_recursive_absolute(out)
		if arg.begins_with("--select="): selection=arg.trim_prefix("--select=").split(",",false)
	if captures: RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
	root.add_child(origin)
	prefs.load_player()
	if not field.read():
		quit(1)
		return
	base=field.site("Departure Terrace")
	if captures:
		prefs.render(root)
		valley=Valley.new()
		camera=Camera3D.new()
		origin.add_child(valley)
		valley.prepare(field,prefs.quality())
		valley.lighting.set_phase(.174)
		origin.add_child(camera)
		camera.near=.05
		camera.far=8500.
		camera.current=true
	var miner := stage("digger",-9,0)
	var press := stage("press",0,0)
	var depot := stage("depot",9,0)
	var pv := stage("solar",-8,-23)
	var bank := stage("battery",-2,-23)
	var relay := stage("mast",2,-23)
	stage("purifier",-7,18)
	stage("electrolyser",2,18)
	stage("thermal",11,18)
	join_bus(pv,bank)
	join_bus(bank,relay)
	join_bus(relay,press)
	join_bus(press,miner)
	join_bus(press,depot)
	join_bus(press,plants.electrolyser)
	join_bus(plants.purifier,plants.electrolyser)
	join_bus(plants.electrolyser,plants.thermal)
	var ha := span("digger","press","ore")
	span("press","depot","frame")
	span("purifier","electrolyser","water")
	check(not Way.plan(stands.press,stands.press,field).ok,"Same station")
	check(not Way.plan(stands.depot,stands.press,field).ok,"Reverse direction")
	check(press.hinge.Platen.position.y < press.rest.Platen.y-.45,"Die throw")
	check(depot.hinge.StockFrontLeft.visible and not depot.hinge.StockRearLeft.visible,"Partial warehouse")
	check(bank.hinge.Charge4.visible and not bank.hinge.Charge5.visible,"Partial bank")
	check(press.lamp!=miner.lamp,"Per-machine pilot lights")
	origin.add_child(carrier)
	carrier.make(prefs.quality())
	carrier.position=base+Vector3(11.,0,-13.)
	carrier.set_lights(true)
	carrier.set_cargo(7,9)
	carrier.set_travel(17.3,0.,PackedFloat32Array())
	carrier.set_work_lights(true)
	var first := carrier.slot_transform(4)
	carrier.set_transfer(1,1.,1.)
	var second := carrier.slot_transform(4)
	check(absf(second.origin.x-first.origin.x-3.692)<.005,"Full slide")
	carrier.set_tether(depot.socket("DataPort"),1.)
	await tick(4)
	await shot("line",Vector3(12,6.39,-17.3),Vector3(1.8,1.45,0),40.)
	await shot("miner",Vector3(-3.46,2.36,-7.5),Vector3(-8.3,2.07,-.28),40.)
	await shot("die",Vector3(-3.38,2.45,-5.35),Vector3(-.77,1.94,-.65),43.)
	await shot("gauge",Vector3(-5,1.8,-3.),Vector3(-4.4,1.36,.18),43.)
	await shot("depot",Vector3(3.4,2.85,-5.2),Vector3(8.2,1.62,-.44),38.)
	await shot("works",Vector3(7.,4.25,-33),Vector3(-2.51,2.46,-23),40.)
	await shot("cells",Vector3(-4.1,2.4,-30.),Vector3(-8,2.25,-23),40.)
	await shot("plug",Vector3(-6.98,1.15,-26.2),Vector3(-8.37,.91,-24.88),41.)
	await shot("volatile",Vector3(15,6.3,.86),Vector3(4,2.19,18.),42.)
	await shot("heat",Vector3(15,2.,10.),Vector3(11,2.69,18.),47.)
	await shot("haul",Vector3(2.,3.32,-24.),Vector3(11.5,1.78,-12.85),29.5)
	await shot("tray",Vector3(20.,4.13,-17.),Vector3(12.9,1.69,-13.35),40.)
	carrier.set_transfer(1,0.,1.)
	carrier.stow_tether()
	pv.set_unfolded(.23)
	relay.set_unfolded(.17)
	bank.set_unfolded(.24)
	press.sample(0.,0.,false,0.,"starved")
	miner.sample(0.,0.,false,0.,"fault")
	check(not press.hinge.PressHeat.visible and not press.heat.visible,"Cold idle")
	for circuit in press.circuits:
		check(not circuit.part.get_active_material(circuit.surface).emission_enabled,"Power isolation")
	if ha: ha.carriers[0].load_carrier("")
	await shot("folded",Vector3(7.,4.25,-33),Vector3(-2.51,2.46,-23),40.)
	await shot("no_power",Vector3(-3.38,2.45,-5.35),Vector3(-.77,1.94,-.65),43.)
	press.sample(2.2,.5,true,.35,"live")
	for circuit in press.circuits:
		check(circuit.part.get_active_material(circuit.surface).emission_enabled,"Restored emission")
	print("Works stage. Checks ",checks,"  Errors ",failed)
	quit(int(failed>0))
