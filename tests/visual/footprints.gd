extends "res://tests/visual/ice_road.gd"
const ArchiveCheck:=preload("res://scripts/storage/archive.gd")
## An empty, material-limited sandbox. Walk down the ramp, turn back
## towards the lander, board Kestrel and brake after one pass downrange.


func report() -> void:
	var t=game.tracks
	print("Paper ",t.level,"  boot ",t.footsteps,"  rover ",t.wheel_segments,"  H8 ",t.tern_segments,"  retained ",t.maps.resident,"  dust ",t.grains.generated,"  last ",t.maps.latest.origin)


func leave_ship() -> void:
	await boot()
	if "lf-replay-" not in OS.get_user_data_dir() or not root_app.menu.latest.is_empty():
		fail("Use a fresh lf-replay- profile")
		return
	tap(KEY_ENTER)
	await tick(4)
	tap(KEY_RIGHT)
	tap(KEY_DOWN)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	await wait_game()
	if not game:
		fail("Load material-limited sandbox")
		return
	check(game.creative and not game.unlimited,"Material-limited sandbox")
	await tick(64)
	check(game.arrival.deployed(),"Hatch and ramp already deployed")
	key(KEY_W,true)
	await tick(128)
	check(game.tracks.maps.count==0,"No soil marks on the ramp")
	await tick(342)
	key(KEY_W,false)
	await tick(47)
	print("Ramp ",game.actor.position,"  contact ",game.actor.floor_is_deck)
	report()
	check(game.tracks.footsteps>=4,"Alternating departure prints")
	check(game.tracks.wheel_segments==0,"Parked vehicle leaves no strip")
	await face(game.actor.position+Vector3.BACK*1.32)
	capture("boots")
	await face(Vector3(0.,.9,-9.))
	capture("to_ramp")
	rover=game.pilot.rover


func cross_yard() -> void:
	await walk_to(Vector3(-13.7,0.,-11.8))
	await board()
	if failed:return
	if not game.pilot.chase:tap(KEY_V)
	await tick(24)
	var before:int=game.tracks.grains.generated
	key(KEY_W,true)
	await tick(199)
	report()
	capture("roll")
	await tick(114)
	report()
	capture("treads")
	key(KEY_W,false)
	key(KEY_SPACE,true)
	await tick(69)
	report()
	capture("brake")
	check(game.tracks.grains.generated>before,"Moving wheel ejects grains")
	await tick(228)
	key(KEY_SPACE,false)
	await tick(65)
	print("Stop ",rover.position," ",rover.speed_mps)
	check(game.tracks.wheel_segments>=92,"Six independent wheel bands")
	tap(KEY_E)
	await tick(55)
	check(not game.pilot.driving,"Exit Kestrel")
	if failed:return
	var idle:int=game.tracks.wheel_segments
	var lane:Vector3=rover.position+rover.basis.z*3.9-rover.basis.x*1.55
	await walk_to(lane-rover.basis.x*1.31)
	await face(lane)
	capture("imprint")
	await face(lane+rover.basis.z*9.)
	capture("route")
	check(idle==game.tracks.wheel_segments,"No smearing on dismount")
	await tick(211)
	for batch in game.tracks.grains.batches:
		check(not batch.visible,"All grains have landed")
	report()


func reload() -> void:
	var before:PackedFloat32Array=game.tracks.maps.snapshot()
	var pose:Vector3=game.actor.position
	check(before.size()>1000,"Retain a history")
	var state:Dictionary=game.snapshot()
	check(ArchiveCheck._valid(state),"Surface record accepted")
	state.erase("imprints")
	check(ArchiveCheck._valid(state),"Accept earlier saves without tracks")
	state.imprints=PackedFloat32Array([1.,0.,3.])
	check(not ArchiveCheck._valid(state),"Reject a broken footprint record")
	tap(KEY_F5)
	await tick(4)
	key(KEY_S,true)
	await tick(45)
	key(KEY_S,false)
	tap(KEY_F9)
	await tick(4)
	tap(KEY_F9)
	await wait_game()
	check(game.actor.position.distance_to(pose)<.13,"Restore to the worn lane")
	check(game.tracks.maps.snapshot()==before,"Exact pressure history restored")
	check(game.tracks.grains.generated==0,"No airborne dust persisted")
	await tick(28)
	capture("restored")


func _run() -> void:
	await leave_ship()
	if not failed:await cross_yard()
	if not failed:await reload()
	print("Soil on foot and at the wheel. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
