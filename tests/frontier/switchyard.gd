extends "res://tests/frontier/switchyard_shift.gd"
## Site the receiving platform off the end of the factory. The train should
## never fill the workshop with raw ore faster than the furnaces can use it.
const DELIVERY:=Vector3(134,0,45)
const LOADER:=Vector3(-2476,0,185)
const PASS:=Vector3(-1280,0,135)
const YARD_BUS:=Vector3(134,0,32)

func collect_lot(id:int,kit:Dictionary)->bool:
	for k:String in kit:
		if not await cargo(id,k,kit[k]):return false
	print("LOT ",w.pilot.mass(w.pilot.cargo)," kg ",w.pilot.cargo)
	return true

func receiving()->bool:
	rig()
	if not await intake("ilmenite",24):return false
	if not await collect_lot(store,{"frame":6,"plate":4,"wire":8,"cable":2,"railstock":1}):return false
	if not await stroll(3,-12) or not await pipe_walk(-2,-10) or not await stroll(-4,-14):return false
	if not await stroll(-16,-13):return false
	if not await place("depot",surface(Vector3(145,0,49)),0,"122-buffer"):return false
	var hub:=last_id
	# This sidings depot is also within reach of the Tern terminal. Keep
	# its storage clear of the ice shipments before supplying grid power.
	if not await inspect_station(hub) or not await pick("limits"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("ice") or not await pick("stop"):return false
	if not verify(w.net.machines[hub].limits.get("ice")==0,"Reserve the new store for ore"):return false
	await capture("122-priority")
	await close_pages()
	if not await stroll(-27,-22):return false
	if not await place("pylon",surface(YARD_BUS)):return false
	var pole:=last_id
	if not await stroll(-27,-21):return false
	if not await place("station",surface(DELIVERY),1,"123-platform"):return false
	var railhead:=last_id
	if not await span("power",railhead,pole,[Vector3(139,0,37)],"",8.):return false
	if not await span("power",pole,hub,[Vector3(141,0,42)],"",5.):return false
	if not await stroll(-16,-13):return false
	var reserve:int=w.works.nearest("battery",origin+Vector3(-6,0,-8))
	if not await span("power",reserve,pole,[Vector3(139,0,37)],"124-traction",14.):return false
	if not await stroll(-25,-16):return false
	if not await target(hub):return false
	await tap(KEY_T)
	if not await pick("belt") or not await target(hub):return false
	await tap(KEY_E)
	if not verify(w.work.start==hub,"Begin the discharge belt"):return false
	if not await stroll(-14,-13) or not await stroll(-4,-14) or not await stroll(-2,-10):return false
	if not await pipe_walk(4,-12) or not await stroll(8,-12):return false
	if not await target(store):return false
	await capture("125-unload")
	if not verify(w.work.problem=="","Return ore to workshop   "+w.work.problem):return false
	await tap(KEY_E)
	await tap(KEY_ESCAPE)
	var belt:Dictionary=w.net.links.values().back()
	if not verify(belt.a==hub and belt.b==store and belt.kind=="belt","Discharge conveyor"):return false
	await wait(90)
	if not verify(w.works.power(railhead) and w.works.power(hub),"Station and new store on the factory grid"):return false
	if not verify(hub in w.freight.transit.stores(railhead,"ilmenite"),"Local ore store in reach"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await receiving())
