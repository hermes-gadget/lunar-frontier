extends "res://tests/visual/south_gate.gd"
## Resume an actual visit to one of the three surveyed regions. All motion,
## scanning, construction and cargo recovery go through normal player input.
const Logbook:=preload("res://scripts/sim/polar_archive.gd")
var key_id:=""
var find:Node3D


func leg(point:Vector2) -> void:
	if failed:return
	var at:=Vector2(game.actor.position.x,game.actor.position.z)
	if at.distance_to(point)<1.:return
	var n:=ceili(at.distance_to(point)/31.)
	for i in range(1,n+1):
		var p:=at.lerp(point,float(i)/n)
		var target:Vector3=game.field.ground(p)
		await face(target+Vector3.UP*1.62)
		key(KEY_SHIFT,true)
		key(KEY_W,true)
		var best:=INF
		for j in 330:
			await tick(2)
			var actor=game.actor
			var remaining:=Vector2(actor.position.x,actor.position.z).distance_to(p)
			if remaining<.11+actor.velocity.length_squared()/12.8 or remaining>best+.5:break
			best=minf(remaining,best)
			# A loose side slope can knock a straight sprint a metre off its
			# original bearing. Readjust from the live eye on each ascent.
			if j%12==11 and remaining>3.:await face(target+Vector3.UP*1.62)
		key(KEY_W,false)
		key(KEY_SHIFT,false)
		await tick(53)
		print("Crossing ",target," reached ",game.actor.position)
		check(game.actor.position.distance_to(target)<2.8,"Reach waypoint %v"%p)
		if failed:return


func approach() -> void:
	if game.pilot.driving:
		tap(KEY_E)
		await tick(36)
	if not game.lamp.visible:
		tap(KEY_F)
		await tick(4)
	print("On foot ",game.actor.position," stock ",game.frames," bay ",game.pilot.rover.position)
	for i in 180:
		if game.relics.nearby!="":break
		await tick(2)
	key_id=game.relics.nearby
	check(not key_id.is_empty(),"Receive a signal on the near approach")
	if failed:return
	find=game.relics.instances[key_id]
	var site:=Logbook.site(key_id)
	var stand:Vector3=find.socket("Stand")
	print("Signal ",key_id,"  stand ",stand,"  cabinet ",find.socket("Recorder"))
	if game.actor.position.distance_to(stand)>15.:
		await face(find.socket("Indicator"))
		tap(KEY_G)
		await tick(7)
		check(game.chart.waypoint==game.relics.label(key_id),"Pulse marks the distant recorder")
		capture("beacon")
		tap(KEY_M)
		await tick(15)
		check(game.panel==game.atlas and game.atlas._list[game.atlas.selected].label==game.chart.waypoint,"Select discovered site in map")
		var pos:int=game.atlas.selected-game.atlas._first
		check(pos>=0 and pos<9 and not game.atlas._cursor_free,"Show selected recorder in the visible list")
		capture("signal")
		pad(JOY_BUTTON_B)
		await tick(9)
		if failed:return
		match key_id:
			"hopper":
				await leg(Vector2(-569.,-689.))
				await leg(Vector2(-535.47,-641.25))
			"array":
				await leg(Vector2(-1200.49,-412.09))
			"crawler":
				await leg(Vector2(-1819.01,1674.87))
		var walk:=Vector2(game.actor.position.x,game.actor.position.z)
		await leg(site.stand.move_toward(walk,10.))
		if failed:return
	await face(find.socket("Survey"))
	capture("archive")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(69)
	check(game.yard.archives.logbook[key_id]==Logbook.SCANNED,"Scan within 18 m")
	if failed:return
	await save_session()
	var door:Vector2=site.stand
	await leg(door)
	if failed:return
	await walk_to(stand)
	await face(find.socket("Recorder"))
	await tick(6)
	print("At the recorder ",game.actor.position,"  window ",game.visor.offer)
	capture("grip")
	check(game.relics.focus==key_id,"Can reach the recorder on foot")
	if not failed:await save_session()


func return_sample() -> void:
	var y=game.yard
	var prior:int=y.field_spares()
	pad(JOY_BUTTON_X)
	await tick(22)
	capture("cassette")
	await tick(101)
	check(y.archives.ready(key_id) and y.field_spares()==prior+1,"Recover a spare")
	check(y.research_lock(Logbook.SITES[key_id].route)=="","Alternative available")
	check(game.chart.waypoint=="","Release completed waypoint")
	if failed:return
	tap(KEY_E)
	await tick(20)
	check(y.field_spares()==prior+1,"Inspect without repeating the reward")
	capture("field_log")
	await save_session()
	var record:Dictionary=root_app.archive.read("quick")
	check(record.state.yard.archives[key_id]==Logbook.RECOVERED,"Archive state retained")
	print("Recovered ",key_id," at ",game.actor.position,"   ",game.yard.time,"   frames ",game.frames)


func _run() -> void:
	if "--resume" in OS.get_cmdline_user_args():await start_ice()
	else:await reach_ice()
	if not failed:await approach()
	if not failed:await return_sample()
	print("Survey recorder. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
