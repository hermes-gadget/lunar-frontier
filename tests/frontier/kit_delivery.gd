extends "res://tests/frontier/tern_kit.gd"
## Take the drive kit back across the ridge and commission at the mine.

func ship_kit()->bool:
	if not await cargo(store,"hauler",1):return false
	if not await stroll(6,-10) or not await stroll(-9,-10) or not await stroll(-22,-8):return false
	if not await walk(surface(w.works.sites[home].pos+Vector3(27,0,16)),.65):return false
	if not await pit_stop(true,true):return false
	var car:int=w.freight.vehicle
	if not await stroll(-9,-10) or not await stroll(-11,-14):return false
	if not await inspect_station(car):return false
	if w.pilot.pin.has("trace") and not await pick("follow"):return false
	if not await pick("follow"):return false
	if not verify(w.pilot.pin.get("trace")==1,"Follow saved outward trail"):return false
	await capture("146-new-duty")
	if not await pick("board"):return false
	await wait(75)
	if not verify(w.freight.driving and w.pilot.cargo.get("hauler")==1,"Spare kit on board"):return false
	return await reload()

func turnaround()->bool:
	var r=w.freight.rover
	await wait(60)
	print("BOARD ",_position(r),"   kit ",w.pilot.cargo,"   cargo ",w.freight.cargo)
	if r.position.z<46.:
		key(KEY_S,true)
		key(KEY_D,true)
		for i in 185:
			await wait(2)
			if r.rotation.y>deg_to_rad(43.):key(KEY_D,false)
			if r.position.z>50.:break
		key(KEY_D,false)
		key(KEY_S,false)
		key(KEY_SPACE,true)
		await wait(145)
		key(KEY_SPACE,false)
	print("CLEAR ",_position(r))
	if not await run_to(135.,63.,3.9,false,4.):return false
	if not await run_to(117.,60.,4.5,false,4.):return false
	release()
	return true

func exercise():
	if not await join_campaign() or not stations():finish();return
	if not w.freight.driving and not await ship_kit():await close_leg(false);return
	if "--board" in OS.get_cmdline_user_args():await close_leg(true);return
	await close_leg(await turnaround() and await follow_route(false,110.,147))
