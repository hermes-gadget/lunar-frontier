extends "res://tests/frontier/road_test.gd"
## From the paid rollout save, attempt to go north through a real obstruction.
## Back up, split the loose stone by hand, reload, then use the cleared track.
func roadside()->bool:
	if not verify(w.freight.driving,"Resume in rover"):return false
	var r:RigidBody3D=w.freight.rover
	await wait(70)
	key(KEY_W,true)
	var stopped:=false
	for i in 35:
		await wait(60)
		print("ROAD  ",r.position,"  ",r.speed_mps,"  rock ",r.blocked_by_rock,"  ",w.visor.headline)
		if r.obstacle_stop and not stopped and r.speed_mps<.2:
			stopped=true
			if not verify(w.visor.road_warning=="Boulder stop","Show cause of stop before contact"):return false
			if not verify(w.freight.console.gear_code=="D","Keep the dashboard in drive while stopped"):return false
			await capture("00-stop")
			await tap(KEY_SHIFT)
			if not verify(r.low_range and not r.obstacle_stop,"Select crawl to override automatic stop"):return false
		if w.visor.headline.begins_with("Boulder"):break
	key(KEY_W,false)
	if not verify(stopped,"Brake before reaching a solid wall"):return false
	await tap(KEY_SHIFT)
	if not verify(w.visor.headline.begins_with("Boulder ahead"),"Identify boulder after sustained contact"):return false
	await capture("00-blocked")
	var obstacle:Vector3=r.position-r.basis.z*3.8+Vector3.UP*.71
	key(KEY_S,true)
	await wait(94)
	key(KEY_S,false)
	key(KEY_SPACE,true)
	await wait(165)
	key(KEY_SPACE,false)
	await tap(KEY_E)
	await wait(90)
	print("PARKED  ",w.actor.position,"  ",r.position," target ",obstacle)
	if not verify(not w.freight.driving,"Brake and step down"):return false
	if not await walk(w.actor.position-r.basis.z*3.6,.35,false):return false
	await face(obstacle)
	await wait(16)
	print("ROCK  ",w._resource,"   ",w.prompt,"  ",w.detail)
	await capture("01-target")
	if not verify(w._resource.get("kind","")=="clast","Find the obstructing rock"):return false
	var hit:Dictionary=w._resource.rock
	var bank:float=w.pilot.charge
	var spoil:float=w.ops.spoil
	key(KEY_E,true)
	await wait(15)
	key(KEY_E,false)
	await wait(8)
	if not verify(w.mining_t==0. and w.pilot.charge==bank and w.ops.spoil==spoil,"Cancel a cut at no cost"):return false
	key(KEY_E,true)
	for i in 170:
		await wait()
		if w.ops.spoil>spoil:break
	key(KEY_E,false)
	await wait(10)
	await capture("02-spall")
	if not verify(w.ops.spoil>spoil and absf(bank-w.pilot.charge-hit.cost*.01)<.0001,"One cost and one fill recovery"):return false
	print("CUT  ",hit.id,"  ",w.pilot.charge,"   ",w.ops.spoil)
	if not verify(hit.id in w.geo.snapshot().cleared_rocks,"Cleared rock recorded"):return false
	if not await reload():return false
	if not verify(hit.id in w.geo.snapshot().cleared_rocks and w.ops.spoil>spoil,"Same road and fill after reload"):return false
	await face(obstacle)
	await wait(30)
	await capture("03-open")
	if not verify(w._resource.get("kind","")!="clast" or w._resource.rock.id!=hit.id,"No second harvest"):return false
	r=w.freight.rover
	if not await inspect_station(w.freight.vehicle):return false
	await capture("04-service")
	var value:float=w.freight.energy
	if not await pick("charge"):return false
	if not verify(w.freight.energy==value and w.pilot.cargo.get("cell",0)>0,"Don't waste a full cell"):return false
	if not await pick("dock"):return false
	if not verify(w.freight.use_reserve,"Request shared battery"):return false
	if not await pick("board"):return false
	key(KEY_W,true)
	await wait(470)
	key(KEY_W,false)
	await capture("05-past")
	return verify(r.position.z<obstacle.z-12. and r.speed_mps>3.,"Drive through former obstruction")

func exercise():
	if not await join_campaign():
		finish()
		return
	await close_leg(await roadside(),false)
