extends "res://tests/visual/panels.gd"
## A rig inspection under load. This fixture deliberately supplies feed so
## it can exercise the same moving deck, power failure and storage repeatedly.
const Deck := preload("res://scripts/sim/turnout.gd")
const Angle := preload("res://scripts/sim/grid.gd")
var base:=Vector3.ZERO
var checks:=0


func check(condition: bool, label: String) -> void:
	checks+=1
	expect(condition,label)


func place(kind: String, x: float, z: float, yaw:=0.) -> int:
	var id: int=game.yard.construct(kind,base+Vector3(x,0,z),yaw)
	check(id>0,kind+" "+game.yard.last_error)
	return id


func eye(x: float, z: float, aim: Vector3) -> void:
	game.actor.warp(base+Vector3(x,.08,z))
	await tick(7)
	await face(base+aim)
	await tick(9)


func watch(label: String) -> void:
	# A dedicated rig camera over the open side keeps the payload visible
	# above the operator panel. Return to the player before another tick.
	var original: Transform3D=game.camera.transform
	var fov: float=game.camera.fov
	game.visor.hide()
	game.camera.position=base+Vector3(1.184,4.45,3.611)
	game.camera.look_at(base+Vector3(.076,1.436,.166))
	game.camera.fov=39.
	game.camera.force_update_transform()
	RenderingServer.camera_set_transform(game.camera.get_camera_rid(),game.camera.global_transform)
	capture(label)
	game.camera.transform=original
	game.camera.force_update_transform()
	game.camera.fov=fov
	game.visor.show()


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	game.visor.compact=true
	base=game.field.site("Departure Terrace")
	var a:=place("smelter",-10,0)
	var b:=place("junction",0,0)
	var c:=place("assembler",10,0)
	var d:=place("depot",0,10,-PI*.5)
	var bank:=place("battery",-6,-12)
	var pv:=place("solar",2,-13,Angle.face_sun(0.))
	var pv2:=place("solar",12,-13,Angle.face_sun(0.))
	if failed:
		await root_app.shutdown(1)
		return
	var yard=game.yard
	yard.units[bank].energy=.9
	for id in [a,b,c,d,pv,pv2]: check(yard.wire(bank,id)>0,"Bus links")
	for id in [a,b,c]:
		var rig=game.camp.rigs[id]
		check(rig.lamp!=null,"Power indicator "+rig.kind)
		check(rig.socket("RailRight").is_equal_approx(yard.units[id].position+Vector3(2.50,1.05,0)),"Outlet height")
		check(rig.socket("RailLeft").is_equal_approx(yard.units[id].position+Vector3(-2.50,1.05,0)),"Inlet height")
		check(rig.body.get_child_count()>=2,"Collision proxies")
	yard.choose_recipe(a,"glass")
	yard.choose_recipe(c,"collector")
	var inlet: int=yard.rail(a,b)
	var out: int=yard.rail(b,c)
	var branch: int=yard.rail(b,d)
	check(inlet>0 and out>0 and branch>0,"Rail spans")
	if failed:
		await root_app.shutdown(1)
		return
	yard.lines[branch].filter="glass"
	yard.units[a].stock={"silica":8,"glass":4}
	yard.units[c].stock={"wafer":12,"glass":5,"mesh":4}
	await eye(1.03,-4.2,Vector3(0,1.17,0))
	var loaded:=false
	var turning:=false
	var busy:=false
	var t:=0
	while t<830:
		await tick(2)
		t+=2
		var u: Dictionary=yard.units[b]
		var state: String=u.deck.get("state","")
		var carriage: Node3D=game.camp.rigs[b].get_node("Deck")
		if state!="":
			var pose:=Deck.pose(u,yard._accum)
			check(carriage.visible and carriage.transform.is_equal_approx(pose.frame),"Rendered load owns simulated position")
			check(is_equal_approx(game.camp.rigs[b].hinge.Turntable.rotation.y,pose.angle),"Deck and hardware rotation")
		if not loaded and state=="receive":
			watch("receive")
			loaded=true
		if not turning and state=="turn" and u.angle<-.58:
			watch("indexed")
			turning=true
			yard.toggle(b)
			var stopped: Transform3D=carriage.transform
			await tick(40)
			check(carriage.visible and u.deck.state=="turn","Stalled turn")
			check(carriage.transform.origin.distance_to(stopped.origin)<.05,"No displacement while stalled")
			watch("stalled")
			yard.toggle(b)
		if not busy and state=="send":
			watch("divert")
			busy=true
		if busy and yard.units[d].stock.has("glass"): break
	check(busy and loaded and turning,"Complete turnout cycle")
	check(yard.units[d].stock.get("glass",0)>0,"Delivery through C")
	await eye(-6.33,-5.,Vector3(-10,2.16,0))
	capture("furnace")
	await eye(6.96,-4.02,Vector3(10,2.1,0))
	capture("cell")
	yard.toggle(a)
	await tick(30)
	check(not game.camp.rigs[a].hinge.SmelterHeat.visible,"Cool on isolation")
	await eye(-2.42,-7.,Vector3(-5,1.91,0))
	capture("link")
	print("Finishing line and moving deck. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
