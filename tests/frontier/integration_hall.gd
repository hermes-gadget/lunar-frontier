extends "res://tests/frontier/orbital_shift.gd"
## Two walks to the flat bench behind the cold plant. The control room and
## pad weigh nearly a full pack together. Build the integration hall first.
const BAY:=Vector3(-2,0,-49)
const DISH:=Vector3(9,0,-64)
const APRON:=Vector3(35,0,-60)

func bring(kind:String)->bool:
	var cost:Dictionary=w.works.cards[kind].cost
	for k in cost:
		if not await cargo(store,k,cost[k]):return false
	print("HAUL ",kind,"   ",w.pilot.mass(w.pilot.cargo)," kg   ",w.pilot.cargo)
	return true

func behind_depot(back:=false)->bool:
	if back:
		if not await stroll(-14,-36) or not await stroll(-16,-29) or not await stroll(-16,-13):return false
		if not await walk(yard(Vector3(-4,0,-14)),1.25) or not await walk(yard(Vector3(-2,0,-10)),1.25):return false
		return await pipe_walk(3,-12) and await stroll(6,-10)
	if not await stroll(3,-12) or not await pipe_walk(-2,-10):return false
	if not await stroll(-4,-14) or not await stroll(-16,-13) or not await stroll(-16,-29):return false
	return await stroll(-14,-36) and await stroll(0,-36)

func hall()->bool:
	rig()
	if not await cargo(store,"ore",1) or not await craft("wire",1):return false
	if not await bring("assembly_hall") or not await behind_depot():return false
	if not await place("assembly_hall",yard(BAY),0,"99-hall"):return false
	var reserve:int=w.works.nearest("depot",yard(Vector3(5,0,-24)))
	if not await wire("power",reserve,last_id,"100-hall-feed"):return false
	await tap(KEY_ESCAPE)
	if not await behind_depot(true):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await hall())
