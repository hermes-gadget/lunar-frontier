extends "res://tests/visual/third_order.gd"
## Wait through the local eclipse under pressure, then bring Kestrel out
## for the dry, westbound traverse to Switchback Pass.


func shift_change() -> void:
	var y=game.yard
	if game.camp.cabin!=home:
		for p in [Vector2(43.,-30.),Vector2(30.,-25.),Vector2(17.,-24.)]:
			if not failed:await head_to(p.x,p.y)
		if failed:return
		await walk_to(Vector3(17.,.9,-8.))
		check(game.camp.cabin==home,"Crew refuge during the eclipse")
		if failed:return
		capture("refuge")
		await save_session()
	current()
	forecast()
	if y.time<5648.:
		await skip(60)
		for i in 16:
			if y.time>=5648. or failed:break
			await skip(60)
	if failed:return
	if y.grid.bus_for(shop).solar<3.:
		await dawn()
		if not failed and y.grid.bus_for(shop).solar<3.:await dawn()
	await save_session()
	print("Switchback readiness ",game.frames," frames  ",game.provisions.status(),"  rover ",rover.position,"  forward ",-rover.basis.z)
	current()
	forecast()


func clear_depot() -> void:
	var y=game.yard
	if game.camp.cabin==home:
		await skip(60)
		print("Next watch ",game.provisions.status(),"  ",game.provisions.stock,"  charge ",game.pilot.charge)
		await walk_to(Vector3(17.,.4,-23.))
		if not failed:await head_to(3.,-26.)
		if not failed:await head_to(-3.,-27.)
		if not failed:await head_to(-6.,-28.)
		if failed:return
	if y.units[shop].stock.get("frame",0):
		if not await inspect_near(shop):return
		tap(KEY_X)
		await tick(4)
		if not await on_row("take:frame"):return
		capture("make_room")
		print("New frames ",game.frames,"  ",game.terminal.message)
		await dismiss()
		await save_session()
	check(game.frames>=15,"Recover the idle press output")
	if failed:return
	var entry:Vector3=rover.art.entry.global_position
	print("Doorway ",entry," from ",game.actor.position)
	current()
	# A faster park points the nose further east. Approach from the
	# port side to avoid sliding along the front tyre into the yard.
	var flank:Vector3=entry-rover.basis.x*1.42
	var relative:Vector3=game.actor.position-rover.position
	if relative.dot(rover.basis.x)>-1.8:
		var around:Vector3=rover.position-rover.basis.z*4.86-rover.basis.x*2.95
		await head_to(around.x,around.z)
		if failed:return
	await head_to(flank.x,flank.z)
	if not failed:await board()


func westbound() -> void:
	await need_fibre()
	if failed or not game:return
	if rover.position.distance_to(game.field.site("Switchback Pass"))<48.:return
	if not game.pilot.driving and game.yard.time<6300.:await shift_change()
	if not game.pilot.driving and not failed:await clear_depot()


func ridge_route() -> PackedVector2Array:
	# Keep well south of the operating Tern. Turn west once past the lab,
	# then follow the contour above Cold Cut to the pass.
	return PackedVector2Array([
		Vector2(-10.,-25.),Vector2(-7.,-27.),Vector2(-3.,-27.),Vector2(6.,-26.),Vector2(15.,-26.),
		Vector2(21.,-23.),Vector2(24.,-17.),Vector2(23.5,-10.),Vector2(24.75,1.),Vector2(24.75,15.),
		Vector2(23.,22.),Vector2(18.,26.),Vector2(10.,27.),Vector2(-13.,25.),Vector2(-27.,21.),
		Vector2(-54.,-2.),Vector2(-78.,-28.),Vector2(-102.,-56.),Vector2(-125.,-83.),
		Vector2(-176.,-134.),Vector2(-251.,-210.),Vector2(-350.,-312.),Vector2(-385.,-375.),
		Vector2(-416.,-439.),Vector2(-454.,-499.),Vector2(-527.,-577.),Vector2(-598.,-587.),
		Vector2(-634.,-588.),Vector2(-765.,-530.),Vector2(-798.,-519.),Vector2(-899.,-471.),
		Vector2(-961.,-447.),Vector2(-994.,-435.),Vector2(-1064.,-450.),Vector2(-1132.,-472.),
		Vector2(-1172.,-480.)])


func start_pass() -> void:
	await westbound()
	if not game or failed:return
	if rover.position.distance_to(game.field.site("Switchback Pass"))<35.:return
	if not await drive(ridge_route(),"ridge",405):return
	print("Westbound odometer ",game.chart.kilometres," charge ",game.pilot.charge," at ",game.yard.time)
	await save_session()


func _run() -> void:
	await start_pass()
	print("Prepare for the basalt traverse. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
