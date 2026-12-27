extends "res://tests/frontier/turnaround.gd"
## Copy the standard transfer_order campaign checkpoint to a disposable
## profile. Compare a normal shift with --standard and the supervised run
## without that switch. All elapsed time comes from in-game controls.

func choose_watch(minutes:String,guarded:bool,frame:="")->bool:
	await tap(KEY_TAB)
	if not await pick("shift"):return false
	var b=w.book
	for i in b.rows.size():
		if b.current().id==minutes:break
		await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(b.current().id==minutes and b.current().aux=="Grid watch","Choose timed watch"):return false
	if frame!="":
		await capture(frame)
		if images:
			var bounds:=Rect2(Vector2.ZERO,b.span)
			verify(not b.note_count,"Clock instructions fit")
			verify(b.areas.all(func(a):return bounds.encloses(a.rect)),"All actions within chart")
			verify(b.areas.any(func(a):return a.id=="aux") and b.areas.any(func(a):return a.id=="apply"),"Mouse access to both shifts")
	await pad(JOY_BUTTON_X if guarded else JOY_BUTTON_A)
	return verify(not b.visible and w.fast>0 and w.daylight.supervision.enabled==guarded,"Start the selected mode")

func trial()->bool:
	rig()
	var args:=OS.get_cmdline_user_args()
	var guarded:="--standard" not in args
	if "--large" in args:w.book.interface_scale=1.25
	if not await back_to_air():return false
	if not verify(w.actor.comfortable and w.hab.inspect(home).safe,"Wait in Hearth"):return false
	var start:float=w.elapsed
	var expected:float=w.net.event_in()-120.
	var turns:=0
	var checks_made:=0
	var cycles:=0
	var initial:={}
	for m in w.net.machines.values():initial[m.id]=m.completed
	for i in 8:
		if w.net.event_in()<=120.:break
		if not await choose_watch("30",guarded,"01-clock" if i==0 else ""):return false
		turns+=1
		for t in 194:
			if not w.fast:break
			await wait(10)
			if i==0 and t==0:await capture("02-running")
		checks_made+=w.daylight.supervision.forecasts
		await wait(12)
		print("CLOCK   ",turns,"   ",w.elapsed,"   ",w.visor.headline," / ",w.visor.sub,"   ",w.daylight.supervision.forecasts)
		if not verify(w.fast==0 and w.actor.comfortable and w.hab.inspect(home).safe,"Clock returns to a safe room"):return false
	if not verify(w.net.event_in()<=120. and w.net.event_in()>118.,"Stop before the real solar event"):return false
	await capture("03-warning")
	for m in w.net.machines.values():cycles+=m.completed-initial[m.id]
	print("WATCH   ",turns," requests   ",checks_made," projections   ",cycles," jobs   ",w.elapsed-start," s")
	verify(absf(w.elapsed-start-expected)<2.,"Preserve solar event time")
	verify(cycles>0 and w.pilot.reserve>=2399.,"Real factory and suit recovery")
	if guarded:verify(turns==1 and checks_made>=6,"Supervised service crosses multiple safe shadows")
	else:verify(turns>=4 and checks_made==0,"Default still warns at each shadow")
	if not await choose_watch("15",true):return false
	await wait(8)
	await tap(KEY_E)
	if not verify(not w.fast,"Player can stop a watched shift"):return false
	if not await choose_watch("5",false):return false
	await tap(KEY_E)
	return verify(not w.fast and not w.daylight.supervision.enabled,"Ordinary shift after watch does not inherit the guard")

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await trial(),false)
