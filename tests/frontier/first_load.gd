extends "res://tests/frontier/frozen.gd"
## Dispatch the first lot in the player's rover before automating the line.
func wait_for_ice()->bool:
	var supply:Dictionary=w.ops.stock(ice_depot)
	var m:Dictionary=w.net.machines[drill]
	print("SHIFT starts ",w.elapsed,"  ice ",supply,"  recipe ",m.recipe," ",w.net.recipes[m.recipe].seconds,"  suit ",w.pilot.reserve)
	for j in 3:
		if w.ops.stock(ice_depot).get("ice",0)>=20:break
		if not await rest("5"):return false
		var cabin:Dictionary=w.hab.inspect(home)
		print("YIELD  ",w.ops.stock(ice_depot),"  bank ",w.net.machines[ice_bank].charge,"  mine ",m.status,"  crew ",w.career.stable,"  H01 ",cabin.status,"  backup ",cabin.charge)
		if not verify(cabin.safe and w.career.stable>120.,"Crewed H01 breathing while field mine runs"):return false
		if w.pilot.reserve<750.:break
	if not verify(w.net.produced.get("ice",0)>=12,"Surface mine meets the programme floor"):return false
	if not await walk(frost(12,2.6),.6,false):return false
	var car:int=w.freight.vehicle
	for i in 2:
		if not await cargo(ice_depot,"ice",10):return false
		if not await cargo(car,"ice",10,false):return false
	await wait(10)
	await face(w.freight.rover.position+Vector3.UP*1.25)
	await capture("120-first-haul")
	return verify(w.freight.rover.load_kg==220. and w.pilot.reserve>540.,"220 kg of ice with time for the return trip")

func exercise():
	if not await join_campaign():finish();return
	cold_site=w.works.sites[w.works.nearest("digger",w.actor.position)].pos
	drill=w.works.nearest("digger",cold_site)
	ice_depot=w.works.nearest("depot",cold_site)
	ice_bank=w.works.nearest("battery",cold_site)
	await close_leg(await wait_for_ice())
