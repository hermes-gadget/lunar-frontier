extends "res://tests/frontier/settle_cairn.gd"
## A complete paid station. Stage intermediate freight at the rack in
## this integration fixture, but manufacture all orbit-only ingredients.
const Fitting:=preload("res://scripts/frontier/orbit/trade_service.gd")
const Progress:=preload("res://scripts/frontier/orbit/programme.gd")
var started_at:=0.
var _meter:={}

func _block(row:Array,expected:int)->bool:
	var kind:String=row[0]
	for part:String in Plans.COST[kind]:
		if part not in Trade.PRODUCTS:
			if not verify(w.net.items.has(part),"Available raw ingredient "+part):return false
			carrier.dry()[part]=carrier.dry().get(part,0)+Plans.COST[kind][part]
	if not verify(s.serial==expected,"Serial %d"%expected):return false
	var reason:String=s.begin(kind,row[1],row[2],"crane")
	if not verify(reason=="","Assemble "+kind+"   "+reason):return false
	run_clock(s.duration(kind)+.1)
	return verify(s.modules.get(expected,{}).get("kind")==kind and not s.project,"Fitted "+kind)

func recipe(id:int,job:String,shoot:=false)->bool:
	var t=carrier.trade
	for k in Trade.LINES[job].stock:
		if k not in Trade.PRODUCTS:carrier.dry()[k]=carrier.dry().get(k,0)+Trade.LINES[job].stock[k]
	M.add(carrier.bulk,Trade.LINES[job].bulk)
	var why:String=t.start(id,job)
	if not verify(why.is_empty() and t.jobs.has(id),"Start orbital "+job+"   "+why+" "+str(s.life.fault)):return false
	if shoot:
		run_clock(12.)
		verify(s.release_reason(id)!="","Cannot salvage a live bench")
		verify(not s.switch_module(id),"Stop the bench")
		var left:float=t.jobs[id].remaining
		run_clock(3.)
		verify(t.jobs[id].remaining==left,"Orbital manufacturing pauses on open breaker")
		verify(not s.switch_module(id),"Close the breaker")
		_focus("exchange")
		w.book.change_tab(1)
		await wait(3)
		await capture("66-float")
		w.book.close()
		if not images and not await reload_crossing("Orbital work in process"):return false
		t=carrier.trade
	run_clock(Trade.LINES[job].seconds+1.)
	return verify(not t.jobs.has(id) and t.completed.has(job),"Finished "+job+"   "+str(t.jobs))

func parts()->bool:
	var plan:=Layout.layout()
	started_at=w.elapsed
	for i in range(2,8):
		if not _block(plan[i],i+2):return false
	await wait(4)
	if not verify(s.online(7) and s.online(8),"Power both benches"):return false
	if not await recipe(7,"float",true):return false
	if not await recipe(7,"draw"):return false
	for i in 3:
		if not await recipe(8,"spindle"):return false
	if not verify(carrier.dry().get("vacuum_spindle")==3 and carrier.dry().get("apex_glass")==2,"Station components from finished orders"):return false
	for i in range(8,17):
		if not _block(plan[i],i+2):return false
	await wait(4)
	if not account("Complete industry before the wheel"):return false
	if not verify(s.dock_count()==2 and s._dock_ids[1]==17,"West boarding arm is Dock 02"):return false
	_focus("construction")
	var b=w.book
	if not choose("plan/wheel",true):return false
	if not verify(b.context.mode=="resupply" and b.current().id=="supply","Preview a project load"):return false
	var prior:Dictionary=order().back.duplicate(true)
	if not choose("supply"):return false
	await wait(3)
	await capture("67-trips")
	if not choose("supply"):return false
	if not verify(order().up.filter and not order().up.fill and order().back==prior,"Limit outbound cargo without changing the return order"):return false
	order().up=M.rules(true)
	b.close()
	if not _aim("wheel",18,0):return false
	await wait(3)
	await capture("68-wheel")
	w.cancel_tool()
	if not _block(plan[17],19):return false
	run_clock(20.)
	await wait(3)
	var issue:String=s.life.need()
	if not verify(not issue and absf(s.life.speed*60./TAU-1.92)<.002,"Full operating speed   "+issue+" "+str(s.life.fault)):return false
	_focus("utilities")
	await wait(3)
	await capture("69-utilities")
	b.close()
	return account("Full-speed wheel")

