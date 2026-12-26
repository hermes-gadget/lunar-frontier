extends "res://tests/visual/descent.gd"
## Reproduce the difference between the route end, the driver's seat and
## the tailgate service radius. This uses a loaded Kestrel and a real depot.


func approach() -> void:
	var y=game.yard
	var depot:int=y.construct("depot",Vector3(26.,0.,2.),0.)
	check(depot>0,"Install a freight stop")
	if failed:return
	await position_rig(Vector2(26.,16.),0.,true)
	if failed:return
	var chart=game.chart
	var at:Vector3=y.units[depot].position
	chart.set_marker("Harbor depot",at,depot,false)
	await tick(10)
	var d:float=rover.position.distance_to(at)
	check(game.visor.nav and "walk" not in game.visor.hint.to_lower(),"Seated pilot always has navigation")
	check(d>12. and d<16.,"Start just outside the cargo radius")
	check(is_equal_approx(chart.dock_distance(),d),"The approach uses true bay distance")
	capture("approach")
	game.terminal.open(depot,game.terminal.TAB_STOCK)
	await tick(8)
	check(not game.terminal.truck and is_equal_approx(game.terminal.transfer_distance(),game.actor.position.distance_to(at)),"Pack uses suit origin")
	capture("pack_range")
	tap(KEY_X)
	await tick(6)
	check(game.terminal.truck and is_equal_approx(game.terminal.transfer_distance(),chart.dock_distance()),"Switching holds gives the same distance as the visor")
	capture("deck_range")
	tap(KEY_ESCAPE)
	await tick(8)
	chart.set_marker("Pinned point",at,0,false)
	check(not is_finite(chart.dock_distance()),"Ordinary point has no transfer radius")
	await position_rig(Vector2(26.,12.9),0.,true)
	chart.set_marker("Harbor depot",at,depot,false)
	check(chart.dock_distance()<=y.DOCK_RADIUS,"Second stop is within transfer radius")
	await tick(12)
	check(chart.waypoint=="","Arriving inside the loading zone clears the stop")
	game.terminal.open(depot,game.terminal.TAB_STOCK)
	await tick(8)
	tap(KEY_X)
	await tick(6)
	check(game.terminal.truck and game.terminal.transfer_distance()<=y.DOCK_RADIUS,"Kestrel can unload here")
	capture("ready")
	tap(KEY_ESCAPE)
	await tick(10)


## The 5.3 m Rift block west of the landing bench has a steep southern face.
func pinned() -> void:
	await position_rig(Vector2(-31.5,23.1),0.,true)
	if failed:return
	if not rover.low_range:tap(KEY_SHIFT)
	await tick(9)
	key(KEY_W,true)
	var found:=false
	var contact:=0
	for i in 175:
		await tick(3)
		if rover.blocked_by_rock>0.:contact+=1
		for m:Dictionary in game.visor.messages:
			if "Boulder ahead" in m.note:
				check("Reverse" in m.note and "Dismantle" in m.note,"Driver gets both ways out")
				found=true
				break
		if found:break
	key(KEY_W,false)
	print("Rock contact ",contact," samples at ",rover.position," speed ",rover.speed_mps)
	check(found and contact>0,"Actual rock pin triggers a warning")
	if failed:return
	await tick(5)
	capture("blocked")
	var from:Vector3=rover.position
	key(KEY_S,true)
	await tick(192)
	key(KEY_S,false)
	check(rover.position.z>from.z+1. and rover.blocked_by_rock==0.,"Backing away frees the chassis")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if game:
		rover=game.pilot.rover
		await approach()
		if not failed:await pinned()
	print("Depot approach. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
