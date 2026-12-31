extends "res://tests/frontier/rail_ride.gd"
## The only staging is a paid-up trackless yard. All route decisions and
## passenger interactions come from the retail menus and locomotion code.
func _start()->bool:
	var p:=at(14,-16)
	departure=powered(p)
	var post:=site("signal",at(p.x,p.z+99.))
	var mid:=powered(at(p.x,p.z+201.))
	arrival=powered(at(p.x,p.z+300.))
	if not departure or not arrival or not mid or not post:return false
	await tap(KEY_TAB)
	if not await pick("shift") or not await pick("1"):return false
	await wait(95)
	if not await walk(p+Vector3(-5.3,0,.85),.35,false):return false
	if not await inspect_station(departure):return false
	if not await pick("new") or not await pick("goods/"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	for sel in ["via/%d"%post,"siding/%d"%post,"via/%d"%mid]:
		if not await pick(sel):return false
	await capture("waypoints")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("target/%d"%arrival):return false
	print("Route    ",w.book.current().description)
	await capture("turnouts")
	if not await pick("confirm"):return false
	var d=w.freight.transit
	var car:Dictionary=d.fleet.values().front()
	var line:Dictionary=d.lines[car.line]
	if not verify(line.has("calls") and line.get("siding",{}).get(post)==1,"Player orders a passing track"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await pick("dwell/%d"%mid):return false
	if not verify(line.calls[0].dwell==16,"Dwell adjustment on the schedule"):return false
	await capture("timetable")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("car/%d"%car.id):return false
	if not verify(w.freight.train==car.id,"Board from the departure station"):return false
	for i in 4800:
		await wait()
		if car.has("doors"):break
		if i==775:await capture("approach")
	print("Local    ",car.mode,"    ",car.s,"    ",car.status)
	if not verify(car.get("doors")==mid and car.speed==0.,"Doors at the intermediate stop"):return false
	await capture("midway")
	await tap(KEY_F5)
	await wait(8)
	var state:Dictionary=shell.archive.read("quick").get("state",{})
	if not verify(state.get("freight",{}).get("train")==car.id,"Save with doors open"):return false
	await tap(KEY_E)
	await wait(60)
	if not verify(not w.freight.riding and w.actor.is_on_floor() and w.actor.position.distance_to(d.stops[mid].pos)<6.,"Dismount at an intermediate station"):return false
	if not await walk(d.stops[mid].pos+Vector3(-7.2,0,-5.3),.93,false):return false
	await face(d.stops[mid].pos+Vector3.UP*1.85)
	await capture("local")
	return true
