extends "res://tests/visual/finish_line.gd"
## Direct sandbox assembly for controlled comparisons. Gameplay and pressure
## tests run in separate input replays.
const Model:=preload("res://scripts/structures/plant.gd")
const Grid:=preload("res://scripts/sim/grid.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
var anchor:=0
var lander:=0
var a_pole:=0
var b_pole:=0
var stack:=0
var breaker:=0


func frame(id:int,offset:Vector3,aim:Vector3,key:String,angle:=57.) -> void:
	var p:Vector3=game.yard.units[id].position
	game.visor.hide()
	var camera:Camera3D=game.camera
	var prior:=camera.global_transform
	var fov:=camera.fov
	camera.position=p+offset
	camera.look_at(p+aim)
	camera.fov=angle
	camera.force_update_transform()
	RenderingServer.camera_set_transform(camera.get_camera_rid(),camera.global_transform)
	capture(key)
	camera.global_transform=prior
	camera.force_update_transform()
	camera.fov=fov
	game.visor.show()


func verify_reactor() -> void:
	var yard=game.yard
	var out:Dictionary=yard.units[lander]
	var formation:Model=game.camp.rigs[lander]
	var tower:Model=game.camp.rigs[a_pole]
	var battery:Model=game.camp.rigs[stack]
	for device:Model in [formation,tower,battery]:
		check(device.lamp!=null,"Lamp on "+device.name)
		check(device.hinge.has("PowerPort"),"Physical cable on "+device.name)
		check(device.body.get_child_count()>=2,"Collision proxy "+device.name)
	check(game.camp.wires[breaker].contact_a.y-tower.global_position.y>6.,"Armoured trunk reaches high terminal")
	await tick(5)
	frame(lander,Vector3(11.,4.3,-13.2),Vector3(0,2.91,0),"delivery")
	var previous:float=formation.hinge.SailRightFront.rotation.z
	check(previous>.8,"Arrives folded")
	var glow:=false
	for i in 80:
		await tick(10)
		var angle:float=formation.hinge.SailRightFront.rotation.z
		check(angle<=previous+.00001,"Smooth front deployment")
		for pair:String in Model.RADIATORS:
			var leaf:Node3D=formation.hinge["Sail"+pair]
			var tip:Node3D=formation.hinge["Heat"+pair]
			check(leaf.global_transform.is_finite() and tip.get_parent()==leaf,"Authored actuator "+pair)
		previous=angle
		if not glow and battery.hinge.StackLive.visible:
			glow=true
			frame(stack,Vector3(4.,2.84,-6.5),Vector3(0,2.38,0),"fuel")
			frame(stack,Vector3(0.,2.26,-3.64),Vector3(.21,1.91,-1.7),"gauge",47.)
		if i==39:frame(lander,Vector3(7.1,4.84,-12.38),Vector3(0,2.97,0),"unfolding")
	check(previous<.001 and glow,"Generation and motion")
	check(battery.hinge.Hydrogen04.visible and not battery.hinge.Hydrogen08.visible,"Grey out spent hydrogen")
	check(battery.hinge.Water02.visible and not battery.hinge.Water04.visible,"Indicate recovered water")
	check(out.flow>0. and out.heat>0. and formation.hinge.HeatLeftRear.visible,"Surface heat feedback")
	frame(lander,Vector3(9.6,4.39,-9.8),Vector3(0,2.7,0),"umbra")
	frame(a_pole,Vector3(2.,3.65,-8.),Vector3(0,3.52,0),"transmission")
	var inlet:float=tower.hinge.HVSwitch.rotation.z
	check(absf(inlet)<.001 and tower.hinge.FeederLive.visible,"Energised tower")
	yard.toggle(a_pole)
	await tick(22)
	var island:Dictionary=yard.grid.bus_for(b_pole)
	check(island.id!=yard.grid.bus_for(lander).id and island.generation==0.,"Trunk isolated")
	check(yard.units[b_pole].powered and island.storage_flow>0.,"Automatic pickup on the far bank")
	yard.toggle(island.banks.front().id)
	await tick(23)
	check(not yard.units[b_pole].powered,"Isolated recipient loses final reserve")
	check(tower.hinge.HVSwitch.rotation.z< -1. and not tower.hinge.FeederLive.visible,"Open breaker indicator")
	frame(a_pole,Vector3(1.37,3.99,-3.94),Vector3(.36,3.31,0),"isolate",46.)
	yard.toggle(a_pole)
	await tick(26)
	check(formation.hinge.FrontLive.visible and yard.units[b_pole].powered,"Reclose")
	check(tower.hinge.HVSwitch.rotation.z==0.,"Automatic restoration")
	var first=formation._strips
	var twin:=Model.new()
	root.add_child(twin)
	twin.make("fission","",false)
	twin.sample(0.,0.,true,.91,"live")
	check(twin._strips!=first and twin._strips.emission_energy_multiplier>first.emission_energy_multiplier,"No shared glow between cold and hot landers")
	twin.free()


func verify_catalogue() -> void:
	pad(JOY_BUTTON_Y)
	await tick(6)
	for i in 2:
		pad(JOY_BUTTON_RIGHT_SHOULDER)
		await tick(3)
	var book=game.build_book
	for entry:String in ["iris","helios","fission"]:
		for step in book.page.size():
			if book.page[book.selected]==entry:break
			pad(JOY_BUTTON_DPAD_UP)
			await tick(3)
		check(book.page[book.selected]==entry,"Power installation "+entry)
		if entry!="fission":capture(entry+"_book")
	capture("reactor_book")
	pad(JOY_BUTTON_X)
	await tick(5)
	check(game.panel==game.processes and game.processes.need==Catalog.CARDS.fission.parts,"F40 parts breakdown")
	capture("reactor_parts")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(6)
	check(game.processes.bill.batches.has("breaker") and game.processes.bill.raw.has("ore"),"Include switchgear and raw materials")
	capture("reactor_jobs")
	pad(JOY_BUTTON_B)
	await tick(4)
	check(game.build_book.visible and game.build_book.page[game.build_book.selected]=="fission","Return to same kit")
	pad(JOY_BUTTON_B)
	await tick(3)
	check(game.free_look,"Exit book")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	game.visor.compact=true
	await verify_catalogue()
	base=game.field.site("Departure Terrace")
	lander=place("fission",0,0)
	a_pole=place("pylon",-12,-4)
	b_pole=place("pylon",-25,-12)
	anchor=place("mast",-32,-12)
	stack=place("cell",12,-9)
	var rig:=place("press",21,-9)
	var battery:=place("battery",-26.,-5.)
	if not failed:
		var y=game.yard
		y.units[stack].stock={"hydrogen":17,"oxygen":11,"water":6}
		y.units[rig].stock={"ore":14}
		y.wire(lander,a_pole)
		breaker=y.wire(a_pole,b_pole)
		y.wire(b_pole,anchor)
		y.wire(b_pole,battery)
		y.wire(stack,rig)
		await eye(3.,-11.,Vector3(0,2.7,0))
		await verify_reactor()
	print("Advanced generation in the field. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