func residents()->bool:
	M.add(carrier.dry(),s.Life.TRANSFER)
	_focus("utilities")
	w.book.change_tab(2)
	if not choose("watch/0"):return false
	await wait(2)
	await capture("70-crew")
	w.book.close()
	var r:=order()
	if not verify(s.life.call==1 and not s.life.crew,"Invite a group, no instant residents"):return false
	var previous:int=line.stocks(uid).oxygen_liquid
	r.empty=false
	r.dock=1
	r.up=M.rules(true)
	r.up.fill=false
	# Ground service can be cooling down after the previous powered trip.
	for slice in 300:
		if not w.port._block(uid):break
		run_clock(.5)
	r.up.minimum=1
	if not verify(line.quote(r).issue.begins_with("Below minimum"),"A booked crew respects a freight minimum   "+str(line.quote(r))):return false
	r.up.minimum=0
	var lift:Dictionary=line.quote(r)
	if not verify(lift.ready and lift.fuel==10 and not M.count(lift.load),"Crew-only booking pays for all three seats at zero cargo minimum   "+lift.issue):return false
	r.back.filter={"vacuum_spindle":1}
	if not verify(not line.queue(r,"once"),"Schedule a relief flight"):return false
	if not leg("climb"):return false
	if not verify(r.ticket.get("watch")==1 and line.stocks(uid).oxygen_liquid<previous and not s.life.crew,"Paid relief cabin in flight"):return false
	if not images and not await reload_crossing("Garden watch in the transport"):return false
	if not leg("berth",34.):return false
	await wait(3)
	if not verify(s.life.crew==3 and s.life.call==0,"Resident team arrived once at the west arm"):return false
	var arm:Transform3D=s.collar(1)
	deck.entry(1)
	deck.person.position=deck.at
	await wait(3)
	verify(deck.at_gate(1) and not deck.at_gate(0) and arm.origin.distance_to(deck.at)<3.,"Use the selected dock")
	if not leg("stand",55.):return false
	if not verify(w.net.machines[uid].stock.get("vacuum_spindle")==1,"Orbital product reached the Moon"):return false
	order().back=M.rules(false)
	if not verify(not line.quote(order()).ready,"No empty service after a watch arrives"):return false
	order().up=M.rules(true)
	var preview:=order().duplicate(true)
	preview.request="back"
	verify(not line.quote(preview).load.loose.has("vacuum_spindle"),"Spare space does not re-export a returned part")
	preview.up.filter={"vacuum_spindle":1}
	verify(line.quote(preview).load.loose.get("vacuum_spindle",0)==1,"Explicit list can re-export a returned part")
	order().dock=0
	deck.entry()
	deck.person.position=deck.at
	if not _block(Layout.layout()[18],20):return false
	run_clock(125.)
	await wait(3)
	if not verify(s.life.record>=120. and s.has_live("gantry"),"Stable residential service and shipyard "+str(s.life.fault)):return false
	var jobs:=Progress.list(carrier)
	if not verify(jobs.all(func(j):return j.done),"Commissioning programme   "+str(jobs.filter(func(j):return not j.done))):return false
	_focus("programme")
	await wait(4)
	await capture("71-map")
	w.book.close()
	_focus("station")
	if not choose("survey"):return false
	var here:Vector3=deck.at
	await wait(4)
	if not verify(deck.survey.active and deck.eye.is_current(),"Tour the whole station"):return false
	await capture("79-yard")
	await tap(KEY_Z)
	verify(deck.survey.subject(deck).contains("gantry"),"Select the yard")
	await tap(KEY_E)
	verify(not deck.survey.active and here.distance_to(deck.at)<.1,"Return to the same cabin position")
	return account("Occupied yard")

