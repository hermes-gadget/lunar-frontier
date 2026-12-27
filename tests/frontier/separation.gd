extends "res://tests/frontier/return_ore.gd"
## Expand the production loop into the spare lane east of the press.
## Nickel and zircon must still move from the deck into the yard.

func towards_store(inward:bool)->bool:
	var steps:=[Vector2(13.8,-38.),Vector2(14.2,-27.),Vector2(14.7,-21.)]
	if not inward:steps.reverse()
	for p in steps:
		if not await stroll(p.x,p.y):return false
	if not inward:return await walk(w.freight.rover.position,5.)
	return true

func unload_ore()->bool:
	var car:int=w.freight.vehicle
	if not verify(w.freight.driving and w.freight.cargo==ORES,"Loaded rover at the north gate"):return false
	await tap(KEY_E)
	await wait(75)
	rig()
	if not verify(not w.freight.driving,"Disembark in the industrial district"):return false
	print("PARK  ",w.actor.position-origin,"   ",w.freight.rover.position-origin,"   ",w.pilot.cargo)
	await face(w.net.machines[store].pos+Vector3.UP)
	await capture("29-gate")
	if not await cargo(car,"zircon",6) or not await towards_store(true):return false
	if not await cargo(store,"zircon",6,false) or not await cargo(store,"plate",4,false):return false
	if not await towards_store(false) or not await cargo(car,"nickel",8):return false
	if not await towards_store(true) or not await cargo(store,"nickel",8,false):return false
	await face(w.net.machines[store].pos+Vector3.UP)
	await capture("29-unload")
	var s:Dictionary=w.net.machines[store]
	print("UNLOAD  ",s.stock,"  pack  ",w.pilot.cargo,"  ",w.pilot.reserve)
	if not verify(w.freight.cargo.is_empty() and w.career.Supply.shortfall(ORES,s.stock).is_empty(),"Both deliveries made without loss"):return false
	if not await stroll(18,-21.) or not await stroll(18,-10) or not await stroll(6,-10):return false
	if not await stroll(5,-6) or not await order_batch(press_id,"filter",1):return false
	return await reload()

func plant_separator()->bool:
	rig()
	# Skipping the optional field expedition also skips its spare frames.
	var frames:=maxi(0,3-int(w.ops.stock(store).get("frame",0))-int(w.pilot.cargo.get("frame",0)))
	if frames and not await order_batch(press_id,"press",frames):return false
	for i in 5:
		if w.ops.stock(store).get("filter",0)>=2 and w.ops.stock(store).get("frame",0)+w.pilot.cargo.get("frame",0)>=3:break
		if not await rest("1"):return false
	if not verify(w.ops.stock(store).get("filter",0)>=2,"Filters made from the ceramic in store"):return false
	if not await stroll(6,-10) or not await stroll(12,-10):return false
	if not await place("separator",yard(Vector3(18,0,-8)),0,"30-column"):return false
	var column:int=last_id
	if not await wire("power",store,column):return false
	await tap(KEY_ESCAPE)
	if not await wire("belt",store,column) or not await wire("belt",column,store):return false
	await tap(KEY_ESCAPE)
	if not await order_batch(column,"argon",1) or not await order_batch(column,"zirconia",1):return false
	if not await wire("pipe",column,furnace):return false
	await tap(KEY_ESCAPE)
	if not await stroll(18,-10) or not await stroll(18,-21.):return false
	stack_id=w.works.nearest("electrolyser",origin)
	if not await wire("pipe",stack_id,furnace,"31-feed"):return false
	await tap(KEY_ESCAPE)
	if not await stroll(24,-21.5) or not await order_batch(stack_id,"electrolyser",1):return false
	return await reload()

func yard_reading()->void:
	print("SURVEY ",snappedf(w.elapsed,.1),"   oxygen ",roundi(w.pilot.reserve),"   ",w.visor.sub)
	for kind in ["smelter","separator","assembler","electrolyser","purifier","depot"]:
		var id:int=w.works.nearest(kind,origin if kind!="depot" else w.works.sites[store].pos)
		var m:Dictionary=w.net.machines[id]
		var s:Dictionary=m.stock.duplicate()
		if id==store:
			for k in s.keys():
				if k not in ["superalloy","bit","cermet","titanium","nickel","zircon","zirconia","gear","steel","nickel_bar"]:s.erase(k)
		print("PROD ",id," ",m.recipe,"  ",m.jobs.size()," ",m.status,"  ",s,"   ",m.batch)

func process_metals()->bool:
	rig()
	yard_reading()
	if not await plan_shipment():return false
	if not await queue_at(mill,"32-bits"):return false
	if not await stroll(18,-21.) or not await stroll(18,-10) or not await stroll(6,-10):return false
	if not await queue_at(furnace,"33-alloy"):return false
	yard_reading()
	return await reload()

func shipment()->bool:
	rig()
	for cycle in 12:
		yard_reading()
		if w.ops.stock(store).get("superalloy",0)>=6 and w.ops.stock(store).get("bit",0)>=2:break
		if not await rest("5" if cycle==0 else "1"):return false
	if not verify(w.ops.stock(store).get("superalloy",0)>=6 and w.ops.stock(store).get("bit",0)>=2,"Sorted parts and superalloy reach the yard"):return false
	if not await inspect_station(store) or not await pick("hand"):return false
	await close_pages()
	await wait(90)
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await capture("34-independence")
	await close_pages()
	if not verify(w.career.era==6,"Industrial Independence begins"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	if "--process" in OS.get_cmdline_user_args():await close_leg(await process_metals());return
	if "--shipment" in OS.get_cmdline_user_args():await close_leg(await shipment());return
	if w.freight.driving and not await unload_ore():await close_leg(false);return
	if "--stores" in OS.get_cmdline_user_args():await close_leg(true)
	else:await close_leg(await plant_separator())
