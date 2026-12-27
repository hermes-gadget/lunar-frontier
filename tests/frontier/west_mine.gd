extends "res://tests/frontier/west_trail.gd"
## Use the same surface-miner equipment as at the first ice field. The
## payload has to come from the parked rover, far from any workshop.

func plant_west()->bool:
	if not verify(w.freight.driving and w.pilot.pin.get("item")=="ilmenite","Resume the west drive at a pinned metal deposit"):return false
	var car:int=w.freight.vehicle
	await tap(KEY_E)
	await wait(65)
	print("LANDFALL ",w.actor.position,"   seam ",cold_site,"  Kestrel ",w.freight.rover.position,"   suit ",w.pilot.reserve)
	await face(cold_site)
	await capture("01-black-sands")
	for k in ["frame","plate","wire","glass","silica"]:
		if not await cargo(car,k,w.freight.cargo[k]):return false
	if not verify(w.freight.cargo=={"ice":10},"Only the earlier ice cargo remains"):return false
	if not await walk(frost(4.4,4.3),.64,false):return false
	if not await cut_ice():return false
	if not await walk(frost(5,-9),.72,false):return false
	if not await place("solar",frost(0,-15)):return false
	var array_id:=last_id
	if not await wire("power",ice_bank,array_id):return false
	await tap(KEY_ESCAPE)
	await wait(60)
	print("MINE  ",drill,"   ",w.net.machines[drill].recipe,"   bank ",w.net.machines[ice_bank].charge,"   pack ",w.pilot.cargo,"   site ",w.ops.stock(ice_depot))
	if not verify(w.works.power(drill) and "ilmenite" in w.net.machines[drill].recipe,"Produce ilmenite in the west"):return false
	await face(cold_site+Vector3.UP*1.6)
	await capture("02-wired")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	cold_site=w.pilot.pin.pos
	await close_leg(await plant_west())
