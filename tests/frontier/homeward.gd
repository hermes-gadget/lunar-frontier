extends "res://tests/frontier/first_load.gd"
## Follow Kestrel's own visor and distance readout home. Supply throttle
## and steering inputs, never write a transform or autopilot state.

func select_return()->bool:
	var car:int=w.freight.vehicle
	var trail:Array=w.freight.trail.duplicate()
	if not verify(w.freight.has_recording() and w.freight.trace.length>1300.,"Saved drive available from the vehicle"):return false
	if not await inspect_station(car) or not await pick("record"):return false
	if not verify(w.book.visible and w.book.current().id=="record" and w.freight.trail==trail,"First press cannot erase the drive"):return false
	await capture("121-overwrite")
	if not await pick("follow"):return false
	if not verify(w.pilot.pin.get("trace")==-1,"Offer the return towards the yard"):return false
	await capture("122-return")
	await pad(JOY_BUTTON_X)
	if not verify(w.pilot.pin.get("trace")==1,"Swap travel direction"):return false
	await close_pages()
	await tap(KEY_M)
	for i in 6:
		if w.map.layer==3:break
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.map.layer==3 and w.map.rows.front().has("pin"),"Freight chart lists the recording"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	await wait(6)
	if not verify(w.pilot.pin.get("trace")==-1 and w.map.metres>.65,"Review the whole return trail"):return false
	await capture("123-overview")
	await tap(KEY_ESCAPE)
	if not await inspect_station(car) or not await pick("board"):return false
	await wait(45)
	var aim:Dictionary=w.visor.route_target()
	if not verify(w.freight.driving and aim.get("range",0.)>1300.,"Display actual distance along the trail"):return false
	if not verify(w.freight.trail==trail and w.freight.rover.load_kg==220.,"No debit or movement of samples and freight"):return false
	if not await reload():return false
	if not verify(w.freight.driving and w.pilot.pin.get("trace")==-1,"Direction survives a cold load"):return false
	return true

func turn_round()->bool:
	# The mine has filled the space in front of the rover since arrival.
	# Reverse out of the loading bay before turning across the seam.
	var r:RigidBody3D=w.freight.rover
	key(KEY_S,true)
	for i in 160:
		await wait(2)
		if r.position.z>-859.:break
	key(KEY_S,false)
	key(KEY_SPACE,true)
	await wait(140)
	key(KEY_SPACE,false)
	print("CLEAR ",_position(r))
	if not verify(r.position.z>-859.,"Clear the loading bay"):return false
	if not await run_to(-675.,-845.,3.4,false,3.):return false
	if not await run_to(-657.,-844.,4.2,false,3.):return false
	release()
	await capture("124-return")
	return true

func follow_route(back:=true,expected_load:=220.,first_shot:=125)->bool:
	var r:RigidBody3D=w.freight.rover
	var stalled:=0
	var farthest:=0.
	var shots:=[1100.,650.,220.]
	var i:=0
	for t in 6600:
		var target:Dictionary=w.visor.route_target()
		if target.is_empty() or target.trace.is_empty():break
		var metres:float=target.range
		var v:float=r.forward_mps
		if t%320==0:print("S6  ",_position(r),"  remaining %.1f m   lateral %.1f m   visor %.0f°"%[metres,target.trace.drift,target.bearing])
		if i<shots.size() and metres<shots[i]:
			if i!=1:await tap(KEY_V)
			await capture("%d-guide"%(first_shot+i))
			i+=1
		if target.trace.arrived and r.speed_mps<.24:
			release()
			await wait(50)
			print("ARRIVED ",_position(r),"   largest error ",farthest,"   visor ",target.name,"   stock ",w.freight.cargo)
			await capture("%d-arrived"%(first_shot+3))
			var goal:Vector3=w.freight.trail.front() if back else w.freight.trail.back()
			if not verify(r.position.distance_to(goal)<6.,"Finish at the selected end of the drive"):return false
			if not verify(is_equal_approx(w.freight.rover.load_kg,expected_load) and w.freight.trail.size()>75,"Preserve the whole shipment and route"):return false
			await tap(KEY_E)
			await wait(65)
			return verify(not w.freight.driving and w.hab.inspect(home).safe,"Leave the rover with the crew safe")
		var error:=wrapf(deg_to_rad(target.bearing)+r.rotation.y+r.angular_velocity.y*.32,-PI,PI)
		var speed:=5.8 if metres>95. else 3.65
		speed=minf(speed,sqrt(maxf(.7,(metres-1.)*2.4)))
		if absf(error)>.32:speed=minf(speed,3.4)
		if target.trace.arrived:speed=0.
		_press(KEY_A,error<-.012 and speed>0.)
		_press(KEY_D,error>.012 and speed>0.)
		_press(KEY_W,v<speed-.1 and speed>0.)
		_press(KEY_SPACE,v>speed+.42 or speed==0.)
		await wait(4)
		farthest=maxf(farthest,target.trace.drift)
		stalled=stalled+1 if r.speed_mps<.19 else 0
		if stalled>80 or not w.freight.driving:break
	release()
	print("STALLED ",r.position,"  ",r.rotation_degrees,"  ",w.visor.headline,"   ",w.visor.route_target())
	return verify(false,"Complete the drive using recorded guidance")

func exercise():
	if not await join_campaign():finish();return
	if not w.freight.driving and not (await select_return() and await turn_round()):
		await close_leg(false);return
	await close_leg(await follow_route())
