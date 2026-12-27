extends "res://tests/frontier/breakaway.gd"
## Resume the same isolated western gate save as breakaway. Follow the
## displayed gap with steering and throttle keys after the first safety stop.
func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	var r=w.freight.rover
	await wait(18)
	await tap(KEY_E)
	await tap(KEY_ENTER)
	await wait(49)
	if not verify(w.freight.driving,"Board from the gate"):finish();return
	await play(PULL_OUT[0])
	print("MARK ",w.visor.road_warning," ",w.visor.road_offset, " chase ",w.freight.chase)
	await capture("01-held")
	key(KEY_W,false)
	key(KEY_S,true)
	await wait(192)
	key(KEY_S,false)
	key(KEY_SPACE,true)
	await wait(196)
	await capture("02-backed")
	var sensor:Dictionary=r.terrain_preview.contact
	if not verify(not sensor.is_empty(),"Clearance visible after backing"):finish();return
	var gap:Vector3=sensor.gap
	var heading:Vector3=sensor.heading
	print("SIGHT ",gap," offset ",w.visor.road_offset," n ",sensor.nose)
	var held:=false
	var high:=false
	var old:={}
	for i in 700:
		var delta:Vector3=gap-r.position
		var along:=delta.dot(heading)
		if along< -8.:break
		var port:=Vector3.UP.cross(heading)
		var move:=port*delta.dot(port)+heading*clampf(along-5.,3.,9.)
		var yaw:=wrapf(atan2(move.x,-move.z)+r.rotation.y+r.angular_velocity.y*.37,-PI,PI)
		var demand:={KEY_A:yaw<-.035,KEY_D:yaw>.035,KEY_W:r.forward_mps<3.5,KEY_SPACE:r.forward_mps>4.1}
		for code in demand:
			if old.get(code)!=demand[code]:key(code,demand[code])
		old=demand
		await wait(3)
		held=held or r.obstacle_stop
		high=high or r.high_centered
		if i%80==0:print("PASS ",r.position.snappedf(.1)," h ",held,"  ",w.visor.road_warning)
		if held or high:break
	verify(not held and not high and (r.position-gap).dot(heading)>7.8,"Use the indicated shoulder without another hold")
	await capture("03-past")
	print("PASSED ",r.position," ",r.speed_mps," m/s")
	finish()
