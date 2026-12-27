extends "res://tests/frontier/ice_trail.gd"
## Build directly from the stock driven across the rim. No unopened
## containers, spawned buildings, artificial time skip or added inventory.
var cold_site:Vector3
var drill:=0
var ice_depot:=0
var ice_bank:=0
var cold_port:=0

func frost(x:float,z:float)->Vector3:
	return surface(cold_site+Vector3(x,0,z))

func unload_frost()->bool:
	var car:int=w.freight.vehicle
	if not verify(w.freight.driving and w.freight.recording and w.freight.cargo.get("frame")==9,"Resume with the steel deck loaded"):return false
	await tap(KEY_E)
	await wait(60)
	print("ON FOOT ",w.actor.position,"   seam ",cold_site,"  Kestrel ",w.freight.rover.position,"   suit ",w.pilot.reserve)
	if not verify(not w.freight.driving and not w.freight.recording and w.freight.trail.size()>75,"Park with a recording"):return false
	await face(cold_site)
	await capture("116-blue")
	if not verify(w.pilot.pin.get("item")=="ice","Scanner bearing survived the journey"):return false
	if not await cargo(car,"frame",9):return false
	return await walk(frost(4.4,4.3),.6,false)

func cut_ice()->bool:
	if not await place("digger",cold_site,0,"117-auger"):return false
	drill=last_id
	if not await place("depot",frost(9,0)):return false
	ice_depot=last_id
	if not await wire("belt",drill,ice_depot):return false
	await tap(KEY_ESCAPE)
	if not await walk(frost(4,-5),.6,false):return false
	if not await place("battery",frost(0,-7)):return false
	ice_bank=last_id
	if not await wire("power",ice_bank,drill) or not await wire("power",drill,ice_depot):return false
	await tap(KEY_ESCAPE)
	if not await inspect_station(ice_bank) or not await pick("prime"):return false
	await close_pages()
	await wait(240)
	print("CUT ",w.net.machines[drill].status," ",w.net.machines[ice_depot].status," stock ",w.pilot.cargo)
	return verify(w.works.power(drill),"Miner on its own isolated circuit")

func ice_field()->bool:
	drill=w.works.nearest("digger",cold_site)
	ice_depot=w.works.nearest("depot",cold_site)
	ice_bank=w.works.nearest("battery",cold_site)
	if not await walk(frost(5,-9),.72,false):return false
	if not await place("solar",frost(0,-15)):return false
	var panel_a:=last_id
	if not await place("solar",frost(10,-14),2):return false
	var panel_b:=last_id
	if not await wire("power",ice_bank,panel_a) or not await wire("power",panel_a,panel_b):return false
	await tap(KEY_ESCAPE)
	if not await walk(frost(11,-6),.72,false):return false
	if not await place("mast",frost(16,-7)):return false
	var relay:=last_id
	if not await wire("power",panel_b,relay):return false
	await tap(KEY_ESCAPE)
	if not await walk(frost(13,-3),.65,false):return false
	if not await place("terminal",frost(19,4),0,"118-exchange"):return false
	cold_port=last_id
	if not await wire("power",ice_depot,cold_port):return false
	await tap(KEY_ESCAPE)
	await wait(55)
	var transit=w.freight.transit
	var quote:Dictionary=transit.proposal(cold_port,49)
	print("ICE TRANSFER ",cold_port,"  ",quote.get("length",0.)," issue ",quote.get("error","")," bill ",quote.get("cost",{}))
	print("ICE FIELD bank ",w.net.machines[ice_bank].charge,"  ",w.net.machines[drill].status,"  supply ",w.pilot.cargo,"  collected ",w.ops.stock(ice_depot))
	if not verify(quote.get("length",0.)>1300. and quote.cost=={"hauler":1},"Exchange accepts the drive"):return false
	for device in [ice_depot,drill,relay,cold_port]:
		if not verify(w.works.power(device),"Online equipment "+str(device)):return false
	await face(cold_site+Vector3.UP*2)
	await capture("119-extraction")
	return await reload()

func exercise():
	if not await join_campaign():finish();return
	cold_site=w.pilot.pin.get("pos",Vector3.ZERO)
	if w.freight.driving and not (await unload_frost() and await cut_ice()):
		await close_leg(false);return
	await close_leg(await ice_field())
