extends "res://tests/frontier/rollout.gd"
## Drive the survey leg with normal throttle, steering, brake and range controls.
var _pedals:={}
var _drive_distance:=0.
var _air:=0
var _running:=0
var _discontinuity:=0.
var _regen:=0.
var _draw:=0.

func _press(code:Key,down:bool):
	if _pedals.get(code,false)!=down:
		key(code,down)
		_pedals[code]=down

func release():
	for code in _pedals:_press(code,false)

func _position(r)->String:
	return "(%.1f, %.1f) %.1f°  %.2f m/s  %.2f%%"%[r.position.x,r.position.z,-r.rotation_degrees.y,r.forward_mps,w.freight.energy*100.]

func run_to(x:float,z:float,speed:float,stop:=false,radius:=4.)->bool:
	var r:RigidBody3D=w.freight.rover
	var last:Vector3=r.position
	var energy:float=w.freight.energy
	var closest:=INF
	var stalled:=0
	var target:=Vector2(x,z)
	for t in 5400:
		var delta:Vector2=target-Vector2(r.position.x,r.position.z)
		var dist:=delta.length()
		var v:float=r.forward_mps
		closest=minf(closest,dist)
		if t%180==0:print("S6  ",target,"    ",_position(r),"   to go ",snappedf(dist,.1),"  ",w.prompt)
		if dist<radius and (not stop or r.speed_mps<.25):
			print("WAYPOINT  ",target,"  ",_position(r))
			return true
		if dist>closest+12. and t>180:break
		if stop and dist<radius and r.speed_mps<2.:
			_press(KEY_W,false)
			_press(KEY_SPACE,true)
		else:
			var az:=atan2(delta.x,-delta.y)
			var error:=wrapf(az+r.rotation.y+r.angular_velocity.y*.31,-PI,PI)
			var steer_margin:=deg_to_rad(.65)
			_press(KEY_A,error < -steer_margin)
			_press(KEY_D,error > steer_margin)
			var requested:=minf(speed,sqrt(maxf(.9,(dist-2.)*3.2))) if stop else speed
			if absf(error)>.5:requested=minf(requested,3.3)
			_press(KEY_W,v<requested-.1)
			_press(KEY_SPACE,v>requested+.58)
		await wait(4)
		if not w.freight.driving:
			release()
			return verify(false,"Driver remains seated")
		stalled=stalled+1 if r.speed_mps<.16 else 0
		var travel:float=r.position.distance_to(last)
		_drive_distance+=travel
		_discontinuity=maxf(_discontinuity,travel*15.)
		_running+=1
		_air+=int(r.grounded_wheels==0)
		_regen+=maxf(0.,w.freight.energy-energy)
		_draw+=maxf(0.,energy-w.freight.energy)
		last=r.position
		energy=w.freight.energy
		if stalled>60:break
	release()
	print("STOP  ",target,"   ",_position(r),"   ",w.prompt,"   ",w.detail)
	await capture("80-obstruction")
	return verify(false,"Drive to "+str(target))

func survey_lap()->bool:
	if not verify(w.freight.driving,"Cold start in Kestrel"):return false
	var r:RigidBody3D=w.freight.rover
	var start_at:int=w.career.counts.get("drive",0)
	await wait(30)
	if not await run_to(177,-89,11.):return false
	await capture("77-northbound")
	if not await run_to(173,-151,10.,true):return false
	release()
	await tap(KEY_V)
	await tap(KEY_SHIFT)
	if not verify(w.freight.chase and r.low_range,"Set low range in chase view"):return false
	await capture("78-turn")
	if not await run_to(159,-155,3.2):return false
	if not await run_to(146,-145,3.2):return false
	if not await run_to(146,-124,3.2):return false
	await pad(JOY_BUTTON_LEFT_STICK)
	if not verify(not r.low_range,"Select high range from the stick"):return false
	if not await run_to(142,-64,9.):return false
	await capture("79-homebound")
	if not await run_to(151,42,10.,true):return false
	release()
	await wait(60)
	print("SURVEY  %.1f m   peak %.1f m/s   regen %.2f Wh   drawn %.2f Wh   free %d/%d"%[_drive_distance,_discontinuity,_regen*18000.,_draw*18000.,_air,_running])
	print("Trip  ",w.career.counts,"  ",w.career.objective(w))
	if not verify(_discontinuity<25. and _drive_distance>=350. and w.career.counts.get("drive",0)-start_at>=350,"350 m earned at road speed"):return false
	if not verify(_regen>.0003 and _draw>2.*_regen and _draw<.03,"Energy recovered on braking, less than the cost of driving"):return false
	await capture("80-park")
	await tap(KEY_E)
	await wait(50)
	await capture("81-dismount")
	return verify(not w.freight.driving and r.parked,"Dismount at the base")

func exercise():
	if not await join_campaign():
		finish()
		return
	await close_leg(await survey_lap())
