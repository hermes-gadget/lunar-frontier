extends "res://tests/visual/frozen_feed.gd"
## The uphill road. The pilot begins connected to a DC circuit, turns within
## the seam and returns to the foot of the landing bench with 1,050 kg.


func home_leg() -> PackedVector2Array:
	var trail:=PackedVector2Array([
		Vector2(-578.7,-698.4),Vector2(-580.,-702.),
		Vector2(-580.,-706.),Vector2(-578.,-710.),
		Vector2(-574.,-712.),Vector2(-569.,-712.),
		Vector2(-565.,-709.),Vector2(-563.,-705.),
		Vector2(-563.,-698.),Vector2(-565.,-683.),
		Vector2(-562.,-673.)])
	var north:=ice_points()
	for i in range(north.size()-2,1,-1):trail.append(north[i])
	trail.append(Vector2(-23.,-28.))
	trail.append(Vector2(-11.,-25.))
	return trail


func bring_home() -> void:
	await resume_site()
	if failed:return
	if not game.pilot.driving:await collect_ice()
	if failed:return
	var mass:float=rover.load_kg
	check(mass==1050. and game.yard.truck.get("ice",0)==10,"Preserve loaded deck on return")
	print("Service at departure ",game.pilot.service.station," in ",game.pilot.service.mode)
	if not await drive(home_leg(),"return",320):return
	check(game.pilot.service.station==0 and not is_instance_valid(game.services.reel),"Withdraw reel before leaving")
	check(game.chart.kilometres>1.81,"Return odometer")
	check(rover.load_kg==mass and game.yard.truck.get("ice",0)==10,"Ice retained")
	print("Outpost ",game.yard.units[ice_miner].stock," cell ",game.yard.units[cold_bank].energy," home arrays ",game.yard.units[array_a].sun_kw)
	tap(KEY_E)
	await tick(45)
	check(not game.pilot.driving and game.pilot.rover.position.distance_to(game.yard.units[depot].position)<12.,"Park for transfer")
	print("Dismount ",game.actor.position,"  rover ",rover.position,"  port ",game.yard.units[depot].position)
	await focus(depot)
	capture("back_at_base")
	await save_session()


func _run() -> void:
	await bring_home()
	print("Ice haul uphill. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
