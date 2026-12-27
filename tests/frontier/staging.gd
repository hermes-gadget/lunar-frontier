extends "res://tests/frontier/assembly.gd"
## On a fork of the production run, carry the last load to the furnace
## instead of using the intake belt, then load several jobs with a controller.
func stage_inputs()->bool:
	rig()
	if not await exit_hearth():return false
	if not await walk(yard(Vector3(-9,0,-10)),.85):return false
	if not await stroll(6,-11):return false
	if not await inspect_station(furnace) or not await pick("config"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	var m:Dictionary=w.net.machines[furnace]
	var bill:Dictionary=w.net.queue_missing(furnace)
	print("STAGE  ",m.recipe,"  ",m.jobs,"  need ",bill," cargo ",w.pilot.cargo)
	if not verify(w.book.tab==3 and m.jobs.size()>1,"Production queue active"):return false
	await capture("01-jobs")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="transfer" and w.book.tab==1,"Open queue inputs from a controller"):return false
	await capture("02-needed")
	var old:Dictionary=w.pilot.cargo.duplicate()
	if not verify(w.book.current().id=="supply","One action to load queued products"):return false
	await pad(JOY_BUTTON_A)
	await capture("03-packed")
	print("FURNACE  ",m.stock,"   still need ",w.net.queue_missing(furnace),"   ",w.book.message)
	for key in ["basalt","silica"]:
		var wanted:int=mini(bill.get(key,0),old[key])
		if not verify(w.pilot.cargo.get(key,0)==old[key]-wanted,"Move requested "+key):return false
	if not verify(w.pilot.load_kg()<w.pilot.mass(old) and w.pilot.cargo.get("cell",0)==old.cell,"Only needed inputs moved"):return false
	var remains:Dictionary=w.pilot.cargo.duplicate()
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.cargo==remains,"Repeated load does not duplicate products"):return false
	await close_pages()
	return await reload()

func exercise():
	if not await join_campaign():finish();return
	await close_leg(await stage_inputs(),false)
