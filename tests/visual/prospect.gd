extends "res://tests/visual/first_order.gd"
## The player chooses a deposit. A scan can plot a course. Only a visit
## counts towards the contract. All selections use the game input handler.
func shoulder(down:bool) -> void:
	var ev:=InputEventJoypadButton.new()
	ev.button_index=JOY_BUTTON_RIGHT_SHOULDER
	ev.pressed=down
	ev.device=0
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func select_stone(index:int) -> void:
	var panel=game.scanner
	if captures:
		capture("mouse_pick")
		var aim:Vector2=(panel.center+Vector2.UP.rotated(panel.STEP*index)*231.)*panel.units
		var display_point:Vector2=root.get_final_transform()*aim
		print("Pick ",index," logical ",aim," physical ",display_point,"  ",root.size,"  ",root.get_visible_rect().size)
		for down in [true,false]:
			var e:=InputEventMouseButton.new()
			e.button_index=MOUSE_BUTTON_LEFT
			e.position=display_point
			e.global_position=display_point
			e.pressed=down
			Input.parse_input_event(e)
			Input.flush_buffered_events()
	else:tap(KEY_1+index)
	await tick(4)


func seek() -> void:
	await land_and_unload()
	if failed:return
	var scan=game.scanner
	var chart=game.chart
	check(game.visor.order_enabled and not game.visor.guidance_enabled,"Start with the order only")
	tap(KEY_G)
	await tick(3)
	check(game.panel==null and game.overlay.scan>5. and chart.waypoint=="","Tap keeps the local pulse")
	key(KEY_G,true)
	await tick(26)
	key(KEY_G,false)
	await tick(4)
	check(game.panel==scan and scan.visible and scan.selected==0,"Hold opens material receiver")
	capture("receiver")
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	await tick(7)
	check(game.free_look and scan.delay>0.,"Send the shot")
	capture("sounding")
	await tick(110)
	check(scan.resource_id=="ice" and chart.waypoint=="" and scan.hits.size()==3,"Three pings without commandeering the map")
	check(not chart.surveyed.has("Cold Cut") and scan.range_m()>880.,"Survey requires a physical visit")
	check(scan.bearing()>=315 and scan.bearing()<328,"Northwest bearing")
	capture("ice_signal")
	shoulder(true)
	await tick(25)
	pad(JOY_BUTTON_DPAD_DOWN)
	await tick(3)
	check(game.panel==scan and scan.selected==2,"Pad picks basalt")
	capture("pad")
	shoulder(false)
	await tick(165)
	check(scan.resource_id=="basalt" and game.free_look,"Release accepts selected spoke")
	for i in scan.KEYS.size():
		var mineral:String=scan.KEYS[i]
		var centre:Vector3=game.field.site(scan.Catalog.SEAMS[mineral])
		check(game.yard.survey.veins(centre)==mineral,"Scanner shares the mining site for "+mineral)
		key(KEY_G,true)
		await tick(23)
		key(KEY_G,false)
		if game.panel!=scan:
			fail("Lost the receiver")
			return
		if i==3:await select_stone(i)
		else:tap(KEY_1+i)
		await tick(198)
		check(scan.resource_id==mineral and scan._site==scan.Catalog.SEAMS[mineral],"Pick "+mineral+" saw "+scan.resource_id+" on "+scan._site+" panel "+str(game.panel==scan))
		for signal_data:Dictionary in scan.hits:
			check(game.yard.survey.veins(signal_data.point)==mineral,"Every return is a working resource site")
			check(signal_data.pinged,"Each strike has a separate response")
		if failed:return
		check(scan.perimeter().size()==96,"Terrain perimeter available")
		for point in scan.perimeter():
			check(absf((point-centre).slide(Vector3.UP).length()-26.)<.003,"Contour agrees with mining footprint")
	if failed:return
	key(KEY_G,true)
	await tick(22)
	tap(KEY_X)
	key(KEY_G,false)
	await tick(171)
	check(chart.waypoint=="Far Spur","Explicit pin")
	tap(KEY_F5)
	await tick(83)
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	scan=game.scanner
	chart=game.chart
	check(scan.resource_id=="ilmenite" and chart.waypoint=="Far Spur","Save and restore the channel and destination")
	tap(KEY_G)
	await tick(3)
	chart.set_marker("Landing Bench",game.field.site("Landing Bench"))
	await tick(101)
	check(chart.waypoint=="Landing Bench","Never replace an explicit new pin with a repeat scan")
	key(KEY_G,true)
	await tick(23)
	key(KEY_G,false)
	tap(KEY_ESCAPE)
	await tick(4)
	check(not scan._pin_after and chart.waypoint=="Landing Bench","Cancel without changing the marker")
	key(KEY_G,true)
	await tick(23)
	key(KEY_G,false)
	tap(KEY_1)
	await tick(65)
	check(scan._site=="Kiln Quarry" and chart.waypoint=="Landing Bench","Find the quarry without displacing a pin")
	await face(scan.position_of_seam()+Vector3.UP*1.6)
	await tick(9)
	capture("quarry")
	await head_to(5.,-18.)
	await head_to(-3.,-26.)
	await head_to(-32.,-41.)
	tap(KEY_G)
	await tick(38)
	if failed:return
	await face(scan.position_of_seam())
	await tick(7)
	capture("rim")
	await head_to(-62.,-46.)
	if failed:return
	tap(KEY_G)
	await tick(52)
	check(chart.surveyed.has("Kiln Quarry") and scan.range_m()<26. and scan.tracking(),"On-site rescan")
	capture("on_seam")


func _run() -> void:
	await seek()
	print("Prospecting. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
