extends "res://tests/frontier/silica_kit.gd"
## Two right-angle junctions carry a three-span line over the northern rise.
const SHOULDER:=Vector3(7,0,1)
const NORTH_GATE:=Vector3(139,0,25)
const WEST_GATE:=Vector3(145,0,47)

func dig_glass()->bool:
	rig()
	for point in [LOW_RELAY,HIGH_RELAY]:
		if not await walk(surface(point+SHOULDER),.88):return false
		if not await place("junction",surface(point),3,"84-transfer" if point==LOW_RELAY else ""):return false
		if not verify(w.works.sites[last_id].pos.distance_to(surface(point))<1.1,"Junction on surveyed ground"):return false
	var strike:=await survey("silica",true)
	if strike.is_empty() or not verify(strike.pos.distance_to(surface(GLASS_PIT))<3.,"Reacquire the glass seam"):return false
	if not await walk(surface(strike.pos+SHOULDER),.82):return false
	if not await place("digger",strike.pos,3,"85-digger"):return false
	if not verify(w.net.machines[last_id].ore=="silica","Correct digger on the northern seam"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await dig_glass())
