extends "res://tests/frontier/avionics.gd"
## Let the five stations exchange their products while the engineer
## is off shift. Visit the depot in person to file the delivery.
func back_to_air()->bool:
	var centre:Vector3=w.works.sites[home].pos
	if not await stroll(18,-12) or not await stroll(3,-12):return false
	if not await pipe_walk(-2,-10) or not await stroll(-4,-14):return false
	if not await stroll(-14,-13) or not await walk(yard(Vector3(-22,0,-12)),1.):return false
	return await walk(surface(centre+Vector3(27,0,16)),.9) and await enter_home(true)

func out_to_work()->bool:
	var centre:Vector3=w.works.sites[home].pos
	if not await exit_hearth():return false
	if not await walk(surface(centre+Vector3(27,0,16)),.65):return false
	if not await walk(yard(Vector3(-22,0,-12)),.9) or not await stroll(-14,-13):return false
	if not await stroll(-4,-14) or not await stroll(-2,-10):return false
	return await pipe_walk(4,-12) and await stroll(8,-12)

func work_shift(label:String,limit:int,local_depots:=false)->bool:
	var targets:Dictionary=w.works.target_items(w.pilot.checklist)
	var old:=[]
	var stalled:=0
	for cycle in limit:
		var ready:Dictionary=w.works.available(w.net.machines[store].pos) if local_depots else w.ops.stock(store)
		var due:Dictionary=w.career.Supply.shortfall(targets,ready)
		if due.is_empty():return true
		print(label,"  ",cycle+1,"   ",due,"   ",w.pilot.reserve)
		var state:=[w.net.produced.duplicate(),ready.duplicate()]
		stalled=stalled+1 if state==old else 0
		if stalled>=3:break
		old=state
		if not await rest("5"):return false
		machine_report()
	account("STATUS")
	var stock:Dictionary=w.works.available(w.net.machines[store].pos) if local_depots else w.ops.stock(store)
	return verify(w.career.Supply.shortfall(targets,stock).is_empty(),"Remaining parts for "+label)

func hand_in()->bool:
	rig()
	if not await back_to_air():return false
	if not await work_shift("INSTRUMENTS",19):return false
	if not await out_to_work():return false
	if not await inspect_station(store) or not await highlight("hand"):return false
	await capture("81-instruments")
	await pad(JOY_BUTTON_A)
	await close_pages()
	await wait(90)
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await capture("82-gateway")
	await close_pages()
	print("STAFF  ",w.career.name_for(),"   ",w.career.outstanding())
	if not verify(w.career.era==7,"Gateway begins"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await hand_in())
