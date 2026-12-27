extends "res://tests/frontier/eastbound.gd"
## Deliver the west ore. The controller orders should have been running
## through the long drive while the furnace waited for its missing metal.

func ore_to_store()->bool:
	var car:int=w.freight.vehicle
	var rover=w.freight.rover
	if not verify(w.freight.driving and w.freight.cargo.get("ilmenite")==24,"Intact shipment on return"):return false
	if not await run_to(149,41,3.5,true,3.):return false
	release()
	await wait(75)
	await tap(KEY_E)
	await wait(60)
	print("PARK ",rover.position,"   ",w.actor.position,"   ",w.pilot.reserve,"  s   ",w.freight.energy)
	if not verify(not w.freight.driving,"Park at the western gate"):return false
	rig()
	if not await cargo(car,"ilmenite",8):return false
	if not await stroll(-10,-11) or not await stroll(6,-10):return false
	if not await cargo(store,"ilmenite",8,false):return false
	print("FURNACE ",w.net.machines[furnace].status,"   ",w.net.machines[furnace].stock,"   ",w.pilot.reserve,"   crew ",w.career.crew)
	await face(w.works.sites[furnace].pos+Vector3.UP*1.7)
	await capture("01-working-yard")
	return await reload()

func deliver_shields()->bool:
	rig()
	for j in 8:
		var goods:Dictionary=w.ops.stock(store)
		print("SHIELDS  ",goods.get("shield",0),"  controls ",goods.get("controller",0),"   ",w.net.machines[furnace].status,"  ",w.net.machines[furnace].stock,"   reserve ",w.pilot.reserve)
		if goods.get("shield",0)>=2 and goods.get("controller",0)>=4:break
		if not await rest("ready"):return false
	if not await inspect_station(store):return false
	await capture("02-ready")
	if not await pick("hand"):return false
	await wait(88)
	print("HANDOFF  ",w.era(),"   ",w.career.deliveries,"  ",w.book.message,"  ",w.career.checks(w))
	await close_pages()
	if not verify(w.era()==5 and w.career.receipts.back().delivered=={"shield":2,"controller":4},"Unlock deep industry with one complete delivery"):return false
	if not await reload():return false
	await tap(KEY_TAB)
	if not await pick("orders") or not await pick("haul"):return false
	if not verify(w.book.rows.any(func(row):return row.id=="zircon" and row.readout=="×2"),"Quote both zircon deliveries together"):return false
	await tap(KEY_DOWN)
	await capture("03-next-expedition")
	await close_pages()
	return true

func exercise()->void:
	if not await join_campaign():finish();return
	if w.freight.driving and not await ore_to_store():await close_leg(false);return
	if "--unload" in OS.get_cmdline_user_args():await close_leg(true)
	else:await close_leg(await deliver_shields())
