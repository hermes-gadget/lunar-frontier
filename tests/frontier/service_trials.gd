extends "res://tests/frontier/survey_prints.gd"
## Rule and drawing fixtures. --colony inspects the actual flight-three
## save without adding any receipts. The port fixture flies a fourth load.
const Trials:=preload("res://scripts/frontier/port/service_trials.gd")

func _entry(number:int,time:float,apron:=72,paid:=true)->Dictionary:
	return {"flight":number,"pad":apron,"elapsed":time,"spent":Trials.PARTS.duplicate() if paid else {}}

func boundaries()->void:
	var h:=[_entry(1,10.),_entry(2,20.),_entry(3,30.)]
	verify(Trials.earned(h).is_empty(),"Qualification and Mars never count as follow-ups")
	for i in 3:
		var job:Dictionary=Trials.JOBS[i]
		verify(job.print==Plates.TITLES[Plates.FLEET+i],"Receipt, cabin and proof agree on the name")
		for slip in [-.01,0.,.01]:
			var sample:=h.duplicate(true)
			for n in job.count:
				var stamp:float=30.+(job.limit+slip)*(n+1)/float(job.count)
				sample.append(_entry(n+4,stamp,86))
			var data:=Trials.record(sample,i,sample.back().elapsed)
			verify(data.earned==(slip<=0.) and data.best.start==3 and data.best.finish==sample.size(),"Edge of window "+str(i)+" / "+str(slip))
			for at in range(2,sample.size()):
				var free:=sample.duplicate(true)
				free[at].spent={}
				verify(Trials.record(free,i,free.back().elapsed).best.is_empty(),"Free tanker breaks a paid run")
				free[at].spent=Trials.PARTS.duplicate()
				free[at].spent.oxygen_liquid=23
				verify(Trials.record(free,i,free.back().elapsed).best.is_empty(),"Partial payment breaks a paid run")
	verify(Trials.stamp(7200.001)=="02:00:01" and Trials.stamp(360005.)=="100:00:05","No rounded-down miss or 24-hour clock rollover")
	h.append(_entry(4,120.))
	verify(Trials.earned(h)==[0],"Two separate flights from one pad")
	h.append(_entry(5,850.))
	verify(Trials.record(h,0,900.).best.finish==4,"Keep the earlier fast run")
	verify(Trials.record(h,2,30.+14400.).active.done==2,"Window boundary remains inclusive")
	verify(Trials.record(h,2,31.+14400.).active.done==1,"An expired start rolls to the next viable start")
	verify(Trials.record(h,2,20000.).active.is_empty(),"An overdue watch restarts at the next delivery")
	h.append(_entry(6,1000.,88))
	var signed:=h.duplicate(true)
	verify(Trials.earned(h)==[0,1,2] and h==signed,"Independent trials and immutable receipts")
	h.append(_entry(7,1200.,72,false))
	verify(Trials.earned(h)==[0,1,2] and Trials.record(h,1,1205.).active.is_empty(),"A later free launch preserves historical records")
	h.append(_entry(8,1203.,72))
	h.append(_entry(9,1204.,88))
	verify(Trials.record(h,1,1205.).best.finish==9,"Resume paid attempts after an unlimited-materials load")
	h[8].elapsed=1202.
	verify(Trials.record(h,1,1205.).best.finish==6,"A clock running backwards never records a best time")
	var sample:={"history":h,"flights":h.size()}
	verify(not Trials.valid_log(sample,1500.),"Reject a reversed clock on load")
	h[8].elapsed=1204.
	verify(Trials.valid_log(sample,1204.),"Keep paid and free flights from former pads")
	verify(not Trials.valid_log(sample,1203.),"No future delivery receipts")
	var mixed:=sample.duplicate(true)
	mixed.history[6].spent={"hydrogen_liquid":2}
	verify(Trials.valid_log(mixed,1500.) and Trials.earned(mixed.history)==[0,1,2],"Changing payment mode preserves the paid portion")
	for field in ["flight","pad","elapsed","spent"]:
		var missing:=sample.duplicate(true)
		missing.history[3].erase(field)
		verify(not Trials.valid_log(missing,1500.),"Reject missing "+field)
	for change in [{"flight":8},{"pad":0},{"elapsed":NAN},{"spent":{"meal":1}},{"spent":{"oxygen_liquid":25}},{"spent":{"tanker":1.0}}]:
		var bad:=sample.duplicate(true)
		bad.history[4].merge(change,true)
		verify(not Trials.valid_log(bad,1500.),"Invalid receipt "+str(change))
	var edge:=[_entry(1,0.),_entry(2,1.),_entry(3,24000.),_entry(4,31200.0000003)]
	verify(Trials.earned(edge)==[0] and Trials.record(edge,0,31200.).best.time==7200.,"Ignore sub-millisecond accumulation at an exact target")

