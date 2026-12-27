extends "res://tests/frontier/reclamation.gd"
## The standard route rejoins at the same yard without any rare item.
## A second radio mast and the first shield order precede the west traverse.

func normal_return()->bool:
	if not verify(w.net.learned.is_empty() and w.ops.fragments.is_empty(),"Standard industrial catalogue"):return false
	if not await exit_hearth():return false
	var seam:Dictionary=await survey("basalt",true)
	if seam.is_empty() or not await walk(seam.pos,3.):return false
	if not await harvest("basalt",4):return false
	if not await walk(surface(Vector3(-89,0,85)),1.):return false
	if not await walk(surface(Vector3(136,0,49)),.9):return false
	return await stroll(6,-10)

func cold_store()->bool:
	# Leave room for the next order. A full hub also stops deliveries
	# while the ice service is still carrying stock home.
	if not await inspect_station(store) or not await pick("limits"):return false
	for item in ["ice","ore"]:
		if not await pick(item) or not await pick("60"):return false
		if not verify(w.net.machines[store].limits.get(item)==60,"Limit incoming "+item):return false
	await close_pages()
	if not await cargo(store,"ore",6) or not await craft("wire",3) or not await craft("plate",3):return false
	if not await stroll(6,-16):return false
	if not await place("depot",yard(Vector3(5,0,-24)),0,"01-cold-store"):return false
	var extra:=last_id
	if not await wire("power",store,extra):return false
	await tap(KEY_ESCAPE)
	await tap(KEY_T)
	if not await pick("belt"):return false
	await tap(KEY_Q)
	if not await pick("filter") or not await pick("ice"):return false
	await capture("02-ice-filter")
	await close_pages()
	if not verify(w.work.filter=="ice","Select ice before connecting a belt"):return false
	if not await wire("belt",store,extra,"03-separate"):return false
	await tap(KEY_ESCAPE)
	for i in 4:
		if w.ops.stock(extra).get("ice",0)>=24:break
		if not await rest("1"):return false
	print("ICE STORE ",extra," ",w.ops.stock(extra),"  hub ",w.net.total(w.ops.stock(store)),"  cargo ",w.pilot.cargo)
	if not verify(w.ops.stock(extra).size()==1 and w.ops.stock(extra).get("ice",0)>=24,"Move ice alone, leaving space for orders"):return false
	return await stroll(6,-10)

func connect_relay()->bool:
	if w.actor.comfortable:
		if not await normal_return():return false
	elif not await stroll(6,-10):return false
	if not verify(w.era()==4 and w.career.crew==2,"Staffed analysis room before the second mast"):return false
	if not await cold_store():return false
	if not await cargo(store,"basalt",4,false):return false
	if not await stroll(-1,-10) or not await stroll(-3,-13):return false
	if not await place("mast",yard(Vector3(-7,0,-17)),0,"01-yard-survey"):return false
	var tower:=last_id
	if not await wire("power",furnace,tower):return false
	await tap(KEY_ESCAPE)
	await wait(180)
	print("MASTS  ",w.career.powered_sites,"   ",w.works.sites[tower].pos,"  pack ",w.pilot.cargo)
	if not verify(w.works.power(tower) and w.career.powered_sites==2,"Two powered relays at separate settlements"):return false
	if not await stroll(-2,-10) or not await stroll(6,-10):return false
	if not await cargo(store,"wire",w.pilot.cargo.get("wire",0),false):return false
	if not await plan_shipment():return false
	var estimate:Dictionary=w.net.plan_bundle(w.career.outstanding(),w.era(),w.works.workshop_stock(w.actor.position).total)
	if not verify(estimate.missing=={"ilmenite":4},"Only ilmenite outstanding"):return false
	await capture("02-new-district")
	return await reload()

func relay_jobs()->bool:
	if not await stroll(5,-10) or not await queue_at(furnace,"03-refining"):return false
	if not await stroll(5,-6) or not await queue_at(press_id,"04-stock"):return false
	if not await stroll(18,-10) or not await queue_at(mill,"05-controllers"):return false
	for id in [furnace,press_id,mill]:
		var m:Dictionary=w.net.machines[id]
		print("QUEUE ",m.kind,"  ",m.jobs.map(func(job):return job.recipe+"x"+str(job.total)))
		if not verify(m.jobs.size()>=2,"Local jobs for "+m.kind):return false
	account("IRONWORKS")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	rig()
	var args:=OS.get_cmdline_user_args()
	if "--queue" not in args and not await connect_relay():await close_leg(false);return
	if "--mast" in args:await close_leg(true)
	else:await close_leg(await relay_jobs())
