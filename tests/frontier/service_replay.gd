extends "res://tests/frontier/turnaround.gd"
## Start on the ordinary transfer_order (--watch) or transfer_fuel
## checkpoint. Continue the resulting dry-pad save with --refill.
## Only gameplay key, gamepad and pointer events issue commands.

func watch_page()->bool:
	await tap(KEY_TAB)
	if not await pick("port") or not await pick("turnaround"):return false
	var b=w.book
	return verify(b.page=="port" and b.context.get("turnaround",false) and b.current().id=="watch","Open service at the selected pad")

func proof(frame:String):
	await capture(frame)
	if not images:return
	var b=w.book
	var bounds:=Rect2(Vector2.ZERO,b.span)
	verify(not b.note_count,frame+" advice fits")
	verify(b.areas.all(func(a):return bounds.encloses(a.rect)),frame+" actions in view")
	verify(b.areas.any(func(a):return a.id=="apply"),frame+" visible primary control")
	verify(b.areas.any(func(a):return a.id=="aux")==(not b.current().aux.is_empty()),frame+" show only defined secondary controls")

func press_secondary()->bool:
	var b=w.book
	for rect in b.areas:
		if rect.id!="aux":continue
		var point:Vector2=root.get_final_transform()*(rect.rect.get_center()*b.units)
		var e:=InputEventMouseMotion.new()
		e.position=point
		e.global_position=point
		e.relative=point-b.pointer*b.units
		e.screen_relative=e.relative
		event(e)
		await capture("03-pointer")
		for state in [true,false]:
			var click:=InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_LEFT
			click.position=point
			click.global_position=point
			click.pressed=state
			event(click)
			await wait(2)
		return true
	return verify(false,"Locate secondary control")

func pages()->bool:
	if not await watch_page():return false
	var b=w.book
	var data:Dictionary=b.current().details
	var id:int=b.subject()
	var port=w.port
	print("READING ",id," ",data.goal," ",data.board.tanker.advice)
	await proof("01-watch")
	if data.goal=="ready":
		await pad(JOY_BUTTON_A)
		if not verify(b.current().id=="launch" and not port.in_flight(),"Return to launch with separate confirmation"):return false
		if not await pick("turnaround"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(b.current().id=="stock_tanker","Controller selects flight set"):return false
	await proof("02-flight-set")
	if data.goal=="tanker":
		var duty:Dictionary=data.board.tanker
		print("ROUTE  ",duty.trace,"    via ",duty.sink,"   cell ",mill,"   depot ",store)
		if not verify(duty.focus==mill and duty.trace.why=="Queued" and duty.ahead>35 and duty.sink==store,"Follow active supplier over filtered and closed routes"):return false
		if not verify(duty.missing==1 and duty.ready==0 and not duty.installed,"Do not count pending orders as paid"):return false
		if images:
			if not await press_secondary():return false
		else:await pad(JOY_BUTTON_X)
		if not verify(b.page=="sources" and b.context.item=="tanker","Find remote flight stock"):return false
		await tap(KEY_ESCAPE)
		await tap(KEY_ENTER)
		if not verify(b.page=="station" and b.subject()==mill,"Inspect the selected feeder"):return false
		await capture("04-mill")
		await pad(JOY_BUTTON_B)
	elif data.goal=="ready":
		for part:String in data.board:
			var item:Dictionary=data.board[part]
			if not verify(item.installed==port.PARTS[part] and not item.missing,"Paid cargo on board "+part):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await proof("05-oxygen")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await proof("06-hydrogen")
	if not verify(b.current().id=="stock_hydrogen_liquid","Return from child keeps selection"):return false
	await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_X)
	if not verify(b.context.get("checklist",false) and b.subject()==id,"Check same pad"):return false
	await capture("07-checks")
	await close_pages()
	return verify(not b.visible and not w.fast and not port.in_flight(),"No passive flight or shift")

