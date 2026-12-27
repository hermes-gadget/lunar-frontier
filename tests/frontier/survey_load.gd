extends "res://tests/frontier/survey_works.gd"
## Pick up the completed borer at the hub before loading for the eastern
## expedition. A belt moves the finished parts back from the precision cell.
func collect_drive()->bool:
	rig()
	await wait(18)
	for i in 8:
		var due:Dictionary=w.career.Supply.shortfall(GALLERY,w.works.available(w.actor.position))
		print("PARTS ",due,"  ",w.net.machines[furnace].status,"  ",w.net.machines[press_id].status,"  ",w.net.machines[mill].status)
		if due.is_empty():break
		if w.pilot.reserve<650.:break
		if not await rest("ready"):return false
	account("READY")
	if not await pack_list("13-mobile"):return false
	print("FIELD KIT ",w.pilot.cargo,"   ",w.pilot.load_kg()," kg   ",w.pilot.reserve," s")
	if not verify(w.career.Supply.shortfall(GALLERY,w.pilot.cargo).is_empty(),"All expedition parts packed"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await collect_drive())
