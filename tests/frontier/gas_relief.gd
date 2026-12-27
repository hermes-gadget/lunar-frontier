extends "res://tests/frontier/turnaround.gd"
## Alternate branch from transfer_tanker. Start hydrogen first to reproduce
## the blocked feeder, then recover using only the existing queue controls.
func recover()->bool:
	if not await stage_chiller(24,false):return false
	var source:Dictionary=w.net.machines[stack_id]
	var id:int=w.works.nearest("cold",origin)
	var plant:Dictionary=w.net.machines[id]
	for i in 12:
		if source.status=="Output blocked" and plant.status=="Needs Hydrogen":break
		if w.pilot.reserve<765.:break
		if not await rest("5" if w.pilot.reserve>1080. else "1"):return false
	cryo_state(id)
	if not verify(source.status=="Output blocked" and plant.status=="Needs Hydrogen","Recreate the full oxygen buffer"):return false
	if not await inspect_station(id) or not await pick("config"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	var b=w.book
	var tip:String=b.current().details.get("guidance","")
	print("HELP  ",tip)
	await capture("01-choked")
	if not verify("02" in tip and "Oxygen" in tip and "Run next" in tip,"Explain the co-product filling the feeder"):return false
	var future:int=plant.jobs[1].id
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(b.current().id=="next" and b.context.get("moving",0)==future and plant.jobs[1].id==future,"Jump to the correct order without changing production"):return false
	await capture("01-review")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(b.current().note=="Clears feeder %03d"%stack_id,"Select the matching relief order"):return false
	await capture("02-unload")
	await pad(JOY_BUTTON_X)
	if not verify(b.current().id=="next" and plant.jobs[1].id==future,"Review before reordering"):return false
	await pad(JOY_BUTTON_A)
	if not verify(plant.jobs[0].id==future and plant.recipe=="oxygen_liquid","Prioritise the gas in excess"):return false
	await close_pages()
	if not await check_fill(true):return false
	return verify(w.port.flights==2 and w.career.era==8,"Recover without a premature launch")

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await recover())