func ride_ring()->bool:
	# A real forward walk through successive open pressure seals.
	_focus("station")
	if not choose("navigate"):return false
	if not choose("to/19"):return false
	if not verify(deck.destination==19 and not w.book.visible,"Optional guidance to the hub"):return false
	deck.pitch=0.
	deck.yaw=0.
	await wait(4)
	await capture("77-route")
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	for i in 220:
		await wait(9)
		if deck.rim.active:break
	key(KEY_SHIFT,false)
	key(KEY_W,false)
	if not verify(deck.rim.active,"Walk into the turning hub from the core at "+str(deck.at)):return false
	for i in 22:
		if deck.rim.prompt():break
		key(KEY_W,true)
		await wait(9)
		key(KEY_W,false)
	if not verify(not deck.rim.prompt().is_empty(),"Reach a grab rail at "+str(deck.rim.local)):return false
	await tap(KEY_R)
	verify(deck.rim.district()=="Commons","Choose the eastern spoke")
	await tap(KEY_Z)
	verify(deck.rim.district()=="Garden","Choose the first resident district")
	await tap(KEY_E)
	if not verify(deck.rim.rail==1,"Enter a spoke"):return false
	await wait(211)
	if not verify(deck.rim.radius>12. and deck.rim.radius<29.,"Halfway along spoke %.1f"%deck.rim.radius):return false
	if not images and not await reload_crossing("Halfway along a rotating spoke"):return false
	await wait(295)
	verify(deck.destination==19,"Keep cabin guidance on reload")
	deck.destination=0
	if not verify(deck.rim.active and deck.rim.rail==0 and deck.rim.supported,"Supported on the rim   "+str(deck.rim.snapshot())):return false
	verify(absf(deck.rim.weight-1.62)<.04,"Local weight "+str(deck.rim.weight))
	await capture("72-rim")
	var initial:Vector3=deck.rim.local
	key(KEY_W,true)
	await wait(62)
	key(KEY_W,false)
	await wait(21)
	verify(deck.rim.local.distance_to(initial)>1.,"Make progress around the rotating floor   "+str(deck.rim.local))
	var high:float=deck.rim.radius
	await tap(KEY_SPACE)
	await wait(45)
	verify(deck.rim.radius<high-.48,"Jump into reduced apparent gravity   %.2f"%deck.rim.radius)
	await wait(182)
	verify(deck.rim.supported,"Land again under artificial gravity")
	if not images and not await reload_crossing("Residential deck and worker watch"):return false
	await wait(6)
	await capture("73-walk")
	if images:
		key(KEY_W,true)
		await wait(293)
		key(KEY_W,false)
		await wait(28)
		var residents=deck.hull.fitted[19].get_node("Residents")
		verify(residents._active.has(0),"Garden worker is present on the deck")
		deck.yaw=-.73
		await wait(18)
		await capture("74-operator")
		deck.yaw=-PI*.5
		key(KEY_S,true)
		await wait(283)
		key(KEY_S,false)
	key(KEY_S,true)
	for i in 36:
		if deck.rim.prompt():break
		await wait(6)
	key(KEY_S,false)
	if not verify(not deck.rim.prompt().is_empty(),"Return to the spoke   "+str(deck.rim.local)):return false
	await tap(KEY_E)
	await wait(526)
	verify(deck.rim.radius<1.2 and deck.rim.rail==0,"Return to rotating hub")
	key(KEY_S,true)
	await wait(191)
	key(KEY_S,false)
	await wait(18)
	verify(deck.rim.active and deck.rim.local.z < -5. and deck.rim.local.z > -5.72,"Sealed far bearing at "+str(deck.rim.local))
	key(KEY_W,true)
	await wait(350)
	key(KEY_W,false)
	if not verify(not deck.rim.active,"Transfer to a weightless cabin   "+str(deck.at)):return false
	deck.entry()
	deck.person.position=deck.at
	await wait(8)
	return account("Back at the south collar")

func round_trip()->bool:
	if not await return_to_pad():return false
	if not verify(w.elapsed-started_at>420.,"Station time contributes to surface simulation"):return false
	if not verify(w.net.withdraw(uid,"vacuum_spindle",1)==1 and w.pilot.retain("vacuum_spindle",1)==1,"Collect local delivery   "+str(w.net.machines[uid].stock)):return false
	if not w.net.machines[factory].recipe:w.net.enqueue(factory,"press",1,1)
	var p:Vector3=w.net.machines[factory].pos
	var spot:=p+Vector3(3.5,0.,0.)
	spot.y=w.geo.floor_at(spot+Vector3.UP*8.)+.07
	observe(spot,p)
	var complaint:=Fitting.install(w,factory)
	verify(not complaint and Fitting.duration(w.net.machines[factory])<1.,"Install the returned spindle on the press   "+complaint)
	return account("Industrial homecoming")

func exercise()->void:
	if await start_station() and await parts() and await residents() and await ride_ring():
		if await round_trip():print("Orbital rotation and exchange verified   ",w.elapsed-started_at)
	finish()
