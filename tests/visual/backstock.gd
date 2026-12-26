extends "res://tests/visual/pit_road.gd"
## Full shop after a long trip. Switch off the inbound conveyor, then use
## Kestrel as a cross-dock with the small depot the engineer built on arrival.
var spare_depot:=0


func pallet(id:int,line:String,tag:="") -> void:
	if failed or not await inspect_near(id):return
	await truck_mode()
	if not await on_row(line):return
	await tick(19)
	print("Moved ",line," at ",id,"  ",game.terminal.message,"  ",game.yard.truck)
	if tag:capture(tag)
	await dismiss()


func cross_dock() -> void:
	var y=game.yard
	if game.pilot.driving:
		tap(KEY_E)
		await tick(42)
	check(not game.pilot.driving,"Step out inside the yard")
	if failed:return
	spare_depot=y.closest("depot",Vector3(-3,0,-20),6.)
	check(spare_depot!=0 and spare_depot!=shop,"First depot available")
	if failed:return
	if game.actor.position.distance_to(Vector3(-4,0,-27))>1.8:await head_to(-4.,-27.)
	if failed:return
	var inbound:=0
	for id:int in y.adjacent(shop,y.lines):
		if y.lines[id].b==shop:inbound=id
	check(inbound!=0,"Inlet line")
	if failed:return
	print("At dock ",game.actor.position,"   slots ",y.Line.room(y.units[shop],"ice"))
	if not await inspect_near(shop):return
	pad(JOY_BUTTON_LEFT_SHOULDER)
	await tick(5)
	if y.lines[inbound].enabled:
		if not await on_row("toggle:"+str(inbound)):return
		check(not y.lines[inbound].enabled,"Pause incoming ore and ice")
	capture("hold_inlet")
	await dismiss()
	if failed:return
	if y.truck.has("ilmenite"):
		if y.Line.room(y.units[shop],"ilmenite")<8:
			await pallet(shop,"put:ilmenite","blocked")
			check(y.truck.get("ilmenite",0)==8,"No stock lost to full depot")
			if failed:return
		await pallet(spare_depot,"put:ilmenite","temporary")
		check(y.truck.is_empty(),"Unload nearby")
		if failed:return
	await save_session()
	for key:String in ["ore","ice"]:
		for i in 3 if key=="ore" else 2:
			await pallet(shop,"take:"+key)
			if failed:return
			check(y.truck.get(key,0)==(12 if key=="ore" else 10),"Full freight load of "+key)
			if failed:return
			await pallet(spare_depot,"put:"+key)
			if failed:return
			check(y.truck.is_empty(),"Store reserve "+key)
			if failed:return
	await pallet(spare_depot,"take:ilmenite")
	if failed:return
	await pallet(shop,"put:ilmenite","received")
	if failed:return
	check(y.truck.is_empty() and y.units[shop].stock.ilmenite>=8,"Ilmenite delivered to workshop")
	check(y.Line.room(y.units[shop],"ore")>=38,"Headroom for a major order")
	print("Warehouse ",y.units[spare_depot].stock,"   workshop ",y.units[shop].stock)
	if not failed:await save_session()


func make_space() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await pit_road()
	if not game or failed:return
	if not game.yard.truck.is_empty() or game.yard.Line.room(game.yard.units[shop],"ore")<8:
		await cross_dock()


func _run() -> void:
	await make_space()
	if game and not failed:
		var y=game.yard
		check(y.truck.is_empty() and y.Line.room(y.units[shop],"ore")>=8,"Delivery complete with space for returns")
		capture("rack_space")
	print("Spare depot. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
