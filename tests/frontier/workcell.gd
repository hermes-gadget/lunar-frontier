extends "res://tests/frontier/foundry.gd"
## Conventional powered workshop with two-way conveyor paths to one stockroom.

func cold_start()->bool:
	if not await stroll(17,-9) or not await stroll(5,-9):return false
	if not await inspect_station(bank):return false
	if not await pick("prime"):return false
	var level:float=w.net.machines[bank].charge
	if not verify(level>.91 and level<=.94,"Emergency input into the grid"):return false
	await capture("60-crank")
	await close_pages()
	await wait(80)
	if not verify(w.works.power(miner),"Restart surface miner"):return false
	if not await stroll(5,-4):return false
	for i in 3:
		if w.net.machines[miner].stock.get("ore",0)>=9:break
		if not await rest("1"):return false
	if not await cargo(miner,"ore",9):return false
	if not await craft("frame",1) or not await craft("plate",7):return false
	if not await stroll(17,-7):return false
	if not await place("depot",yard(Vector3(12,0,-16)),0,"61-hub"):return false
	store=last_id
	if not await wire("power",store,mill):return false
	await tap(KEY_ESCAPE)
	await wait(75)
	print("DEPOT  ",w.net.machines[store].status," reserve ",w.net.machines[bank].charge)
	return verify(w.works.power(store),"Working hub")

func loop()->bool:
	if not await stroll(17,-8):return false
	for station in [press_id,mill,furnace]:
		if station==furnace and not await stroll(6,-9):return false
		if not await wire("belt",store,station,"62-send-"+str(station)):return false
		if not await wire("belt",station,store,"63-return-"+str(station)):return false
	if not await wire("belt",miner,store,"64-feed"):return false
	await tap(KEY_ESCAPE)
	await wait(90)
	print("BELTS  ",w.net.links.size(),"  ",w.net.machines[store].stock,"  ",w.pilot.cargo,"  ",w.pilot.reserve)
	if not await reload():return false
	return true

func workshop()->bool:
	if not await foundry():return false
	rig()
	if store==0:
		if not await cold_start():return false
		if "--through-hub" in OS.get_cmdline_user_args():return true
	return await loop()

func exercise():
	if not await join_campaign():
		finish()
		return
	await close_leg(await workshop())
