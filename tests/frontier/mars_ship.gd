extends "res://tests/frontier/ring_life.gd"
## Integration fixture. Build from an empty orbital horizon, then stage
## lunar stocks. All premium components come from real orbital processes.
## Fuel and tankers must be withdrawn by ground service on a powered pad.
const Record:=preload("res://scripts/frontier/orbit/voyage_record.gd")
const Parts:=Record.S
const PLATES:=["82-keel","88-hull","91-fuel","96-ignition","98-horizon"]
var v
var reports:=[]
var programme:=preload("res://scripts/frontier/sim/career.gd").new()

# Feed the career evaluator actual station and range readings. This is
# separate from the sandbox colony, which receives no campaign rewards.
class Assessment extends Node:
	signal milestone(label:String)
	var sandbox:=false
	var elapsed:=0.
	var pilot:={"checklist":{}}
	var visor:={"order":""}
	var port
	var orbit
	func report(_title:String,_note:String)->void:pass

func _score(expected:int)->bool:
	var demo:=Assessment.new()
	demo.elapsed=w.elapsed
	demo.port=w.port
	demo.orbit=w.orbit
	programme.review(demo)
	demo.free()
	return verify(programme.era==expected,"Career reading %d at %s (reached %d)"%[expected,programme.current_topic,programme.era])

func attach_world()->void:
	super.attach_world()
	v=carrier.voyage
	w.milestone.connect(_remember)

func _remember(label:String)->void:reports.append(label)

func _initialize():
	super._initialize()
	if images:
		RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)

