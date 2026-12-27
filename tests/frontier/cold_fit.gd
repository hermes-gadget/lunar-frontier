extends "res://tests/frontier/dewar.gd"
## Pull every part through the existing presses, furnace, wet line and mill.
func pressure_vessels()->bool:
	rig()
	var needed:Dictionary=w.works.target_items(w.pilot.checklist)
	var centre:Vector3=w.works.sites[home].pos
	if not await pipe_walk(18,-21) or not await stroll(18,-12) or not await stroll(3,-12):return false
	if not await pipe_walk(-2,-10) or not await stroll(-4,-14):return false
	if not await stroll(-14,-13) or not await walk(yard(Vector3(-22,0,-12)),1.):return false
	if not await walk(surface(centre+Vector3(27,0,16)),.9) or not await enter_home(true):return false
	await capture("63-off-shift")
	var remaining:Dictionary=w.career.Supply.shortfall(needed,w.ops.stock(store))
	for i in 16:
		if remaining.is_empty():break
		print("CHILLER  ",remaining,"   ",w.pilot.reserve)
		if w.pilot.reserve<340.:break
		if not await rest("5" if i in [0,1] else "1"):return false
		remaining=w.career.Supply.shortfall(needed,w.ops.stock(store))
		if not remaining.is_empty():machine_report()
	if not remaining.is_empty():
		yard_reading()
		print("STORED  ",w.ops.stock(store))
	if not verify(remaining.is_empty(),"All cryogenic equipment in the depot"):return false
	if not await exit_hearth():return false
	if not await walk(surface(centre+Vector3(27,0,16)),.65):return false
	if not await walk(yard(Vector3(-22,0,-12)),.9) or not await stroll(-14,-13):return false
	if not await stroll(-4,-14) or not await stroll(-2,-10):return false
	if not await pipe_walk(4,-12) or not await stroll(8,-12):return false
	await tap(KEY_TAB)
	if not await pick("packing") or not await highlight("collect"):return false
	await capture("63-load")
	await pad(JOY_BUTTON_A)
	await close_pages()
	print("CARRY ",w.pilot.cargo,"   ",w.pilot.load_kg()," kg")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await pressure_vessels())
