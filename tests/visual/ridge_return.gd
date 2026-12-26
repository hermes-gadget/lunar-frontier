extends "res://tests/visual/ridge_mine.gd"
## Turn on the broad saddle. Follow the earlier wheel tracks back into
## town from the south so we never cross the live quarry or truck lanes.


func leave_ridge() -> void:
	if not game.pilot.driving:
		await board()
	if failed:return
	var start:Vector3=rover.position
	var stopping:=false
	var turn:=0.
	var ahead:=Vector2(.97,.22).normalized()
	for i in 1190:
		var speed:float=rover.speed_mps
		var heading:=Vector2(-rover.basis.z.x,-rover.basis.z.z).normalized()
		var error:=heading.angle_to(ahead)
		if rover.position.distance_to(start)>7. or absf(turn)>.1:
			if absf(error)<.41:stopping=true
			if not stopping:turn=-1.
		axis(JOY_AXIS_LEFT_X,0. if stopping else turn)
		axis(JOY_AXIS_TRIGGER_LEFT,0. if stopping else clampf((2.4-speed)*.75+.19,.16,1.))
		brake(stopping or speed>2.69)
		if i%150==0:print("Turning on saddle ",rover.position,"  ",heading,"  diff ",error)
		if stopping and speed<.14:break
		await tick(2)
	release()
	check(stopping,"Face the road east")
	await tick(43)
	capture("turn")
	if not failed:await save_session()


func reverse_pass() -> PackedVector2Array:
	var bend:=PackedVector2Array([Vector2(rover.position.x,rover.position.z)])
	var from:=ridge_route()
	for i in range(from.size()-2,-1,-1):
		# Stay on the southern shoulder beside the Tern road. A different
		# sunset can put an outbound hauler on the shared track.
		match from[i]:
			Vector2(-527,-577):bend.append(Vector2(-535,-565))
			Vector2(-454,-499):
				bend.append(Vector2(-504,-524))
				bend.append(Vector2(-481,-507))
				# The loaded rover can meet the outbound truck at the bend
				# near (-451, -468). Keep its wheels clear of both lanes.
				bend.append(Vector2(-461,-468))
			Vector2(-416,-439):bend.append(Vector2(-433,-432))
			_:bend.append(from[i])
	return bend


func deposit_rock() -> void:
	var y=game.yard
	if game.pilot.driving:
		tap(KEY_E)
		await tick(42)
	print("Leave truck ",game.actor.position,"   ",rover.position)
	if game.pilot.driving:
		fail("Exit after the return")
		return
	if game.actor.position.z> -26.:await head_to(-4.,-27.)
	if not failed and game.actor.position.distance_to(game.field.ground(Vector2(-6.,-28.)))>1.:await head_to(-6.,-28.)
	if failed:return
	if not await inspect_near(shop):return
	if y.units[shop].level<2:
		if not await on_row("boost"):return
		await tick(131)
		print("Expansion ",y.units[shop].level," ",game.terminal.message," frames ",game.frames)
		check(y.units[shop].level==2,"Expand the crowded store to 144")
		capture("expand")
	if game.pilot.service.station!=shop:
		if not await on_row("rover:1"):return
		await tick(18)
	await truck_mode()
	if not await on_row("put:basalt"):return
	check(not y.truck.has("basalt"),"Bring basalt across the threshold")
	print("Depot message ",game.terminal.message)
	capture("basalt_received")
	await dismiss()
	await save_session()
	await align_yard()
	if not failed:await save_session()
	current()
	forecast()


func ride_east() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await reach_switchback()
	if failed or not game:return
	var y=game.yard
	if rover.position.distance_to(y.units[shop].position)>28.:
		if -rover.basis.z.x<.3:await leave_ridge()
		if failed:return
		if not await drive(reverse_pass(),"ridge_return",440):return
		print("Return with ",y.truck,"  odometer ",game.chart.kilometres,"  charge ",game.pilot.charge)
		await save_session()
	if y.truck.has("basalt"):await deposit_rock()


func _run() -> void:
	await ride_east()
	print("First delivery from Switchback. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
