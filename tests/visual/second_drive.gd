extends "res://tests/visual/long_road.gd"
## The first crossing left a bank full enough to finish the miner's ten
## loads. Travel again, establish grid power and return with real feed.


func align_yard() -> void:
	for u:Dictionary in game.yard.units.values():
		if u.kind!="solar" or u.position.length()>214.:continue
		await align(u.id)
		if failed:return


func kit_run() -> void:
	await align_yard()
	if failed:return
	await skip(180)
	current()
	check(game.yard.units[press].stock.get("frame",0)>=6,"Press refilled during road production")
	for p:Vector2 in [Vector2(11.95,-5.),Vector2(11.95,-24.)]:
		if not failed:await head_to(p.x,p.y)
	if failed:return
	await quarry_frames()
	if failed:return
	await from_quarry()
	check(game.frames>=8,"Have frame stock")
	await head_to(11.95,-24.)
	if failed:return
	# Add short-term power to cover the rise in load while the pilot is
	# away. No requirement for the frame line to remain online during an EVA.
	var new_bank:=await build("battery",8.,-22.,"store_power")
	if not new_bank:return
	await head_to(17.,-24.)
	await head_to(23.,-22.)
	if failed:return
	await align_yard()
	current()
	forecast()
	print("To truck ",rover.art.entry.global_position,"  forward ",-rover.basis.z)
	await board()
	if failed:return
	await save_session()


func freight_lane() -> PackedVector2Array:
	# Round the lab and clear the nose of the operating quarry miner.
	var way:=PackedVector2Array([
		Vector2(23.5,-10.),Vector2(24.75,1.),Vector2(24.75,15.),Vector2(23.,22.),
		Vector2(18.,26.),Vector2(10.,27.),Vector2(-4.,26.),Vector2(-12.,24.),
		Vector2(-16.,18.),Vector2(-17.,9.),Vector2(-17.,-5.),Vector2(-18.,-13.),
		Vector2(-23.,-22.),Vector2(-31.,-32.),Vector2(-46.,-43.),Vector2(-53.,-49.),
		Vector2(-59.,-58.),Vector2(-65.,-71.),Vector2(-79.,-86.)])
	var rest:=ice_points()
	for i in range(6,rest.size()-1):way.append(rest[i])
	way.append(Vector2(-564.,-678.))
	way.append(Vector2(-576.,-690.))
	way.append(Vector2(-582.,-696.))
	return way


func out_again() -> void:
	if not game.pilot.driving:await kit_run()
	if failed:return
	if "--kit-only" in OS.get_cmdline_user_args():return
	if not await drive(freight_lane(),"icebound",297):return
	tap(KEY_E)
	await tick(48)
	check(not game.pilot.driving,"Dismount at ice")
	print("Landed ",game.actor.position," charge ",game.pilot.charge," battery ",game.yard.units[cold_bank].energy," kit ",game.frames)
	current()
	capture("arrival")
	await save_session()


func mount() -> void:
	await road_state()
	if failed:return
	if not lab:await third_room()
	if failed:return
	if rover.position.distance_to(game.field.site("Cold Cut"))>90.:await out_again()


func _run() -> void:
	await mount()
	print("Second voyage to Cold Cut. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
