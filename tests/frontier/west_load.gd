extends "res://tests/frontier/west_mine.gd"
## Provision the later alloys as well as the two protective shields.

func collect_metal()->bool:
	var car:int=w.freight.vehicle
	drill=w.works.nearest("digger",cold_site)
	ice_depot=w.works.nearest("depot",cold_site)
	ice_bank=w.works.nearest("battery",cold_site)
	for i in 6:
		print("OUTPUT  ",w.ops.stock(ice_depot),"  ",w.net.machines[drill].status,"   ",w.net.machines[ice_bank].charge,"  suit ",w.pilot.reserve)
		if w.ops.stock(ice_depot).get("ilmenite",0)>=24:break
		if not await rest("5"):return false
	if not verify(w.ops.stock(ice_depot).get("ilmenite",0)>=24,"Buffer the alloy run at the mine"):return false
	if not await walk(frost(13,-5),.6,false) or not await walk(frost(13,6),.6,false):return false
	for i in 3:
		if not await cargo(ice_depot,"ilmenite",8):return false
		if not await cargo(car,"ilmenite",8,false):return false
	print("WEST  ",w.freight.cargo,"   ",w.freight.rover.load_kg," kg   ",w.pilot.reserve," s")
	if not verify(w.freight.cargo.get("ilmenite")==24,"Return with 288 kg of metal-bearing rock"):return false
	await face(w.freight.rover.position+Vector3.UP*1.4)
	await capture("03-homeward")
	if not await inspect_station(car) or not await pick("board"):return false
	await wait(45)
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	cold_site=w.pilot.pin.pos
	await close_leg(await collect_metal())
