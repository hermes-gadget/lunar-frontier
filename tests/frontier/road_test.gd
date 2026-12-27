extends "res://tests/frontier/rollout.gd"
## Leave the yard and verify a moving save from the cockpit and chase view.
func coast(seconds:float,label:String)->bool:
	var r:RigidBody3D=w.freight.rover
	var from:=r.position
	var last:=from
	var speed:=0.
	var jerk:=0.
	var last_vel:=r.linear_velocity
	var n:=0
	var air:=0
	for i in roundi(seconds*60.):
		await wait()
		if not w.freight.driving:return verify(false,"Driver remains seated")
		var range_m:=r.position.distance_to(last)
		speed=maxf(speed,range_m*60.)
		jerk=maxf(jerk,(r.linear_velocity-last_vel).length())
		if r.grounded_wheels==0:air+=1
		n+=1
		last=r.position
		last_vel=r.linear_velocity
	print("DRIVE  ",label,"  ",r.position," travelled ",snappedf(from.distance_to(r.position),.01)," m   ",snappedf(r.forward_mps,.01)," m/s   peak ",snappedf(speed,.01),"   dV ",snappedf(jerk,.01)," yaw ",snappedf(r.rotation_degrees.y,.1),"   free ",air,"/",n,"  charge ",w.freight.energy)
	if not verify(speed<=28. and jerk<5. and r.basis.y.y>.5,"Continuous six-wheel motion"):return false
	if label!="":await capture(label)
	return true

func drive()->bool:
	if not verify(w.freight.driving,"Cold start in Kestrel"):return false
	var r:RigidBody3D=w.freight.rover
	await wait(120)
	print("STATIONARY  ",r.position,"  ",r.speed_mps,"  ",w.freight.chase,"  ",w.freight.energy)
	key(KEY_W,true)
	if not await coast(6.,"77-pickup"):return false
	await tap(KEY_V)
	var gap:float=w.camera.position.distance_to(r.position)
	print("CAMERA  ",snappedf(gap,.01)," m from vehicle at switch")
	if not verify(gap<14.,"Chase view begins at the moving rover"):return false
	if not await coast(6.,"78-chase"):return false
	if not verify(w.freight.chase and r.speed_mps>3.,"Moving chase view"):return false
	var speed:float=r.speed_mps
	var position:Vector3=r.position
	var old:Node=w
	await tap(KEY_F5)
	key(KEY_W,false)
	await tap(KEY_F9)
	await tap(KEY_F9)
	if not await settle():return false
	w=shell.world
	r=w.freight.rover
	print("IN MOTION  ",position," → ",r.position,"  speed ",speed," → ",r.speed_mps)
	if not verify(w!=old and w.freight.driving and w.freight.chase,"Driver seat and external camera restored"):return false
	if not verify(r.position.distance_to(position)<4. and absf(r.speed_mps-speed)<1.5,"Preserve momentum when loading"):return false
	if not verify(w.camera.position.distance_to(r.position)<15.,"Camera anchored to moving save"):return false
	await capture("78-resume")
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(not w.freight.chase and w.camera.position.distance_to(r.position)<4.,"Pad switch to cockpit"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.freight.chase and w.camera.position.distance_to(r.position)<15.,"Pad switch back to chase"):return false
	key(KEY_W,true)
	if not await coast(6.,"79-ridge"):return false
	key(KEY_W,false)
	key(KEY_SPACE,true)
	if not await coast(9.,"80-brake"):return false
	key(KEY_SPACE,false)
	print("TRIP  ",w.career.counts," rover ",r.position,"  charge ",w.freight.energy)
	return verify(r.speed_mps<1.2,"Parking speed")

func exercise():
	if not await join_campaign():
		finish()
		return
	await close_leg(await drive())
