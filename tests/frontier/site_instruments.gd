extends "res://tests/frontier/rail_ride.gd"
## Default to a new sandbox station. Use --resume with an isolated copy of
## the ore_arrival quick save to exercise the live service and its grid.
const Trace:=preload("res://scripts/frontier/play/brush_trace.gd")
const Readout:=preload("res://scripts/frontier/ui/site_readout.gd")

func _profiles()->void:
	for kind in ["tunnel","grade"]:
		for turn in 4:
			for slope in [-.35,0.,.15]:
				var op:={"mode":kind,"size":Vector3(6,5,8),"pos":Vector3(17,2,35),"yaw":turn*PI*.5,"slope":slope}
				var frame:=Trace.frame(op)
				var cut:=Trace.Bed.prepare(op)
				for end in [-.95,.95]:
					var bed:=frame*Vector3(.8,0.,end)
					var slice:=Trace.Bed.section(Vector2(bed.x,bed.z),cut)
					var low:float=bed.y-op.size.y if kind=="grade" else bed.y
					verify(slice.is_equal_approx(Vector2(low,bed.y+op.size.y)),"Wireframe on both ends of the %s agrees with terrain"%kind)

func _mouse(button:MouseButton)->void:
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.pressed=down
		event(e)
		await wait(2)

func _trigger(axis:JoyAxis,value:float)->void:
	var e:=InputEventJoypadMotion.new()
	e.axis=axis
	e.axis_value=value
	event(e)
	await wait(3)

func _station()->bool:
	if not await inspect_station(departure):return false
	var d=w.freight.transit
	var found:=false
	for e in w.book.rows:
		if e.id!="feed/%d"%departure:continue
		found=true
		var rate:float=d.motor.rating(d.stops[departure])
		verify(e.note=="%.1f kW traction limit"%rate,"Limit is for traction alone")
		if w.works.power(departure):
			var draw:float=d.cards.station.kw+w.net.machines[departure].get("charger_kw",0.)
			verify(e.readout=="%.1f kW total"%draw,"Show station plus traction draw as a total")
		else:verify(e.readout=="Offline","An isolated station does not report current draw")
	await capture("10-dispatch")
	await pad(JOY_BUTTON_B)
	return verify(found,"Station feed row")

func _port_slip()->void:
	# Find two neighbouring real rays across the silhouette of the pylon.
	# Test elapsed time from the last hit, independent of the preview cadence.
	var kit=w.work
	var original:Basis=w.camera.global_basis
	var hit:=original
	var found:=false
	for i in range(1,46):
		w.camera.global_basis=original.rotated(Vector3.UP,i*.02)
		kit._port_grace=0.
		kit._aim()
		if not kit.target:
			found=true
			break
		if kit.target!=arrival:break
		hit=w.camera.global_basis
	var miss:Basis=w.camera.global_basis
	if verify(found,"Locate a small slip just clear of the receiving pylon"):
		w.camera.global_basis=hit
		kit._aim()
		verify(kit.target==arrival and is_equal_approx(kit._port_grace,.24),"A real hit grants 240 ms of retention")
		w.camera.global_basis=miss
		kit.preview(.239)
		verify(kit.target==arrival and not kit.problem,"A small 239 ms slip retains the fitting")
		kit.preview(.002)
		verify(not kit.target and not kit._port_grace,"Release the displayed fitting once the 240 ms window ends")
		var before:int=w.net.links.size()
		kit.apply()
		verify(kit.start==departure and not kit.via and w.net.links.size()==before,"Expired aim cannot connect or add a bend")
	w.camera.global_basis=original
	kit._aim()

