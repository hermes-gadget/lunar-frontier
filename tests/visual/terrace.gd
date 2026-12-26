extends "res://tests/visual/workshop.gd"
## Isolated fit: start at the terrace in an unlimited sandbox. The preparation
## fixture supplies charged batteries and changes sites between the two tests.
## Select each building and walk every ramp, doorway and platform with input.
const Site:=preload("res://scripts/sim/flight_range.gd")
var site_id:=0
var room:=0
var platform
var shelter


func power(id:int) -> void:
	var y=game.yard
	var u:Dictionary=y.units[id]
	var socket:Vector3=y.Catalog.power_point(u)
	for d:int in range(8,26,2):
		for direction:int in 12:
			var at:=socket+Vector3.FORWARD.rotated(Vector3.UP,direction*TAU/12.)*d
			var local:=Vector3(at-u.position).rotated(Vector3.UP,-u.yaw)
			if absf(local.x)<7.5 or local.z< -6.:continue
			if not y.preview("battery",at,0.).ok:continue
			var id2:int=y.construct("battery",at,0.)
			if id2<0:continue
			var edge:int=y.wire(id,id2)
			if edge<0:continue
			y.units[id2].energy=.6
			await tick(180)
			print("Power supply ",y.units[id2].position," for ",id," ",u.powered,"  ",u.flow," kW")
			return
	fail("No clear grade for power supply")


func walk_local(rig:Node3D,x:float,z:float,floor_y:float) -> void:
	var target:=rig.to_global(Vector3(x,floor_y,z))
	await walk_to(target)
	var at:=rig.to_local(game.actor.position)
	var gap:=at.distance_to(Vector3(x,floor_y,z))
	print("Enter ",Vector2(x,z),"  ",at," gap ",gap,"   ",game.camp.zone,"  ",game.camp.door_status)
	check(gap<.67,"Reach the deck at %.2f, %.2f"%[x,z])


func l01() -> void:
	var p:=game.field.site(Site.SITE) as Vector3
	game.actor.warp(game.field.ground(Vector2(p.x-5.,p.z-24.))+Vector3.UP*.15)
	await tick(90)
	site_id=await build("launch",p.x,p.z,"site_apron")
	if failed:return
	platform=game.camp.rigs[site_id]
	var u:Dictionary=game.yard.units[site_id]
	check(platform.shapes.size()==33 and platform.tanker.built.Keel,"Apron physics and keel")
	check(platform.socket("PowerPort").distance_to(game.yard.Catalog.power_point(u))<.002,"L01 power lead")
	check(platform.socket("OperatorPanel").distance_to(game.yard.Catalog.panel(u))<.002,"Unloading controls")
	await face(platform.socket("TankerAim"))
	await tick(311)
	capture("apron_rising")
	await tick(442)
	await power(site_id)
	if failed:return
	check(u.powered and not platform.tanker.built.Engine,"Charged bare apron")
	capture("apron_front")
	await walk_local(platform,-8.75,-10.82,.045)
	if failed:return
	await face(platform.socket("StepOut")+Vector3.UP*.75)
	capture("steps")
	await walk_local(platform,-3.17,-10.82,.9)
	if failed:return
	await walk_local(platform,-3.17,-9.15,.9)
	if failed:return
	await walk_local(platform,-5.83,-9.22,.9)
	if failed:return
	await face(platform.socket("OperatorPanel"))
	capture("desk")
	check(game.target==site_id,"Use the panel from the inspection deck")
	if failed:return
	tap(KEY_E)
	await tick(5)
	check(game.panel==game.terminal and not game.terminal.remote,"Local L01 terminal")
	capture("apron_terminal")
	await dismiss()
	await face(platform.socket("TankerAim"))
	capture("bare_keel")


func g01(which:int) -> void:
	var y=game.yard
	var hints:=Site.hints(y,site_id)
	if hints.is_empty():
		fail("No valid gallery positions")
		return
	var p:Vector3=hints[which%hints.size()].position
	var angle:=Site.bearing(p,platform.position)
	var outside:=p+Vector3.FORWARD.rotated(Vector3.UP,angle)*16.
	game.actor.warp(y.field.ground(Vector2(outside.x,outside.z))+Vector3.UP*.13)
	await tick(90)
	room=await build("gallery",p.x,p.z,"site_gallery")
	if failed:return
	shelter=game.camp.rigs[room]
	var u:Dictionary=y.units[room]
	check(shelter.shapes.size()==51,"Shell, furniture and moving solids")
	check(shelter.socket("PowerPort").distance_to(y.Catalog.power_point(u))<.002,"G01 power lead")
	check(shelter.socket("OperatorPanel").distance_to(y.Catalog.panel(u))<.002,"Flight controls")
	await face(shelter.socket("OuterEntry")+Vector3.UP*1.3)
	await tick(459)
	await power(room)
	await tick(731)
	if failed:return
	check(u.pressure>.99 and u.powered,"Pressurise the shelter")
	capture("gallery_front")
	await walk_local(shelter,0.,-7.27,0.)
	if failed:return
	await walk_local(shelter,0.,-2.14,.64)
	if failed:return
	check(game.camp.zone=="airlock","Inside G01 lock")
	capture("entry")
	await tick(194)
	check(u.lock.outer==0. and u.lock.inner>.9,"Only inner hatch released")
	if failed:return
	await walk_local(shelter,0.,.19,.64)
	if failed:return
	await face(shelter.socket("ScopeEye"))
	capture("gallery_inside")
	check(game.camp.zone=="gallery" and game.camp.cabin==room,"Identify gallery")
	if failed:return
	await walk_local(shelter,0.,2.72,.64)
	if failed:return
	await face(platform.socket("TankerAim"))
	capture("sight")
	check(game.scope_ready,"Telescope aim prompt")
	if failed:return
	button(MOUSE_BUTTON_LEFT,true)
	await tick(31)
	print("Eyepiece ",game.camera.fov,"  gap ",game.camera.position.distance_to(shelter.sight_camera.origin))
	check(game.scope_view>.99 and game.camera.fov<8.,"Range finder zoom")
	check((-game.camera.basis.z).dot(game.camera.position.direction_to(platform.socket("TankerAim")))>.99999,"On target")
	capture("through_scope")
	button(MOUSE_BUTTON_LEFT,false)
	await tick(21)
	check(game.scope_view<.01,"Leave the optic")
	if failed:return
	await face(shelter.socket("OperatorPanel"))
	check(game.target==room,"Pick G01")
	if failed:return
	pad(JOY_BUTTON_X)
	await tick(6)
	check(game.panel==game.terminal and not game.terminal.remote,"Local observation controls")
	capture("scope_terminal")
	await dismiss()
	await face(shelter.socket("CutoffPanel"))
	capture("hold_panel")
	await walk_local(shelter,0.,-2.31,.64)
	if failed:return
	await tick(193)
	check(u.lock.outer>.9 and u.lock.inner==0.,"Lock recovered")
	await walk_local(shelter,0.,-7.24,0.)
	check(game.camp.zone=="","Return to vacuum")
	capture("outside")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	await walk_to(game.arrival.TOE)
	check(game.arrival.visited,"Leave the landing ramp")
	if not failed:await l01()
	if not failed:
		var index_of:=0
		for arg:String in OS.get_cmdline_user_args():
			if arg.begins_with("--shelf="):index_of=arg.get_slice("=",1).to_int()
		await g01(index_of)
	print("Two installations. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
