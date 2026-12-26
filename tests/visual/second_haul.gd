extends "res://tests/visual/power_line.gd"
## Reverse out between the loading stops under joystick control. No
## teleport or recovery is used to start a recorded freight journey.


func reverse_out() -> bool:
	var start:Vector3=rover.position
	if not game.pilot.driving:
		await head_to(-585.,-696.)
		if not failed:await board()
	if not game.pilot.driving or failed:return false
	var stopping:=false
	for i in 900:
		var speed:float=rover.speed_mps
		var angle:float=Vector2(-rover.basis.z.x,-rover.basis.z.z).angle_to(Vector2(.55,.84))
		var turn:float=0. if rover.position.distance_to(start)<10. else clampf(-angle*1.6,-1.,1.)
		if i%90==0:
			print("Reverse ",rover.position," steer ",turn,"  ",speed," m/s   error ",angle)
		if i>150 and absf(angle)<.14:stopping=true
		axis(JOY_AXIS_LEFT_X,0. if stopping else turn)
		axis(JOY_AXIS_TRIGGER_LEFT,0. if stopping else clampf((2.14-speed)*.7+.21,.16,1.))
		brake(stopping or speed>2.49)
		if stopping and speed<.14:break
		await tick(2)
	release()
	check(stopping,"Turn clear of the depot")
	await tick(25)
	capture("turned")
	return not failed


func from_depot() -> PackedVector2Array:
	var track:=PackedVector2Array([Vector2(rover.position.x,rover.position.z),Vector2(-559.,-678.)])
	var road:=freight_lane()
	for i in range(road.size()-4,11,-1):track.append(road[i])
	track.append(Vector2(-15.,-26.))
	track.append(Vector2(-10.,-26.))
	return track


func resupply() -> void:
	if not await reverse_out():return
	if not await drive(from_depot(),"loaded_ice",320):return
	current()
	check(game.yard.truck.get("ice",0)==10,"Return the full second load")
	tap(KEY_E)
	await tick(44)
	print("Dismount ",game.actor.position,"  truck ",rover.position,"  depot ",game.yard.units[shop].position)
	if not await inspect_near(shop):return
	await truck_mode()
	if not await on_row("put:ice"):return
	check(not game.yard.truck.has("ice"),"Ice supplied")
	capture("turnaround")
	await dismiss()
	if not await inspect_near(shop):return
	if not await on_row("rover:1"):return
	await tick(31)
	check(game.pilot.service.station==shop,"Rover tied in before shade")
	current()
	forecast()
	capture("supply")
	await dismiss()
	await save_session()


func near_bench() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await at_cut()
	if failed:return
	if rover.position.distance_to(game.field.site("Cold Cut"))<90.:await resupply()


func _run() -> void:
	await near_bench()
	print("Return from mine with power trunk. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
