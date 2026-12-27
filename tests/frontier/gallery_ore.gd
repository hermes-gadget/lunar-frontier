extends "res://tests/frontier/east_rig.gd"
## Meter two short extractions. Both draw from the same emergency cells.
func gallery_run(ore:String,n:int)->bool:
	var id:int=w.works.nearest("bore",w.actor.position)
	if not verify(id>0 and w.net.machines[id].recipe==ore,"Borer seated on "+ore):return false
	var m:Dictionary=w.net.machines[id]
	if not await inspect_station(id) or not await pick("haul"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	var prices:Dictionary=w.book.haul.quote(w,w.career.era,8)
	print("THROUGH MARS  ",prices.total)
	await capture("23-cost-"+ore)
	await close_pages()
	if not await inspect_station(id):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("pace"):return false
	await close_pages()
	if not verify(m.pace==75,"Reduce the drive again for sustained operation without radiators"):return false
	if not await order_batch(id,ore,n,"24-batch-"+ore):return false
	if not await inspect_station(id) or not await pick("config"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	var details:String=w.book.current().description
	if not verify(details.contains("9.30 kW at 75% speed") and details.contains("204.0 s" if ore=="nickel" else "216.0 s"),"Show adjusted batch time and demand"):return false
	await capture("24-timing-"+ore)
	await close_pages()
	if ore=="zircon":
		# Leave the new borer cutting while making room for its output.
		var worksite:Vector3=w.actor.position
		if not await walk(PORTAL,1.4):return false
		if not await walk(w.freight.rover.position,5.):return false
		if not await cargo(w.freight.vehicle,"nickel",8,false):return false
		print("NICKEL  ",w.freight.cargo,"  ",w.freight.rover.load_kg)
		if not await walk(PORTAL,1.4) or not await walk(worksite,1.2):return false
		if not verify(m.stock.get(ore,0)>=1 and w.freight.rover.load_kg==96.,"Zircon recovery continues while loading nickel outside"):return false
	var reviewed:=false
	for i in 24:
		if m.jobs.is_empty():break
		if w.pilot.reserve<760.:
			await tap(KEY_I)
			await tap(KEY_E)
			if not await pick("gas"):return false
			await close_pages()
		if not await rest("1"):return false
		if not reviewed and not w.shift_warnings().is_empty():
			await tap(KEY_TAB)
			if not await pick("shift"):return false
			if not verify(w.book.rows.back().id=="alerts","Report the remote outage on the shift clock"):return false
			await capture("24-outage-"+ore)
			await close_pages()
			reviewed=true
		print("CUT  ",m.stock,"  ",m.status,"  ",m.progress,"   ",m.heat,"    ",w.net.grid.networks[m.bus].charge)
	if not verify(m.jobs.is_empty() and m.stock.get(ore)==n,"Extract the requested batch and stop"):return false
	if not await cargo(id,ore,n):return false
	await capture("25-cargo-"+ore)
	return await reload()

func leave_seam(id:int)->bool:
	if not await inspect_station(id):return false
	await tap(KEY_Q)
	if not await pick("remove"):return false
	await tap(KEY_ENTER)
	await wait(16)
	print("RECOVER ",id,"  ",w.pilot.cargo,"   ",w.pilot.load_kg()," kg   ",w.visor.sub)
	return verify(id not in w.works.sites,"Remove spent tool")

func move_rig()->bool:
	await wait(60)
	var id:int=w.works.nearest("bore",w.actor.position)
	var banks:=[]
	for uid in w.net.grid.networks[w.net.machines[id].bus].members:
		if w.works.sites[uid].kind=="battery":banks.append(uid)
	if not verify(banks.size()==2,"Both banks still in the cave") or not await leave_seam(id):return false
	var seam:Dictionary=await survey("zircon",true)
	if seam.is_empty():return false
	print("SECOND SEAM  ",seam.pos)
	if not await walk(seam.pos-ADIT*6.,.4,false):return false
	if not await place("bore",seam.pos,0,"26-second"):return false
	id=last_id
	for bank in banks:
		if not await wire("power",bank,id):return false
	await tap(KEY_ESCAPE)
	await wait(60)
	if not await inspect_station(id):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("pace"):return false
	await wait(60)
	await close_pages()
	var m:Dictionary=w.net.machines[id]
	print("SECOND  ",m.recipe,"  ",m.status,"   ",w.net.grid.networks[m.bus].charge)
	if not verify(m.powered and m.pace==90,"Reuse power reserve on the zircon seam"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	if "--second" in OS.get_cmdline_user_args():
		await close_leg(await gallery_run("zircon",6))
		return
	if w.pilot.cargo.get("nickel",0)==0 and not await gallery_run("nickel",8):await close_leg(false);return
	if "--first" in OS.get_cmdline_user_args():await close_leg(true)
	else:await close_leg(await move_rig())
