extends "res://tests/frontier/quick_turn.gd"
## Start with a disposable transfer_fuel quicksave and run without flags.
## Follow with --build, --factory, --chill and --pair. For flights five and six,
## run --factory, --chill, --delivery each time. All orders and flights are paid.
## An interrupted --chill can resume from its Hearth quicksave with --supervise.

func select_pad(id:int)->bool:
	await tap(KEY_TAB)
	if not await pick("port"):return false
	if w.book.context.id!=id and not await pick("select"):return false
	return verify(w.book.context.id==id,"Selected pad %d"%id)

func print_grid(id:int)->void:
	var m:Dictionary=w.net.machines[id]
	var bus:Dictionary=w.net.grid.networks.get(m.bus,{})
	if bus.is_empty():return
	print("PAD GRID ",id," ",w.port._block(id),"   ",m.heat," C  ",bus.request," kW   ",bus.generation,
		" kW   cooling ",bus.cooling," / ",bus.dissipation,"  shed ",bus.shed,"   ",m.status)

func pair_order()->bool:
	rig()
	var primary:int=w.works.nearest("pad",origin)
	if not verify(w.port.loaded(primary) and w.port.flights==2 and w.career.era==8,"Loaded third transfer awaiting launch"):return false
	print("THIRD READY ",w.elapsed,"  ",w.port.history,"  ",w.port.manifests)
	print_grid(primary)
	if not await out_to_work():return false
	if not await yard_order({"design/pad":1},"towers-order",["ore","basalt","silica"]):return false
	if not await queue_at(furnace,"towers-furnace"):return false
	if not await stroll(3,-12) or not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	if not await queue_at(press_id,"towers-pavement"):return false
	if not await stroll(3,-7) or not await pipe_walk(3,-12):return false
	if not await stroll(13,-12) or not await stroll(18,-12) or not await stroll(18,-21):return false
	if not await queue_at(mill,"towers-truss"):return false
	if not await back_to_air():return false
	if not await work_shift("SECOND PAD",10,true):return false
	account("TOWER KIT")
	await tap(KEY_F5)
	if not await out_to_work():return false
	# The press still sends some foundation packs to the upper store.
	var deck:={}
	for item in w.works.cards.pad.cost:
		var n:int=w.works.cards.pad.cost[item]
		var stock:int=mini(n,w.ops.stock(store).get(item,0))
		if stock and not await cargo(store,item,stock):return false
		if n>stock:deck[item]=n-stock
	if not await cargo(store,"ore",1) or not await craft("wire",1):return false
	if deck and (not await deck_stock(deck) or not await stroll(6,-10)):return false
	print("PAD IN HAND ",w.pilot.cargo," mass ",w.pilot.load_kg())
	if not await behind_depot():return false
	if not await stroll(5,-40) or not await stroll(5,-54):return false
	if not await stroll(19,-54) or not await stroll(19,-60):return false
	if not await stroll(19,-75) or not await stroll(35,-75):return false
	return true

func tower()->bool:
	rig()
	var primary:int=w.works.nearest("pad",origin)
	if not await place("pad",yard(Vector3(35,0,-90)),0,"second-pad"):return false
	if not await wire("power",primary,last_id,"second-tap"):return false
	await tap(KEY_ESCAPE)
	if not await rest("1"):return false
	print_grid(primary)
	print_grid(last_id)
	if not verify(w.port._block(primary)=="" and w.port._block(last_id)=="","Both pads on the working grid"):return false
	if not await select_pad(last_id):return false
	if not await pick("auto"):return false
	await close_pages()
	if not verify(w.port.manifests[last_id].automatic,"Second auto-loading pad"):return false
	if not await stroll(19,-75) or not await stroll(19,-60):return false
	return await apron_to_store()

func order_set()->bool:
	if w.actor.comfortable:return await retool()
	rig()
	var extra:int=w.pilot.cargo.get("wire",0)
	if extra and not await cargo(store,"wire",extra,false):return false
	return await load_workstations()

func dual_shift(site:int)->bool:
	rig()
	var manifest:Dictionary=w.port.manifests[site]
	if not verify(manifest.stock.is_empty() and manifest.automatic,"Empty automatic berth"):return false
	var wash:int=w.works.nearest("purifier",origin)
	stack_id=w.works.nearest("electrolyser",origin)
	var chiller:int=w.works.nearest("cold",origin)
	cryo_state(chiller)
	# Two spare pairs allow for boil-off. Switch to the hydrogen-only
	# recipe when earlier flights already left enough oxygen for this run.
	var process:="hydrogen_only" if w.ops.stock(stack_id).get("oxygen",0)>28 else "electrolyser"
	if not await order_batch(wash,"purifier",13):return false
	if not await pipe_walk(24,-21.5) or not await order_batch(stack_id,process,26):return false
	if not await pipe_walk(30,-21) or not await stroll(32,-28) or not await stroll(34,-31):return false
	if not await order_batch(chiller,"oxygen_liquid",26):return false
	if not await order_batch(chiller,"hydrogen_liquid",26):return false
	if not await return_from_chiller():return false
	if not verify(w.actor.comfortable,"Safe shift in Hearth"):return false
	await tap(KEY_F5)
	return await supervised(site)

