extends "res://tests/visual/window_seat.gd"
## From a saved, fully paid game at the viewing gallery. All state changes
## go through the regular player controls, including the preflight hold.
const SHOTS:=[
	[1.62,"winch"],[5.44,"latch"],[7.31,"cargo"],[9.45,"inside"],[12.31,"hatch"],[14.63,"disconnect"],
	[17.15,"glass"],[20.38,"count"],[21.91,"start"],[22.64,"plume"],[24.01,"flame"],
	[24.52,"tower"],[25.89,"clear"],[27.36,"climb"],[28.69,"pass"],[32.49,"loft"],
	[34.28,"pitch"],[38.87,"edge"],[41.5,"meet"],[46.43,"deck"],[49.83,"boom"],
	[51.46,"approach"],[53.82,"align"],[54.97,"capture"],[56.24,"latched"],[57.41,"stroke"],
	[58.63,"dock"],[61.77,"flow"],[65.07,"oxygen"],[67.39,"hydrogen"],[69.85,"received"],
	[70.83,"close"],[73.57,"thrust"],[76.2,"depart"],[79.67,"drift"],[82.78,"burn"],
	[85.72,"report"],[88.97,"away"],[93.07,"transit"],[94.93,"home"],[98.55,"goodbye"],[104.9,"last"]]


func start_sequence() -> void:
	await road_state()
	if failed or not game:return
	dome_id=game.yard.closest("gallery",Vector3.ZERO)
	apron_id=game.yard.closest("launch",Vector3.ZERO)
	dome=game.camp.rigs[dome_id]
	apron_rig=game.camp.rigs[apron_id]
	print("Departure station ",apron_id,"  G01 ",dome_id,"   ",game.camp.zone,"  ",game.orders.block_reason())
	check(game.orders.qualified() and game.camp.cabin==dome_id,"Live departure window")
	if "--check-notice" in OS.get_cmdline_user_args():
		await save_session()
		check(game.visor.messages.any(func(m):return m.title=="Colony saved"),"Actual preflight save notification")
	tap(KEY_E)
	await tick(6)
	if not await on_row("depart"):return
	check(game.terminal.confirm=="depart" and game.flight==null,"Second confirmation needed")
	pad(JOY_BUTTON_A)
	await tick(35)
	check(game.flight==null,"Initial confirmation protected")
	capture("commit")
	pad(JOY_BUTTON_A)
	await tick(6)
	check(game.flight!=null and not game.panel and game.orders.underway,"Gallery launch control")
	if game.flight:
		check(not game.snapshot().orders.underway,"Save is recoverable")
		check(game.flight.site==apron_rig and game.flight.gallery==dome,"Same flight hardware")


func hold_sequence() -> void:
	await tick(7*60)
	tap(KEY_ESCAPE)
	await tick(6)
	var before:float=game.flight.seconds
	capture("pause")
	check(paused and root_app.menu.visible,"Real menu over active flight")
	await tick(26)
	check(game.flight.seconds==before,"No motion in pause")
	tap(KEY_ESCAPE)
	await tick(7)
	check(not paused and game.flight.seconds>before,"Resumed")
	await tick(60*10)
	key(KEY_E,true)
	await tick(27)
	capture("hold")
	await tick(23)
	key(KEY_E,false)
	await tick(40)
	capture("cancelled")
	check(game.flight==null and not game.orders.postflight and not game.orders.underway,"Stand down during countdown")
	check(not apron_rig.sequence and apron_rig.tanker.visible and game.orders.signed(),"Keep complete order")
	check(game.orders.checkout()==0. and not game.yard.units[apron_id].conditioning,"Pumps stood down")
	check(not root.disable_3d and game.visor.visible,"View restored")
	check(not game.visor.messages.any(func(m):return m.title=="Colony saved"),"No stale preflight notification on stand down")