func capture(label:String):
	if not images or label.left(2).to_int()<80:return
	if "--plates" in OS.get_cmdline_user_args() and label not in PLATES:return
	if not frames:return
	print("CHECKPOINT ",label,"   ",(Time.get_ticks_msec()-start_time)/1000.0)
	DirAccess.make_dir_recursive_absolute(frames)
	await process_frame
	# Use the observer's single viewport capture path, including temporal
	# history warmup. Do not step the flight or unpause during sampling.
	var rid:=root.get_viewport_rid()
	RenderingServer.viewport_set_update_mode(rid,RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	for frame in (4 if root.use_taa else 1):
		RenderingServer.force_draw(true,1./60.)
	var image:=root.get_texture().get_image()
	RenderingServer.viewport_set_update_mode(rid,RenderingServer.VIEWPORT_UPDATE_DISABLED)
	verify(image.save_png(frames.path_join(label+".png"))==OK,"Save "+label)

func _supply(bill:Dictionary)->bool:
	for k in bill.stock:
		if k in Trade.PRODUCTS:continue
		carrier.dry()[k]=carrier.dry().get(k,0)+bill.stock[k]
	M.add(carrier.bulk,bill.bulk)
	return account(bill.code+" supplies")

func _bench()->bool:
	programme.era=7
	if not _score(8):return false
	M.add(carrier.dry(),{"meal":9})
	M.add(carrier.bulk,{"air":6})
	for job:String in ["float","float","draw","draw","drift","spindle","spindle"]:
		if not await recipe(8 if job=="spindle" else 7,job):return false
	return verify(carrier.dry().get("vacuum_spindle",0)>=2 and s.life.stable(),"Build precision parts in orbit")

func _work()->bool:
	_focus("station")
	if not choose("voyage"):return false
	await wait(3)
	await capture("80-work")
	if not choose("section/0"):return false
	if not verify(w.book.context.mode=="resupply" and w.book.context.section==0,"Find the outstanding keel shipment"):return false
	await wait(3)
	await capture("81-rack")
	w.book.close()
	for i in Parts.size():
		var bill:Dictionary=Parts[i]
		if not _supply(bill):return false
		if not verify(not v.issue(),"Clear "+bill.code+"   "+v.issue()):return false
		_focus("voyage")
		if not choose("section/"+str(i)) or not choose("confirm"):return false
		w.book.close()
		if not verify(v.job and v.sections==i and v.anchor==20,"Paid escrow for "+bill.code):return false
		run_clock(bill.seconds*.52)
		await wait(3)
		if not verify(not s.release_reason(20).is_empty() and v.refunds()==bill.stock and v.refunds(true)==bill.bulk,"Anchored section reserves its refund"):return false
		if i==0:
			var now:float=w.elapsed
			var why:String=v.watch("build")
			if not verify(not why,"Watch an active keel job   "+why):return false
			v.play(3.)
			await capture("82-keel")
			await tap(KEY_E)
			if not verify(not v.film and w.elapsed<now+.2 and deck.eye.is_current(),"Engineering camera returns to station"):return false
		if i==1:
			if not images and not await reload_crossing("Half-fitted propulsion stage"):return false
			_focus("voyage")
			if not choose("section/1",true) or not choose("confirm"):return false
			w.book.close()
			if not verify(not v.job and v.cancel() and not v.issue(),"Single refund across a cold start"):return false
			if not verify(not v.begin(),"Refit the exact refunded propulsion pack"):return false
		run_clock(bill.seconds*(1. if i==1 else .49))
		await wait(2)
		if not verify(v.sections==i+1 and not v.job,"Finish "+bill.code+"   "+str(s.life.fault)+" "+s.life.shortage()):return false
		if not account("Ship   "+bill.code):return false
		var held=deck.hull.fitted[20].get_node("TransferBerth")
		if not verify(held._ship.assembled==i+1,"Visible section at real gantry"):return false
	if not verify(v.fills()==0 and not v.departed and v.hold()!="","Finished ship is still empty"):return false
	_focus("voyage")
	w.book.change_tab(1)
	await wait(3)
	await capture("84-ready")
	w.book.close()
	if not verify(not v.watch("build"),"View installed components"):return false
	v.play(10.5)
	await capture("88-hull")
	v.finish()
	return true

func _stock()->bool:
	# Sustained 20 kW ground service needs its own rejection capacity
	# alongside the fission loop used by the earlier single shuttle.
	var cooling:=_machine("radiator",Vector3(-24.,0.,17.))
	var cable:int=w.allocate()
	if not verify(not w.net.wire(cable,"power",installations.fission,cooling),"Connect range cooling"):return false
	works.bills[cable]={}
	works._log_build([cooling])
	w.on_constructed([cooling])
	run_clock(2.)
	if not verify(w.works.power(cooling),"Range radiator energised"):return false
	var r:=order()
	if not verify(line.attach(r,false)=="","Stow passenger vehicle before launch"):return false
	w.port.manifests[uid].ship=false
	if not verify(w.net.deposit(installations.depot,"tanker",3)==3,"Stage three hulls"):return false
	for k in ["oxygen_liquid","hydrogen_liquid"]:
		var m:int=tank_a if k=="oxygen_liquid" else tank_b
		var n:int=72-w.net.machines[m].stock.get(k,0)
		if n>0 and not verify(w.net.deposit(m,k,n)==n,"Stock propellant "+k):return false
	return true

# Companion checkpoint for the native launch benchmark. Only the orbital
# half moves across. The reference pad, stock and tanker remain its own.
func _record_orbit()->bool:
	var state:Dictionary=carrier.snapshot()
	if not verify(state.where=="moon" and not state.voyage.tickets and state.voyage.sections==5,"Prelaunch Cairn reference"):return false
	state.fleet.clear()
	state.origin=157
	var reference:Resource=load("res://scenes/profiling/transfer_fuel.tres")
	state.home=reference.get_meta("state").port.sites[state.origin].pos
	# The test pad's thermal alarms belong to a different surface colony.
	state.watch=preload("res://scripts/frontier/orbit/watch.gd").new().snapshot()
	for entry in state.log:entry.pad=157
	var scene:=Resource.new()
	scene.set_meta("orbit",state)
	scene.set_meta("rack",carrier.dry().duplicate())
	return verify(ResourceSaver.save(scene,"user://halcyon.tres")==OK,"Record independent orbital reference")

func _flight(i:int)->bool:
	var p=w.port
	var m:Dictionary=p.manifests[uid]
	if i==1:
		m.loading=true
		run_clock(2.)
		if not verify(m.stock.is_empty() and not p.flight_status(uid).ready,"Second flight needs automatic loading"):return false
		m.automatic=true
	else:m.loading=true
	run_clock(25.)
	# The same pad must reset below its trip point before reloading.
	for slice in 240:
		if p.loaded(uid) and not p._block(uid):break
		run_clock(.5)
	if not verify(p.loaded(uid) and m.paid==p.PARTS and p.flight_status(uid).ready,"Paid launch %d   "%i+str(p.flight_status(uid))+" "+v.fuel_hold()):return false
	if i==0 and "--record-orbit" in OS.get_cmdline_user_args() and not _record_orbit():return false
	var why:String=p.launch(uid)
	if not verify(not why and p.in_flight(),"Lift off   "+why):return false
	if not verify(p._film.modern and p._film.duration()==78.,"Harrier will dock and hold"):return false
	run_clock(68.)
	p.step(68.)
	await wait(2)
	if i==2:await capture("91-fuel")
	if not verify(p.in_flight() and v.fills()==i,"No credit during delivery"):return false
	if i==2:
		run_clock(10.)
		p.step(10.)
	else:p.skip()
	if not verify(p._title(i+1)=="Mars delivery %02d"%(i+1),"Title follows ticket"):return false
	if not verify(not p.in_flight() and v.fills()==i+1 and p.flights==i+1 and not v.departed,"Received one paid load   "+str(p.history)):return false
	if not account("Delivery "+str(i)) or not _score(8):return false
	await wait(3)
	return true

func _refuel()->bool:
	if not await return_to_pad() or not _stock():return false
	for i in 3:
		if not await _flight(i):return false
	var history:Array=w.port.history.duplicate(true)
	if not verify(not w.port.launch(uid,true,3),"Replay third fuel load"):return false
	w.port.skip()
	if not verify(not v.departed and v.auto and v.tickets==[1,2,3] and history==w.port.history and "departure" not in reports,"Fuel replay never dispatches"):return false
	if not images and not await reload_crossing("Departure readiness"):return false
	return verify(not v.hold(),"Clear transfer   "+v.hold())

func _depart()->bool:
	var origin:Vector3=w.actor.position
	w.book.open("port",{"id":uid})
	if not choose("voyage"):return false
	w.book.change_tab(2)
	await wait(3)
	await capture("92-window")
	if not choose("launch/station"):return false
	await wait(3)
	await capture("93-confirm")
	var before:float=w.elapsed
	if not choose("confirm"):return false
	if not verify(v.departed and v.film and not w.book.visible and v.film.eye.is_current(),"Actual departure with camera"):return false
	v.play(1.)
	await capture("94-release")
	v.play(8.)
	await capture("95-clear")
	v.play(11.6)
	if not verify(v.film._craft._burn and v.film._craft._burn.visible,"Observe the main engine plume"):return false
	await capture("96-ignition")
	v.film.cycle()
	if not verify(v.film.view=="mission","Mission control tracks the vehicle"):return false
	v.play(2.85)
	if not images:
		var saved:Dictionary=v.snapshot()
		if not verify(saved.get("burn",{}).get("view")=="mission","Archive the active feed"):return false
		if not await reload_crossing("Halfway to departure"):return false
		if not verify(v.film and v.film.view=="mission" and v.film.seconds>=saved.burn.seconds and v.film.seconds<saved.burn.seconds+1.,"Resume the selected lens at the saved burn"):return false
	await capture("97-mission")
	v.film.cycle()
	if not verify(v.film.view=="surface","View above actual settlement"):return false
	v.play(4.)
	await capture("98-horizon")
	v.finish()
	if not verify(absf(w.elapsed-before-32.)<.21 and w.camera.is_current(),"One exact 32 s launch and surface camera restored"):return false
	if not verify(reports.count("departure")==1 and v.dispatch("surface")!="" and v.departed and w.channel.current!="tess_go" and not w.channel.pending.has("tess_go"),"Single departure milestone"):return false
	if not verify(w.actor.position.distance_to(origin)<.1,"Unchanged pilot position"):return false
	if not account("Post-departure") or not _score(9):return false
	if not verify(programme.receipts.size()==2,"Exactly one receipt per final era"):return false
	if not images and not await reload_crossing("Continuing play"):return false
	if not verify(v.departed and v.fills()==3 and w.legacy.unlocked(),"World resumes in continuing play"):return false
	var start:float=w.elapsed
	for scene in ["dock","departure","build"]:
		if not verify(not v.watch(scene),"Replay "+scene):return false
		v.play(40.)
	if not verify(w.elapsed==start and reports.count("departure")==1 and not v.film and w.camera.is_current(),"Archive cameras do not replay time"):return false
	return true

func _larger()->bool:
	var previous:int=carrier.cells()
	var tanks:int=carrier.bulk_capacity()
	for i in v.YARDS.size():
		var plan:Dictionary=v.YARDS[i]
		M.add(carrier.dry(),plan.stock)
		M.add(carrier.bulk,plan.bulk)
		_focus("voyage")
		if not choose("expand") or not choose("confirm"):return false
		w.book.close()
		if not verify(v.yard==i+1,"Add "+plan.name):return false
		if not account(plan.name):return false
	if not images and not await reload_crossing("Extended yard"):return false
	if not verify(v.yard==2 and carrier.cells()==previous+32 and carrier.bulk_capacity()==tanks+160 and carrier.docking_time()==4.,"Restored permanent expansion"):return false
	if not verify(w.port.freight.racks==s.count("rack")+1,"Harrier and Oriole share the expanded store"):return false
	w.book.open("legacy",{})
	await wait(4)
	await capture("99-beyond")
	w.book.close()
	return account("Postgame projects")

func _continued()->bool:
	if images:return true
	var r:=order()
	var msg:String=line.attach(r,true)
	if not verify(not msg,"Trade from the same launch site   "+msg):return false
	r.empty=true
	r.up=M.rules(true)
	r.up.fill=false
	r.back=M.rules(false)
	var offer:Dictionary=w.legacy.tender()
	if not verify(offer.ticket.get("op")=="accept","First orbital tender opens"):return false
	w.legacy.confirm(offer.ticket)
	var bill:Dictionary=offer.job.bill
	if not verify(w.legacy.tender().awaiting==bill,"Pre-existing cargo gives no credit"):return false
	for k:String in bill:
		if not verify(w.net.deposit(uid,k,bill[k])==bill[k],"Stage freight   "+k):return false
	r.up.filter=bill.duplicate()
	M.add(carrier.dry(),{"meal":16})
	M.add(carrier.bulk,{"air":5})
	for tank in [tank_a,tank_b]:
		var k:String="oxygen_liquid" if tank==tank_a else "hydrogen_liquid"
		if not verify(w.net.deposit(tank,k,60)==60,"Refuel Oriole   "+k):return false
	for team in range(2,5):
		M.add(carrier.dry(),s.Life.TRANSFER)
		msg=s.life.invite()
		if not verify(not msg,"Book team %d   "%team+msg):return false
		msg=line.queue(r,"once")
		if not verify(not msg,"Fly relief crew   "+msg):return false
		if not leg("climb",240.):return false
		if not verify(r.ticket.get("watch")==team,"Passenger list at lift-off"):return false
		if not leg("berth",38.) or not leg("stand",120.):return false
		if not verify(s.life.crew==team*3 and not s.life.call,"Watch aboard %d"%team):return false
		if team==2:
			offer=w.legacy.tender()
			if not verify(offer.ticket.get("op")=="exchange" and not offer.awaiting,"Actual new delivery   "+str(offer)):return false
			var expected:Dictionary=carrier.dry().duplicate()
			if not verify(M.take(expected,bill),"Consignment available for handover"):return false
			M.add(expected,offer.fees)
			w.legacy.confirm(offer.ticket)
			w.legacy.confirm(offer.ticket)
			if not verify(w.legacy.state.order.number==1 and carrier.dry()==expected,"Paid once, new brief after exchange"):return false
			r.up.filter.clear()
		if not account("Arrival "+str(team)):return false
	if not await reload_crossing("All watches"):return false
	return verify(s.life.crew==12 and s.life.stable() and w.legacy.tender().job.number==1,"Continuing flights, tender and four watches persist")

func exercise()->void:
	if await start_station() and await parts() and await residents() and await _bench():
		if await _work() and await _refuel() and await _depart() and await _larger() and await _continued():
			print("Halcyon reached departure and continuing play at ",w.elapsed)
	finish()