func inspect_trials(real:bool)->bool:
	var b=w.book
	if "--large" in OS.get_cmdline_user_args():b.interface_scale=1.25
	var port=w.port
	var original:Dictionary=port.snapshot()
	var opening:float=w.elapsed
	if real:
		if not verify(port.flights==3 and port.history.back().spent==Trials.PARTS,"A genuine paid departure"):return false
	else:
		port.history=[_entry(1,0.),_entry(2,1.)]
		port.flights=2
		b.open("port")
		verify(b.tabs==["Operations","Flight log"],"No extra tab before leaving for Mars")
		b.close()
		port.history.append(_entry(3,2.))
		port.flights=3
	b.open("port")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not verify(b.tab==2 and b.tabs[2]=="Service trials" and b.rows.size()==3,"Controller switches to the three trials"):return false
	for i in 3:
		if i:await pad(JOY_BUTTON_DPAD_DOWN)
		var data:Dictionary=b.current().details
		verify(data.trial==i and not data.earned and data.best.is_empty(),"New attempt visible")
		if not i or i==2:await capture("print-trial-%d"%i)
	await pad(JOY_BUTTON_A)
	verify(b.tab==0 and not port.in_flight(),"Operations opens with no launch")
	b.close()
	if real:
		var next:Dictionary=port.snapshot()
		print("Port clock ",original.clock," to ",next.clock,"    elapsed ",w.elapsed-opening)
		# Reading the field book leaves the colony running. Bound the
		# service clock by actual simulated time, including rollover.
		var expected:float=original.clock+(w.elapsed-opening)
		verify(w.elapsed>opening and absf(wrapf(next.clock-expected,-.5,.5))<.00001,"Service clock follows the live simulation")
		original.clock=next.clock
		return verify(next==original,"Inspecting the board spends no cargo and changes no receipts")
	# Inject receipts into this disposable sandbox to review the three wins.
	for i in 3:port.history.append(_entry(4+i,3.+i,92 if i==1 else 72))
	port.flights=6
	b.open("port")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	for i in 3:
		if i:await pad(JOY_BUTTON_DPAD_DOWN)
		verify(b.current().details.earned and b.current().readout=="Earned","Record pass "+str(i))
		await capture("print-earned-%d"%i)
	await pad(JOY_BUTTON_A)
	verify(b.tab==1 and b.current().id=="replay_6" and not port.in_flight(),"Inspect the winning receipt without replaying it")
	b.close()
	if not await open_prints():return false
	for i in [14,13,12]:
		await pad(JOY_BUTTON_X)
		if not await hanging(i):return false
		if i==13:await capture("print-crew")
	b.close()
	port.history.clear()
	port.flights=0
	return true

func exercise():
	RenderingServer.render_loop_enabled=false
	boundaries()
	await cold()
	if "--colony" in OS.get_cmdline_user_args():
		if verify(shell.menu.latest!="","Supply a paid Mars save"):
			await tap(KEY_ENTER)
			if await settle():
				w=shell.world
				await inspect_trials(true)
	else:
		seed(48211)
		if await fresh(2):
			w=shell.world
			if await build_house():await inspect_trials(false)
	finish()
