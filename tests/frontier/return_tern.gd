extends "res://tests/frontier/first_service.gd"
## Start from the ordinary resupply checkpoint before first_service. The
## pilot has already recorded the drive and brought the paid kit to the
## ice mine. Collect two existing build frames on the trip home.
var ice_store:int

func _prepare_home()->bool:
	var d=w.freight.transit
	var source:Vector3=d.stops[far_stop].pos
	cold_site=w.works.sites[w.works.nearest("digger",source)].pos
	ice_store=w.works.nearest("depot",source)
	var storehouse:Dictionary=w.net.machines[ice_store]
	print("YARD  ",w.actor.position-cold_site,"   ",d.inventory(far_stop),"  pickup frames ",d.stock(local_stop,"frame"))
	if not verify(w.freight.has_recording() and d.stock(local_stop,"frame")==2 and not d.stock(far_stop,"frame"),"A real drive and two frames in the opposite yard"):return false
	if not await walk(frost(8.,15.),.65,false) or not await walk(frost(8.,6.),.65,false):return false
	if not await inspect_station(ice_store) or not await pick("limits") or not await pick("ice"):return false
	var space:int=storehouse.capacity-2
	var before:int=storehouse.stock.ice
	var start:int=w.book.quantity()
	for i in absi(start-space):await tap(KEY_RIGHT if space>start else KEY_LEFT)
	if not await pick("set"):return false
	verify(storehouse.limits.get("ice")==space and storehouse.stock.ice>=before,"Keep two spaces free after unloading, with no discarded ice")
	await capture("70-intake")
	await close_pages()
	return true

func _schedule()->bool:
	var d=w.freight.transit
	var exchange:Vector3=w.actor.position
	if not await service():return false
	# Rejoin the depot on foot after parking outside the recorded lane.
	if not await walk(exchange,.65,false):return false
	var line:Dictionary=d.lines[run_id]
	if not verify(line.paid=={"hauler":1} and line.length>1300. and line.a==far_stop and line.b==local_stop,"One drive kit and the signed road"):return false
	await tap(KEY_TAB)
	if not await pick("dispatch"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await pick("line/"+str(run_id)):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await pick("return"):return false
	var choices:Array=w.book.rows
	verify(w.book.tabs.size()==2 and choices.all(func(row):return not row.id in ["pickup/ice","pickup/water"]),"Only compatible solids for a Tern")
	for i in choices.size():
		if w.book.current().id=="pickup/frame":break
		await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="pickup/frame","Find the existing build frames"):return false
	await capture("71-frames")
	await pad(JOY_BUTTON_A)
	if not verify(line.get("return_item")=="frame" and d.stock(local_stop,"frame")==2,"Order a return without issuing any stock"):return false
	await capture("72-ticket")
	await close_pages()
	return true

func _crossing()->bool:
	var stopped:=false
	for i in 27:
		var d=w.freight.transit
		var line:Dictionary=d.lines[run_id]
		var v:Dictionary=d.vehicles(run_id)[0]
		print("ROAD  ",i,"   ",v.mode,"   ",v.status,"   ",v.load," x ",v.get("return_item",line.item),"   %.0f m   %.1f kJ   "%[v.s,v.get("battery_kj",0.)],d.delivered)
		if v.mode=="return" and not stopped:
			if not verify(v.get("return_item")=="frame" and v.load==2 and not d.stock(local_stop,"frame"),"Take both existing frames and no other goods"):return false
			if not verify(d.cargo_window(local_stop,far_stop,"frame").assigned.get(v.id)==2,"Two spaces reserved at the mine"):return false
			await tap(KEY_TAB)
			if not await pick("dispatch"):return false
			await pad(JOY_BUTTON_RIGHT_SHOULDER)
			if not await pick("line/"+str(run_id)):return false
			await capture("73-road")
			await pad(JOY_BUTTON_RIGHT_SHOULDER)
			if not await pick("enabled"):return false
			if not verify(not line.enabled and not v.recall,"Pause the next departure while the loaded Tern heads home"):return false
			await close_pages()
			var energy:float=v.battery_kj
			var at:float=v.s
			if not await reload():return false
			var loaded:Dictionary=w.freight.transit.vehicles(run_id)[0]
			if not verify(loaded.return_item=="frame" and loaded.load==2 and absf(loaded.s-at)<20. and is_equal_approx(loaded.battery_kj,energy),"Restore the same two frames and metered charge"):return false
			stopped=true
			continue
		if line.get("return_runs",0)==1:
			if not verify(stopped and v.mode=="home" and v.load==0 and not v.has("return_item"),"A paused service completes its accepted shipment"):return false
			if not verify(d.stock(far_stop,"frame")==2 and not d.stock(local_stop,"frame") and line.returned=={"frame":2},"Frames have one owner at the mine"):return false
			if not verify(d.trips==2 and d.delivered=={"ice":line.delivered,"frame":2} and line.delivered==48,"One paid outbound and one paid return"):return false
			var spent:float=d.Traction.legs(line,48.*w.net.items.ice.kg).x+d.Traction.legs(line,2.*w.net.items.frame.kg).y
			verify(absf(v.used_kj-spent)<.005,"Exact road energy for a full load and two frames")
			print("TERN  ",line.length," m   ",v.used_kj," kJ   ",d.tonnes," tonnes   ",d.delivered)
			if not await inspect_station(ice_store) or not await pick("cargo"):return false
			await capture("74-received")
			await close_pages()
			return true
		if not await rest("1"):return false
	return verify(false,"A complete Tern run")

func exercise():
	if not await join_campaign() or not stations():finish();return
	if not await _prepare_home() or not await _schedule():await close_leg(false);return
	await close_leg(await _crossing())
