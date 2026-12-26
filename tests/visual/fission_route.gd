extends "res://tests/visual/lander_pickup.gd"
## Load the F40 for a second trip to Switchback. Reuse the frame
## buffer, jump the live belt and reverse out of the service lane.


func reach_quarry(required:=21) -> void:
	if game.actor.position.x> -17.:
		await head_to(-6.,-29.)
		if failed:return
		await face(game.field.ground(Vector2(-32.,-29.))+Vector3.UP*1.6)
		key(KEY_W,true)
		key(KEY_SHIFT,true)
		for i in 90:
			await tick(2)
			if game.actor.position.x<= -10.5:break
		print("Departure ",game.actor.position,"   ",game.actor.velocity)
		tap(KEY_SPACE)
		await tick(66)
		print("Flight ", game.actor.position,"   ",game.actor.velocity)
		capture("over_ice")
		await tick(68)
		key(KEY_W,false)
		key(KEY_SHIFT,false)
		await tick(77)
		if game.actor.position.x> -21.:
			key(KEY_W,true)
			key(KEY_SHIFT,true)
			for i in 55:
				if game.actor.velocity.x< -3.62:break
				await tick(1)
			print("Takeoff ",game.actor.position,"   ",game.actor.velocity)
			tap(KEY_SPACE)
			await tick(141)
			key(KEY_W,false)
			key(KEY_SHIFT,false)
			await tick(78)
		print("Crossing ",game.actor.position)
		check(game.actor.position.x< -23. and game.actor.is_on_floor(),"Land beyond the belt")
	if failed:return
	await head_to(-30.,-29.)
	if not failed:await head_to(-37.,-32.)
	if not failed:await head_to(-62.,-46.)
	if not failed:await head_to(-64.,-51.)
	if failed or not await inspect_near(press):return
	if not await on_row("take:frame"):return
	await dismiss()
	check(game.frames>=required,"Collect build frames for the expedition")
	print("From quarry ",game.frames,"   ",game.actor.position)
	if not failed:await save_session()


func return_to_truck() -> void:
	if game.actor.position.x< -35.:
		await head_to(-62.,-46.)
		if not failed:await head_to(-37.,-32.)
	if game.actor.position.x< -18. and not failed:await across_ice_line()
	if failed:return
	if game.actor.position.x> -13.:await head_to(-5.,-28.)
	if not failed and game.actor.position.x> -13.:await head_to(-5.,-23.)
	if not failed and game.actor.position.x<= -13.:
		await head_to(-15.,-22.)
	if not failed:await board()
	if not failed:await save_session()


func tunnel() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await field_shipment()
	if not game or failed:return
	if game.frames<21:await reach_quarry()
	if not game.pilot.driving and not failed:await return_to_truck()
	if failed:return
	var line:=ridge_route()
	if rover.position.z<16.:
		var reversing:=line.slice(0,10)
		reversing.append_array(PackedVector2Array([Vector2(26.,21.),Vector2(32.,25.),Vector2(41.,26.)]))
		if not game.pilot.chase:await _chase()
		if not await drive(reversing,"outbound",85,true):return
		await save_session()
	if not game.pilot.chase:await _chase()
	var west:=line.slice(12)
	west.insert(0,Vector2(rover.position.x,rover.position.z))
	if not await drive(west,"fission_way",450):return
	print("Arrival ",game.pilot.charge,"  frames ",game.frames,"  ",game.yard.time,"  ",rover.load_kg)
	await save_session()


func _run() -> void:
	await tunnel()
	print("Fission convoy. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
