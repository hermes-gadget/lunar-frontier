extends "res://tests/frontier/underpass.gd"
## Frost Basin Manual 06 (4,680 s), parked on the first 15 metres of
## recorded road. Drive it clear using only the normal vehicle controls.

func _truck()->Dictionary:return w.freight.transit.fleet[67]

func _view()->void:
	var d=w.freight.transit
	var mid:Vector3=d.pose(67).origin.lerp(w.freight.rover.position,.49)
	await face(mid+Vector3.UP*1.1)

func _choose(id:String)->bool:
	for i in w.book.rows.size():
		if w.book.current().id==id:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Choose "+id)

func _controls()->bool:
	await tap(KEY_TAB)
	if not await pick("dispatch"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _choose("line/66"):return false
	await capture("02-line")
	await pad(JOY_BUTTON_A)
	if not await _choose("car/67"):return false
	var b=w.book
	if not verify(b.current().aux=="Pin rover" and b.current().note.contains("Kestrel"),"Explain the occupied apron"):return false
	await capture("03-hold")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _choose("minimum"):return false
	await capture("04-schedule")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await _choose("car/67"):return false
	await pad(JOY_BUTTON_X)
	return verify(not b.visible and w.pilot.pin.get("site")==w.freight.vehicle,"Mark the obstructing survey vehicle")

func _pull_clear()->bool:
	var f=w.freight
	var r=f.rover
	await face(r.position+Vector3.UP*1.45)
	await wait(10)
	print("ROVER   ",w.actor.position,"    ",r.position,"   ",w.prompt)
	await tap(KEY_E)
	if w.book.visible and not await pick("board"):return false
	if not verify(f.driving,"Enter the actual rover"):return false
	var origin:Transform3D=r.transform
	var clear:=0
	key(KEY_A,true)
	key(KEY_S,true)
	for i in 60:
		await wait(10)
		if i%6==0:print("DRIVE   ",i,"   ",(origin.affine_inverse()*r.position).snapped(Vector3.ONE*.1),"    ",r.speed_mps,"    ",_truck().status)
		if absf((origin.affine_inverse()*r.position).x)>5.8:
			clear+=1
			break
	key(KEY_A,false)
	key(KEY_S,false)
	key(KEY_SPACE,true)
	await wait(195)
	key(KEY_SPACE,false)
	print("PARK   ",origin.affine_inverse()*r.position,"    ",r.speed_mps,"    ",_truck().status)
	if not verify(clear>0 and r.speed_mps<1.2,"Park off the road"):return false
	await tap(KEY_E)
	await wait(12)
	return verify(not f.riding,"Dismount")

func crossing()->bool:
	if not verify(w.world_seed==798855 and w.freight.transit.fleet.has(67),"Pilot's first Tern"):return false
	var v:=_truck()
	var booked:int=v.load
	await wait(36)
	await _view()
	await wait(875)
	print("APRON   ",v)
	await capture("01-wait")
	if not verify(v.get("road_hold")=="Kestrel" and v.mode=="home" and v.speed==0. and v.s==0.,"Tern holds at the socket"):return false
	var charge:float=v.battery_kj
	var route:PackedVector3Array=w.freight.transit.lines[66].path
	if not await _controls():return false
	if not verify(v.load==booked and booked==1 and absf(charge-v.battery_kj)<.01 and not v.has("used_kj"),"Waiting preserves cargo and trip energy"):return false
	if not await reload():return false
	await wait(45)
	v=_truck()
	if not verify(v.get("road_hold")=="Kestrel" and v.load==booked and v.mode=="home","Hold and cargo survive restart"):return false
	if not await _pull_clear():return false
	await _view()
	await capture("05-release")
	var d=w.freight.transit
	for t in 90:
		await wait(38)
		if v.mode=="out" and v.s>0. and v.s<46.:
			var body:Dictionary=d.Road.shape(w.freight.rover.transform,d.Road.CAB,"Kestrel")
			if not verify(not d.Road.touches(d.pose(67),body),"Keep clear of the parked rover"):return false
		if t==6:
			await face(d.pose(67).origin+Vector3.UP*1.4)
			await capture("06-moving")
		if d.delivered.get("basalt",0)>0:break
	print("RECEIPT   ",v,"  ",d.delivered)
	verify(d.lines[66].path==route and v.get("used_kj",0.)>0.,"Same recording with paid traction")
	return verify(d.lines[66].arrivals==1 and d.lines[66].delivered==booked,"Original consignment delivered once")