func onward() -> void:
	await tick(18)
	check(game.flight==null and game.orders.postflight and not game.orders.underway,"Free play")
	if failed:return
	check(game.orders.history.size()==5 and game.orders.history[-1].phase==5,"Last receipt")
	check(game.orders.history[-1].goods==game.orders.stage().goods,"Last order delivered")
	check(not apron_rig.sequence and not apron_rig.tanker.visible and apron_rig.hull.collision_layer==0,"Empty flight stand")
	check(not root.disable_3d and game.visor.visible and game.camera.near<.05,"Helmet restored")
	print("Departure recorded ",game.orders.history[-1],"   Grid ",game.yard.grid.bus_for(apron_id).charge,"   ",game.orders.guidance(game.actor.position))
	capture("return")
	await save_session()
	tap(KEY_TAB)
	await tick(12)
	capture("free_play")
	await dismiss()
	await tick(45)
	tap(KEY_F9)
	await tick(4)
	tap(KEY_F9)
	await wait_game()
	game=root_app.world
	if failed or not game:return
	await tick(95)
	check(game.orders.postflight and game.orders.history.size()==5,"Postflight saved")
	var here=game.camp.rigs[apron_id]
	check(not here.tanker.visible and not here.hull.collision_layer and game.camp.cabin==dome_id,"Restore empty apron from gallery")
	capture("restored")


func film() -> void:
	var started:float=game.yard.time
	for shot in SHOTS:
		if not game.flight:
			fail("Sequence stopped before "+shot[1]+"   "+str(game.visor.messages))
			return
		var step_count:=maxi(roundi((shot[0]-game.flight.seconds)*60.),1)
		await tick(step_count)
		if not game.flight:
			fail("Interrupted at "+shot[1]+"   "+str(game.visor.messages))
			return
		capture(shot[1])
		var sequence=game.flight
		match shot[1]:
			"inside":check(not game.visor.messages.any(func(m):return m.title=="Colony saved"),"Expire preflight saves during the film")
			"pitch":check("2 MIN LATER" in sequence.monitor.stage,"Signal the ascent time jump")
			"edge":check(sequence.monitor.stage=="ASCENT","Restore normal ascent telemetry")
			"meet":check("NEXT ORBIT" in sequence.monitor.stage,"Explain the skip to rendezvous")
			"deck":check(sequence.monitor.stage=="RENDEZVOUS","Clear the orbit transition")
		if shot[1] in ["tower","clear","climb"]:
			var axis:Vector3=dome.parts.OpticalAxis.global_position
			var mid:Vector3=apron_rig.tanker.to_global(Vector3.UP*7.13)
			var eye:Transform3D=game.camera.global_transform
			check(eye.origin.distance_to(dome.sight_camera.origin)<.002,"Track from the eyepiece")
			check((-eye.basis.z).dot(eye.origin.direction_to(axis))>.99998,"Keep camera on scope axis")
			check((-eye.basis.z).dot(axis.direction_to(mid))>.99998,"Follow Harrier through the rim")
		if shot[1]=="pass":
			var axis:Vector3=dome.parts.OpticalAxis.global_position
			check((-dome.sight_camera.basis.z).dot(axis.direction_to(apron_rig.socket("TankerAim")))>.99998,"Return telescope to apron")
		if shot[0]>22.:
			check(sequence.ignited and not game.yard.units[apron_id].conditioning,"Isolate on ignition")
		if shot[0]>40. and shot[0]<94.4:
			var rig=sequence.orbit
			check(root.disable_3d and rig.ready_for_flight and rig.eye.current,"Orbital cameras online")
			if shot[0]>=54. and shot[0]<72.6:check(rig.link.contact,"Capture plane contact")
			if shot[0]>=58.2 and shot[0]<70.:check(rig.link.engaged,"Lines secured")
			if shot[0]>69.8:check(sequence.received,"Both counters at 24")
		if shot[1]=="approach" and "--skip" in OS.get_cmdline_user_args():
			key(KEY_E,true)
			await tick(111)
			key(KEY_E,false)
			await onward()
			return
		if failed:return
	await tick(82)
	check(game.yard.time-started>=105.,"Colony running during flight")
	await onward()


func _run() -> void:
	await start_sequence()
	if not failed:
		if "--hold" in OS.get_cmdline_user_args():await hold_sequence()
		else:await film()
	print("Halcyon. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