func _route()->bool:
	var kit=w.work
	for kind in ["belt","pipe"]:
		await tap(KEY_T)
		if not await pick(kind) or not await target(departure):return false
		var storage:="reservoir" if kind=="pipe" else "depot"
		verify(kit.problem.contains(storage) and kit.problem.contains("22 m"),"Identify compatible storage for "+kind)
		await _mouse(MOUSE_BUTTON_LEFT)
		verify(not kit.start and not kit.can_add_support(),"No phantom "+kind+" outlet at a station")
		if kind=="belt":await capture("10-no-outlet")
		await pad(JOY_BUTTON_B)
	await tap(KEY_T)
	if not await pick("power") or not await target(departure):return false
	await tap(KEY_G)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(not kit.locked and not kit.via,"Survey before selecting a source has no hidden lock")
	await tap(KEY_G)
	await _mouse(MOUSE_BUTTON_LEFT)
	if not verify(kit.start==departure and not kit.locked,"Pick the station without freezing aim"):return false
	verify(kit.title.contains(kit.port_label(departure)) and kit.problem.contains("another power terminal"),"Source remains legible after selection")
	verify(not kit.can_add_support(),"The first terminal cannot be its own waypoint")
	var station:Vector3=kit._point
	for yaw in [1.7,-.45,0.,PI,.86]:
		await look(yaw,-.21)
		await wait(7)
		if kit.can_add_support() and not kit.target:break
	if not verify(not kit.target and kit.can_add_support() and kit._point.distance_to(station)>2.,"Reach open ground away from the station"):return false
	var key:Array=Readout.link_keys(w.controls,kit)[0]
	verify(key==["G","Add support"],"Click on bare ground will not build a connection")
	var foot:Vector3=kit._point
	await capture("11-bend")
	await _mouse(MOUSE_BUTTON_LEFT)
	await wait(5)
	if not verify(kit.via.is_empty() and kit.start==departure,"Click off the destination never commits a bend"):return false
	await tap(KEY_G)
	if not verify(kit.via.size()==1 and kit.via[0].distance_to(foot+Vector3.UP*4.45)<.04,"Bend exactly over the crosshair"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(kit.via.size()==1,"Repeating the same support does not add a hidden undo step")
	await _mouse(MOUSE_BUTTON_WHEEL_DOWN)
	await wait(6)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(kit.via.size()==2 and kit.via[1].distance_to(foot+Vector3.UP*3.45)<.04,"New height is a distinct waypoint"):return false
	await pad(JOY_BUTTON_B)
	await look(.35,.55)
	await wait(6)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(not kit.can_add_support() and kit.via.size()==1 and kit.problem!="","Survey cannot plant a support in empty sky")
	for entry in Readout.link_keys(w.controls,kit):verify(entry[1] not in ["Connect","Add support"],"Invalid surface offers no phantom action")
	await capture("12-sky")
	await pad(JOY_BUTTON_B)
	verify(kit.start==departure and not kit.via,"A single undo removes the remaining support")
	if arrival:
		if not await target(arrival):return false
		_port_slip()
		if not verify(kit.problem=="" and Readout.link_keys(w.controls,kit)[0][1]=="Connect","Snap to a valid second terminal"):return false
		verify(kit.title.contains(kit.port_label(departure)+" ↔ "+kit.port_label(arrival)),"Show both ends of the live cable before purchase")
		if images:
			w.visor.cap_texts.clear()
			w.visor.capturing=true
		await capture("12-power-link")
		if images:
			w.visor.capturing=false
			verify(w.visor.cap_texts.any(func(t):return t.s.contains(kit.port_label(departure)+" ↔ "+kit.port_label(arrival))),"Both ends fit the visible label")
		await _trigger(JOY_AXIS_TRIGGER_RIGHT,1.)
		await _trigger(JOY_AXIS_TRIGGER_RIGHT,0.)
		verify(not kit.start and w.net.links.values().back().b==arrival,"Commission using the trigger")
		await wait(7)
		var paid:Dictionary=w.net.links.values().back()
		var ends:String=kit.port_label(departure)+" ↔ "+kit.port_label(arrival)
		verify(kit.title=="Power linked" and ends in kit.subtitle and ("%.1f m"%paid.length) in kit.subtitle,"Confirm the paid cable and its exact terminals before resetting the kit")
		var keys:=Readout.link_keys(w.controls,kit)
		verify([w.controls.hint("back"),"Put away"] in keys and [w.controls.hint("action"),"Pick source"] in keys,"Keep the next source and exit available with the receipt")
		await capture("12-power-receipt")
		await _mouse(MOUSE_BUTTON_LEFT)
		verify(kit.start==arrival and kit.title!="Power linked" and paid.id==w.net.links.values().back().id,"A fresh source dismisses the receipt without duplicating the cable")
		await pad(JOY_BUTTON_B)
		await look(.35,.55)
		await wait(6)
		verify(not kit.target and not kit.start and Readout.link_keys(w.controls,kit)==[[w.controls.hint("back"),"Put away"]],"No stale cable receipt or empty-sky source")
	else:await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_B)
	return verify(not kit.tool and not kit.locked,"Put the kit away without another unlock")

func _brush(kind:String)->bool:
	await tap(KEY_B)
	for i in w.book.tabs.size():
		if w.book.tabs[w.book.tab]=="Utilities":break
		await tap(KEY_E)
	if not await pick("earth") or not await pick(kind):return verify(false,"Choose "+kind)
	await wait(10)
	return verify(w.work.tool=="earth" and w.work.kind==kind,"Equip "+kind)

func _earthworks()->bool:
	var kit=w.work
	await look(1.14,-.2)
	if not await _brush("tunnel"):return false
	await tap(KEY_G)
	if not verify(kit.locked,"Lock a real cutting point"):return false
	await tap(KEY_Q)
	if not await pick("grade"):return false
	for i in 4:await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_B)
	await _trigger(JOY_AXIS_TRIGGER_LEFT,1.)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await _trigger(JOY_AXIS_TRIGGER_LEFT,0.)
	await wait(10)
	verify(is_equal_approx(kit._offset,-.25) and kit.title.contains("-0.25 m"),"Show the actual quarter-metre offset")
	verify(kit.slope>0. and kit.title.contains("%+.0f%%"%(kit.slope*100.)),"Show the chosen slope")
	await capture("13-tunnel")
	await look(1.8,-.20)
	await wait(10)
	await capture("14-locked")
	await pad(JOY_BUTTON_B)
	verify(not kit.locked and kit.kind=="tunnel","Unlock before putting away")
	await pad(JOY_BUTTON_B)
	for kind in ["grade","dig","fill"]:
		if not await _brush(kind):return false
		verify(not kit._op.is_empty() and kit._op.mode==kind,"Projection follows "+kind)
		await capture("15-"+kind)
		await look(.35,.62)
		await wait(10)
		verify(kit._op.is_empty(),"No stale "+kind+" when the ray misses")
		await pad(JOY_BUTTON_B)
		await look(1.14,-.2)
	return true

func exercise()->void:
	_profiles()
	await cold()
	if "--resume" in OS.get_cmdline_user_args():
		await tap(KEY_ENTER)
		if not await settle():finish();return
		w=shell.world
		departure=w.works.nearest("station",w.actor.position,8.)
		if not verify(not w.sandbox and departure>0,"Resume on a real transfer platform"):finish();return
	else:
		seed(48211)
		if not await fresh(2):finish();return
		w=shell.world
		departure=site("station",at(14,-16))
		arrival=site("pylon",at(10,-27))
		if not departure or not arrival or not await walk(at(8.7,-15.15),.35,false):finish();return
	if "--large" in OS.get_cmdline_user_args():
		for screen in [w.visor,w.book,w.wheel]:screen.interface_scale=1.25
	if not await _station() or not await _route() or not await _earthworks():verify(false,"Complete the field inspection")
	finish()