func supervised(site:int)->bool:
	rig()
	var manifest:Dictionary=w.port.manifests[site]
	var chiller:int=w.works.nearest("cold",origin)
	for i in 31:
		if w.port.loaded(site):break
		print_grid(site)
		if not await select_pad(site) or not await pick("turnaround"):return false
		var action:Dictionary=w.book.current()
		print("WATCH ",i," ",w.elapsed," ",action.name,"  ",action.description)
		# Service watch guards the entire grid. With both pads on the same
		# circuit, the chiller can lose priority to electrolysis. Monitor
		# shorter ordinary shifts in Hearth while that batch runs down.
		var shed:Array=w.net.grid.networks.get(w.net.machines[site].bus,{}).get("shed",[])
		if action.verb=="Start watch" and shed.is_empty():
			await pad(JOY_BUTTON_A)
			for t in 194:
				if not w.fast:break
				await wait(10)
			await wait(12)
		else:
			await close_pages()
			if not await rest("5"):return false
		if not verify(not w.fast and w.actor.comfortable,"Safe return to Hearth"):return false
		print("RESUME ",w.elapsed," ",w.visor.headline," / ",w.visor.sub," ",manifest.stock)
		machine_report()
		cryo_state(chiller)
		if i%3==2 or "No progress" in w.visor.sub:await tap(KEY_F5)
		if "No progress" in w.visor.sub:break
	print("LOADED ",w.elapsed,"   ",w.port.manifests)
	if not verify(w.port.loaded(site) and manifest.reloaded and manifest.stock==w.port.PARTS and manifest.paid==w.port.PARTS,"Paid automatic handoff"):
		account("HOLD")
		return false
	return true

func dispatch_paid(id:int,n:int)->bool:
	var m:Dictionary=w.port.manifests[id]
	var earlier:Array=w.port.history.duplicate(true)
	print("BEFORE FLIGHT ",n," ",w.elapsed,"  ",w.port.manifests)
	if not verify(w.port.flights==n-1 and m.stock==w.port.PARTS and m.paid==w.port.PARTS,"Fresh paid load"):return false
	if not await select_pad(id):return false
	var start:float=w.elapsed
	if not await pick("launch") or not verify(w.port.live_voyage(),"Launch new delivery"):return false
	var duration:=106 if n==3 else 78
	await wait((duration-2)*60)
	if not verify(w.port.live_voyage(),"Delivery still in flight"):return false
	await wait(300)
	print("PAID ",w.port.history)
	if not verify(not w.port.in_flight() and w.elapsed-start>=duration and w.port.history.slice(0,n-1)==earlier,
		"Complete flight and keep earlier receipts"):return false
	if not verify(w.port.flights==n and w.port.history.size()==n and w.port.history.back().pad==id
		and w.port.history.back().spent==w.port.PARTS,"Paid handoff at selected pad"):return false
	return verify(w.career.era==9 and m.stock.is_empty() and m.paid.is_empty(),"New delivery consumed the load")

func medals(total:int)->bool:
	await tap(KEY_TAB)
	if not await pick("port"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	for i in 3:
		if i:await pad(JOY_BUTTON_DPAD_DOWN)
		var row:Dictionary=w.book.current()
		print("AWARD ",w.elapsed," ",row.name," ",row.readout,"  ",row.details)
		var earned:bool=i<total
		if not verify(row.id=="service_trial/%d"%i and row.details.earned==earned
			and (Prints.FLEET+i in Prints.available(w))==earned,"Earned service prints"):return false
		if earned:
			var finish_flight:=6 if i==2 else 4
			var seconds:=snappedf(w.port.history[finish_flight-1].elapsed-w.port.history[2].elapsed,.001)
			if not verify(seconds>0. and seconds<=[7200,1800,14400][i] and row.readout=="Earned"
				and row.details.best=={"start":3,"finish":finish_flight,"time":seconds},"Timed between confirmed receipts"):return false
		elif i==2:
			if not verify(row.details.active.get("done")==w.port.flights-3,"Live Triple watch progress"):return false
	await close_pages()
	return true

func confirm_records(total:int)->bool:
	var receipts:Array=w.port.history.duplicate(true)
	var loads:Dictionary=w.port.manifests.duplicate(true)
	if not await medals(total):return false
	if not await reload():return false
	if not verify(w.port.history==receipts and w.career.era==9 and loads.size()==2 and w.port.manifests==loads,
		"Restore both pads and paid flight log in Free play"):return false
	return await medals(total)

func dispatch_pair(first:int,second:int)->bool:
	if not verify(first!=second and w.port.loaded(first) and w.port.loaded(second),"Two separate loads ready"):return false
	if not await dispatch_paid(first,3) or not await medals(0):return false
	if not await dispatch_paid(second,4):return false
	# Keep the second tower commissioned but direct both later orders
	# to the original pad, independent of the order of the ground crews.
	if not await select_pad(second) or not await pick("auto"):return false
	await close_pages()
	if not verify(w.port.manifests[first].automatic and not w.port.manifests[second].automatic,"Only the original pad draws cargo"):return false
	return await confirm_records(2)

func exercise()->void:
	if not await join_campaign():finish();return
	if not verify(not w.unlimited and w.port.flights>=2 and w.port.history.all(func(e):return e.spent==w.port.PARTS),
		"Paid colony with a flight record"):finish();return
	var args:=OS.get_cmdline_user_args()
	var pads:Array=w.port.manifests.keys()
	var first:int=w.port.history[1].pad
	pads.erase(first)
	var next:int=pads.front() if pads and w.port.flights==2 else first
	if "--build" in args:await close_leg(await tower())
	elif "--factory" in args:await close_leg(await order_set())
	elif "--chill" in args:await close_leg(await dual_shift(next))
	elif "--supervise" in args:await close_leg(await supervised(next))
	elif "--pair" in args:await close_leg(await dispatch_pair(first,next))
	elif "--delivery" in args:
		var n:int=w.port.flights+1
		await close_leg(await dispatch_paid(next,n) and await confirm_records(3 if n==6 else 2))
	else:await close_leg(await pair_order())
