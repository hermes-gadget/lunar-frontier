extends "res://tests/frontier/ground_crew.gd"
## All three flights watch the live orbital sequence and check the cost
## after the director returns camera control to the engineer.
func fly(number:int)->bool:
	rig()
	var pad_id:int=w.works.nearest("pad",origin)
	var m:Dictionary=w.port.manifests[pad_id]
	if not verify(w.port.flights==number-1 and w.port.loaded(pad_id) and m.paid==w.port.PARTS,"Fresh paid manifest"):return false
	var reason:String=w.port._launch_hold(pad_id)
	if not verify(reason.is_empty(),"Clearance "+reason):return false
	var watch:float=w.elapsed
	var reserve:float=w.pilot.reserve
	await tap(KEY_TAB)
	if not await pick("port") or not await pick("launch"):return false
	if not verify(w.port.live_voyage(),"Accept flight order %d"%number):return false
	var moments:=[14,24,33,55,68,77]
	if number==3:moments.append_array([87,96,104])
	var clock:=0
	for instant in moments:
		await wait((instant-clock)*60)
		clock=instant
		if not verify(w.port.live_voyage(),"Live camera at %d s"%clock):return false
		await capture("harrier-%02d-%03d"%[number,instant])
	await wait(235)
	print("DOCKED ",w.port.flights,"  ",w.career.name_for(),"   ",w.pilot.reserve,"  ",w.port.history)
	if not verify(not w.port.in_flight() and w.port.flights==number and w.port.history.size()==number,"One docking per paid order"):return false
	if not verify(w.port.history.back().spent==w.port.PARTS and not w.port.loaded(pad_id),"Paid flight, no duplicated load"):return false
	if not verify(w.elapsed-watch>=78. and w.pilot.reserve>reserve-8.,"Factory clock runs during film with protected operator"):return false
	if number==1:
		if not verify(w.career.era==8,"Qualify for service after the first flight"):return false
		await tap(KEY_TAB)
		if not await pick("port") or not await pick("auto"):return false
		if not verify(m.automatic,"Enable automatic resupply"):return false
		await capture("116-automatic")
		await close_pages()
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await capture("flight-%02d"%number)
	await close_pages()
	if not await reload():return false
	return verify(w.port.flights==number and w.port.history.size()==number and w.port.manifests[pad_id].automatic,"Restore paid flight history and automatic turnaround")

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await fly(1))
