extends "res://tests/frontier/analysis_bench.gd"
## Four cycles consume 96 kg. One recovered frame needs 8 kg of residue.
## Verify against the press's own counter, even when the belt clears it.

func service()->bool:
	if not await inspect_station(press_id):return false
	for i in 3:
		if w.book.tab==2:break
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
	return verify(w.book.tab==2,"Service page")

func recover_mass()->bool:
	var serial:String=w.ops.fragments.find_key("inclusion")
	if not await walk(w.works.sites[home].pos,.45,false):return false
	if not await exit_hearth() or not await stockroom():return false
	if not await walk(yard(Vector3(5,0,-4)),1.5,false):return false
	if not await service() or not await pick("inclusion"):return false
	var m:Dictionary=w.net.machines[press_id]
	if not verify(m.recovery==1 and w.ops._part_ids[press_id].inclusion==[serial] and serial not in w.ops.fragments,"Fit inclusion at the press"):return false
	if not verify(w.works.can_remove(press_id).contains("calibration"),"Recover the installed part before salvage"):return false
	await capture("01-calibration")
	await close_pages()
	var made:int=m.made.get("frame",0)
	if not await order_batch(press_id,COMPACT,4,"02-four-cycles"):return false
	if not await reload():return false
	m=w.net.machines[press_id]
	if not verify(m.recovery==1 and m.recipe==COMPACT and w.ops._part_ids[press_id].inclusion==[serial],"Resume a real order with a fitted sample"):return false
	for i in 6:
		if m.jobs.is_empty():break
		print("PRESS  ",m.status,"   ",m.stock,"   ",m.progress,"   ",m.jobs.front().remaining,"   ",m.residue)
		if not await rest("1"):return false
	print("RECLAIMED   ",m.made.get("frame",0)-made," frames   ",m.status,"  ",m.stock,"   ",m.residue)
	if not verify(m.jobs.is_empty() and m.made.get("frame",0)==made+9 and m.residue.get(COMPACT)==0.,"8 frames and one from waste"):return false
	if not await service():return false
	for i in w.book.rows.size():
		if w.book.current().id=="inclusion":break
		await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_X)
	if not verify(m.recovery==0 and w.ops.fragments.get(serial)=="inclusion","Recover the original sample from Service"):return false
	await close_pages()
	if not await science_page(2):return false
	await capture("03-recovered")
	await close_pages()
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	rig()
	await close_leg(await recover_mass())
