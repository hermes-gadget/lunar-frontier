extends "res://tests/frontier/flight_racks.gd"
## The flight electronics exhausted local silica. Build an independent
## delivery line from the northern glass seam for port construction.
const GLASS_PIT:=Vector3(-58,0,-313)
const HIGH_RELAY:=Vector3(20,0,-195.5)
const LOW_RELAY:=Vector3(104,0,-78)

func glass_supply()->bool:
	rig()
	if not await stroll(6,-10):return false
	if not await cargo(store,"ore",9):return false
	if not await craft("frame",2) or not await craft("wire",5):return false
	if not await cargo(store,"ore",11) or not await craft("plate",11):return false
	print("MATERIALS ",w.pilot.cargo,"   ",w.pilot.load_kg()," kg")
	if not await stroll(3,-12) or not await pipe_walk(-2,-10) or not await stroll(-4,-14):return false
	if not await stroll(-14,-13) or not await walk(yard(Vector3(-22,0,-12)),1.):return false
	var strike:Dictionary=await survey("silica",true)
	if strike.is_empty() or not verify(strike.pos.distance_to(surface(GLASS_PIT))<3.,"Northern silica outcrop"):return false
	await face(strike.pos+Vector3.UP*1.8)
	await capture("83-glass")
	if not await walk(surface(Vector3(139,0,25)),.9):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await glass_supply())