func observe()->bool:
	if not await back_to_air():return false
	var port=w.port
	var id:int=port._pad()
	var m:Dictionary=port.manifests[id]
	if not verify(w.actor.comfortable and m.automatic and not m.stock.get("tanker",0),"Waiting in a breathable home"):return false
	var start:float=w.elapsed
	var solar:=0
	var turns:=0
	var original:Dictionary=w.pilot.checklist.duplicate(true)
	for i in 17:
		if m.stock.get("tanker",0):break
		if not await watch_page():return false
		if not verify(w.book.current().details.goal=="tanker","Wait for installed hardware"):return false
		if i==0:await capture("08-home")
		await pad(JOY_BUTTON_A)
		if not verify(not w.book.visible and w.fast>0 and w._service_shift and w.daylight.supervision.enabled,"Apply the service clock"):return false
		turns+=1
		for t in 193:
			if not w.fast:break
			await wait(10)
			if not t and not i:await capture("09-running")
		await wait(5)
		print("WATCH ",turns,"  ",w.elapsed," s   ",w.visor.headline," / ",w.visor.sub,"   ",m.stock)
		if not verify(not w.fast and w.actor.comfortable and w.pilot.reserve>2399.,"Stop without suit loss"):return false
		if w.visor.headline=="Solar event approaching":
			solar+=1
			if not verify(w.net.event_in()<=120. and w.net.event_in()>118.,"Stop before solar exposure"):return false
			if solar==1:await capture("10-solar")
		if "No progress" in w.visor.sub:
			machine_report()
			print("DELIVERY  ",port.Service.manifest(port,id).tanker.trace)
			print("SAMPLE  ",w._service_watch._sample)
			for machine in w.net.machines.values():
				if not machine.jobs:continue
				var waiting:Dictionary=port.Service.Trace.cycle(w.net,machine)
				for key in waiting.gap:print("FEED  ",machine.id," ",key,"   ",port.Service.Trace.find(w.net,machine.id,key))
			return verify(false,"Productive flight line must not stall")
	if not verify(m.paid.get("tanker")==1 and m.stock=={"tanker":1} and port.flights==2 and solar>0,"First physical handover only"):return false
	print("ASSEMBLED ",turns," requests   ",solar," alerts   ",w.elapsed-start," s   ",m.paid)
	await capture("11-installed")
	if not await watch_page():return false
	if not verify(w.book.current().details.goal=="fuel" and w.pilot.checklist==original,"Next handover selected without replacing the pinned order"):return false
	await proof("12-refill")
	await tap(KEY_ENTER)
	if not verify(w.fast>0,"Watch dry propellant lines"):return false
	for i in 24:
		if not w.fast:break
		await wait(5)
	print("DRY ",w.visor.headline," / ",w.visor.sub)
	if not verify(not w.fast and "No progress" in w.visor.sub and m.stock=={"tanker":1},"No change on dry lines returns control"):return false
	await capture("13-stalled")
	return await reload()

func refill()->bool:
	if not verify(w.actor.comfortable and w.port.flights==2,"Continue in the occupied Hearth"):return false
	if not await out_to_work() or not await stage_chiller(24):return false
	if not await return_from_chiller():return false
	var port=w.port
	var id:int=port._pad()
	var m:Dictionary=port.manifests[id]
	var inspected:=false
	var turns:=0
	for i in 12:
		if port.loaded(id):break
		if not await watch_page():return false
		if not verify(w.book.current().details.goal=="fuel","Watch both production lines"):return false
		if i==0:await proof("14-filling")
		await tap(KEY_ENTER)
		turns+=1
		for t in 392:
			if not w.fast:break
			await wait(5)
			if not inspected and m.stock.get("oxygen_liquid",0)>=9 and w.fast:
				await pad(JOY_BUTTON_X)
				if not verify(not w.fast,"Stop a watch with the controller"):return false
				inspected=true
				if not await watch_page():return false
				await pad(JOY_BUTTON_DPAD_DOWN)
				await pad(JOY_BUTTON_DPAD_DOWN)
				await proof("15-partial")
				print("PARTIAL  ",m.stock,"   ",w.book.current().details.advice)
				if not verify(w.book.current().details.installed==m.stock.oxygen_liquid,"Gauge and installed units agree"):return false
				await close_pages()
		if not verify(not w.fast and w.actor.comfortable and w.pilot.reserve>2399.,"Safe after cryogen watch"):return false
		print("CHILLED  ",i,"   ",m.stock,"   ",w.visor.headline," / ",w.visor.sub)
		if "No progress" in w.visor.sub:
			cryo_state(w.works.nearest("cold",origin))
			machine_report()
			return verify(false,"Trace both working supply lines")
	print("REFUELLED  ",turns," requests   ",m.paid)
	if not verify(inspected and m.paid==port.PARTS and port.loaded(id) and port.flights==2 and not port.in_flight(),"Full paid propellant supply and no launch"):return false
	await capture("16-handover")
	if not await reload():return false
	if not verify(w.port.manifests[id].paid==w.port.PARTS,"Receipt after reloading"):return false
	return await pages()

func exercise()->void:
	if not await join_campaign():finish();return
	rig()
	var args:=OS.get_cmdline_user_args()
	if "--large" in args:w.book.interface_scale=1.25
	if "--refill" in args:
		await close_leg(await refill())
		return
	var ok:=await pages()
	if ok and "--watch" in args:ok=await observe()
	await close_leg(ok,ok and "--watch" in args)
