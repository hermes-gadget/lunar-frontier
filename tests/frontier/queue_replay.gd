extends "res://tests/frontier/settler.gd"
## Start with a disposable copy of the stalled Stator winding quick.lfc.
## Ordinary controls only. The F5 / F9 check overwrites the disposable copy.
const CELL:=24

func _queue()->bool:
	if not await inspect_station(CELL) or not await pick("config"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	return verify(w.book.tab==3 and w.book.page=="configure","Enter the station queue")

func rescue()->bool:
	var m:Dictionary=w.net.machines.get(CELL,{})
	if not verify(m.get("recipe")=="winding" and m.jobs.size()==14 and m.jobs.back().recipe=="coil","The stalled fourteen-order station"):return false
	if not verify(m.stock.get("wire")==4 and m.jobs[0].remaining==1 and m.jobs[0].total==2 and m.status=="Needs Field coil","Inputs and finished winding preserved"):return false
	var stock:Dictionary=m.stock.duplicate()
	var plan:Array=m.jobs.duplicate(true)
	var chosen:Dictionary=plan.pop_back()
	var before:int=m.completed
	var produced:Dictionary=m.made.duplicate()
	if not await _queue():return false
	if not verify("Select 14" in w.book.current().description,"Stalled recipe points to the correct numbered order"):return false
	await capture("01-stalled")
	await pad(JOY_BUTTON_DPAD_UP)
	if not verify(w.book.current().id=="job/"+str(chosen.id) and "Run next" in w.book.current().aux,"Last waiting order offers Run next"):return false
	await capture("02-waiting")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.current().id=="next" and m.jobs.back().id==chosen.id,"Open the move panel before changing production"):return false
	await capture("03-run-next")
	await pad(JOY_BUTTON_A)
	plan.push_front(chosen)
	if not verify(m.jobs==plan and w.book.current().id=="job/"+str(chosen.id) and m.recipe=="coil","Selected order moves to first and keeps focus"):return false
	await capture("04-promoted")
	await wait(58)
	if not verify(m.progress>0. and m.batch=={"wire":2} and m.stock.wire==2,"First coil in progress"):return false
	await close_pages()
	if not await reload():return false
	m=w.net.machines[CELL]
	if not verify(m.jobs==plan and m.batch=={"wire":2} and m.stock.wire==2,"Stable non-monotonic IDs and batch survive reload"):return false
	if not await _queue():return false
	await capture("05-reloaded")
	await close_pages()
	await tap(KEY_TAB)
	if not await pick("shift") or not await pick("1"):return false
	for frame in 120:
		await wait()
		if not w.fast:break
	print("RESTART   Low ",w.quality,"   ",m.status,"   ",m.recipe,"   ",m.stock,"   completed +",m.completed-before)
	if not verify(m.completed>=before+2 and m.jobs[0].id==plan[m.completed-before].id,"Both field coils unblock the second winding"):return false
	if not verify(m.made.get("coil",0)==produced.get("coil",0)+2 and m.made.winding==produced.winding+1,"No duplicated products"):return false
	if not verify(m.stock.get("wire",0)==0 and m.stock.get("coil",0)==stock.coil and m.stock.winding==stock.winding+1,"Four wire used once"):return false
	if not await _queue():return false
	await capture("06-resumed")
	await close_pages()
	return await reload()

func exercise():
	await cold()
	if not verify(shell.menu.latest!="","Copy the stalled queue save to quick.lfc"):
		finish()
		return
	await tap(KEY_ENTER)
	if not await settle():
		finish()
		return
	w=shell.world
	starting_time=w.elapsed
	await wait(55)
	await close_leg(await rescue(),false)
