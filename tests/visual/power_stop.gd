extends "res://tests/visual/high_line.gd"
## Extend the network on the outward journey. The first pylon must be
## outside the road and able to connect to the quarry distribution line.
const MIDWAY:=Vector3(702,0,342)
var junction_east:=0


func extend_line(id:int,source:int,tag:String) -> void:
	var y=game.yard
	if y.units[id].bus==y.units[source].bus:return
	if not await inspect_near(id):return
	if not await on_row("trunk:"+str(source),false):return
	capture("reel_"+tag)
	pad(JOY_BUTTON_A)
	await tick(30)
	print("Power ",id," / ",source,"  ",y.units[id].bus,"  ",y.units[source].bus,"  ",y.grid.bus_for(id).trunk,"  ",game.terminal.message)
	check(y.units[id].bus==y.units[source].bus,"Trunk to "+str(source))
	capture("linked_"+tag)
	await dismiss()
	if not failed:await save_session()


func east_tower() -> void:
	var y=game.yard
	junction_east=y.closest("pylon",MIDWAY,60.)
	if game.pilot.driving and not junction_east:
		tap(KEY_E)
		await tick(54)
	var door:Vector3=game.actor.position
	print("Off road ",game.actor.position,"   ",y.frames,"   ",game.pilot.charge,"   ",junction_east)
	if not junction_east:
		if not game.lamp.visible:
			tap(KEY_F)
			await tick(2)
		junction_east=await build("pylon",MIDWAY.x,MIDWAY.z,"first_reel")
		if failed:return
		await tick(330)
		await head_to(698.,346.)
		if failed:return
	if y.units[junction_east].bus!=y.units[near_tower].bus:
		await extend_line(junction_east,near_tower,"east")
		if failed:return
	if not game.pilot.driving:
		# Retrace the walk to the driver’s steps at EVA running speed.
		if door.distance_to(rover.position)<5.:await head_to(door.x,door.z)
		if not failed:await board()
	if not failed:await save_session()


func east_finish() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await east_supply()
	if not game or failed:return
	if rover.position.x<1000.:await east_tower()
	if failed or "--mid" in OS.get_cmdline_user_args():return
	var path:=await pick_trail("Departure Terrace")
	if failed or "--plan" in OS.get_cmdline_user_args():return
	var track:=PackedVector2Array([Vector2(rover.position.x,rover.position.z)])
	for v in path:
		if v.x>rover.position.x+15. and v.x<1300.:track.append(v)
	track.append_array(PackedVector2Array([Vector2(1317,803),Vector2(1354,831),Vector2(1365,833)]))
	if not await drive(track,"terrestrial",360):return
	print("Apron ",rover.position,"  ",-rover.basis.z,"  ",game.pilot.charge,"  ",rover.load_kg)
	if not failed:await save_session()


func _run() -> void:
	await east_finish()
	print("Terrace approach. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
