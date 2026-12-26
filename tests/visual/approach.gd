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
	await service_lead(depot)


func service_lead(depot:int) -> void:
	await position_rig(Vector2(26.,9.6),0.,true)
	var view=game.terminal
	var service=game.yard.grid.service
	check(game.services.in_range(depot),"Reel is within reach of the socket")
	if failed:return
	# Reproduce the independently observed parked charge at Harbor.
	service.charge=11.9
	view.open(depot)
	await tick(8)
	if not await on_row("rover:2",false):return
	var charging:int=view.selected
	tap(KEY_ENTER)
	await tick(5)
	check(service.mode==service.SINK,"Keyboard requests charge")
	check("To rover" in view.rows[charging].value,"Show charging direction even at zero flow")
	check(view.message=="" and "Waiting for surplus" in view.rows[charging].note,"Explain zero flow immediately")
	check(view.selected==charging and view.rows[charging].id=="rover:0","Retract replaces Charge in place")
	if failed:return
	capture("charging")
	tap(KEY_ENTER)
	await tick(26)
	check(service.mode==service.SINK,"Quick second tap leaves the charger running")
	pad(JOY_BUTTON_A)
	await tick(25)
	check(service.mode==service.OPEN and view.rows[charging].id=="rover:2","Retracting restores Charge at the same spot")
	tap(KEY_E)
	await tick(4)
	tap(KEY_E)
	await tick(5)
	check(view.tab==view.TAB_GRID,"Inspect the power page")
	if not await on_row("rover:1",false):return
	var supplying:int=view.selected
	pad(JOY_BUTTON_A)
	await tick(25)
	check(service.mode==service.SOURCE and view.rows[supplying].id=="rover:0","Controller supplies the grid and keeps Retract in place")
	check("To grid" in view.rows[supplying].value,"Show output direction from Kestrel")
	check(view.message=="" and "Supplying the grid" in view.rows[supplying].note,"Report current supply without stale charge notice")
	capture("supplying")
	if not await on_row("rover:2",false):return
	var target:int=view.selected
	# Capacity is printed to 0.01 kWh, including the last few Wh.
	service.charge=service.CAPACITY-.001
	if captures and (selection.is_empty() or "supplying" in selection):
		var pressed:=false
		for zone:Dictionary in view.areas:
			if zone.id!="rover:2":continue
			var point:Vector2=root.get_final_transform()*(zone.rect.get_center()*view.units)
			for held in [true,false]:
				var event:=InputEventMouseButton.new()
				event.position=point
				event.global_position=point
				event.pressed=held
				event.button_index=MOUSE_BUTTON_LEFT
				Input.parse_input_event(event)
				Input.flush_buffered_events()
			pressed=true
			break
		check(pressed,"Charge has a visible pointer target")
	else:tap(KEY_ENTER)
	await tick(25)
	check(service.mode==service.SINK and view.selected==target and view.rows[target].id=="rover:0","Changing direction leaves Retract at the activated spot")
	check("Battery full" in view.rows[target].note,"Charge note agrees with the displayed capacity")
	capture("reversed")
	tap(KEY_ENTER)
	await tick(6)
	check(service.mode==service.OPEN,"Retract from the power page")
	tap(KEY_ESCAPE)
	await tick(8)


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
