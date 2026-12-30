extends "res://tests/frontier/settler.gd"
## Controlled fault and refund checks. Field_run pays for the same equipment
## in an unmodified campaign using normal controls.
const Manifest:=preload("res://scripts/frontier/sim/manifest.gd")
const H01:={"kind":"hearth","pos":Vector3(0.,1.5,-38.),"yaw":2,"color":0}
var kit:={}

func erect()->bool:
	var issue:String=w.works.place([H01])
	if not verify(issue=="","Erect shell   "+issue):return false
	home=w.works.nearest("hearth",w.actor.position)
	await wait(24)
	if not verify(home>0 and w.commission.pending.has(home) and w.hab.seal_stage(home)==0,"Fresh installation"):return false
	verify(w.hab.state[home].reserve==0. and w.hab.state[home].charge==0.,"No gas or charge in an empty shell")
	verify(w.hab.supply(home,"cell",1)==0 and w.hab.supply(home,"cartridge",1)==0,"Cannot fill unmounted equipment")
	verify(not w.hab.lock_control(home,w.actor.position).enabled and not w.hab.breathable(H01.pos),"Interlocked before commissioning")
	return true

func mount()->bool:
	await tap(KEY_E)
	await wait(96)
	await tap(KEY_E)
	await wait(96)
	return verify(w.hab.seal_stage(home)==2 and w.hab.state[home].fit_left==0.,"Both parts mounted")

func recover_home()->bool:
	var issue:String=w.works.dismantle(home)
	if not verify(issue=="","Salvage shell   "+issue):return false
	verify(w.commission.pending.is_empty(),"No detached console left on schedule")
	verify(not w.hab.state.has(home) and not w.net.machines.has(home),"Gas and power nodes removed together")
	await wait(20)
	return true

func backup_shift()->void:
	var station:Dictionary=w.net.machines[home]
	var regulator:Dictionary=w.hab.state[home]
	var real_charge:float=regulator.charge
	var external:bool=station.powered
	var local:bool=regulator.power
	var demand:float=station.demand
	if not verify(demand>0.,"Occupied circuit draws power"):return
	station.powered=true
	regulator.charge=demand*180.
	w.advance(240)
	if verify(w.fast>0 and w._advance_power.has(home),"Start a shift on external power"):
		station.powered=false
		regulator.power=true
		verify(w._shift_power().is_empty(),"Continue through a transfer to a healthy cell")
		regulator.charge=demand*120.
		verify(w._shift_power().is_empty(),"Full two minutes still available")
		regulator.charge-=.1
		verify(w._shift_power().contains("Under 2 min"),"Stop on low local power")
		w.advance(30)
		verify(w._advance_power.has(home) and w._shift_power().is_empty(),"Resume deliberately on local power")
		regulator.power=false
		verify(w._shift_power().contains("Power lost"),"Interrupt on actual loss of life support")
		verify(w.shift_warnings()=="" and w._shift_power().contains("Power lost"),"Keep local life support alerts active")
		var here:Vector3=w.actor.position
		w.actor.position+=Vector3.RIGHT*300.
		verify(w._shift_power().contains("Power lost") and w.shift_warnings()=="%03d"%home,"Interrupt on first remote cut")
		verify(w._shift_power().is_empty(),"Group a flickering remote alarm")
		station.powered=true
		w._remote_cuts[home]=w.elapsed-119.
		w._age_remote_cuts()
		verify(not w.shift_warnings().is_empty(),"Keep alert grouped through a brief recovery")
		w._remote_cuts[home]=w.elapsed-120.
		w._age_remote_cuts()
		station.powered=false
		verify(w.shift_warnings().is_empty() and w._shift_power().contains("Power lost"),"Two stable minutes re-arm interruption")
		w.book.open("shift")
		verify(w.book.rows.back().id=="alerts" and w.book.rows.front().description.contains("Remote power loss"),"Acknowledge remote cuts in the shift clock")
		w.book.invoke("alerts",false)
		w.book.close()
		verify(w.shift_warnings().is_empty() and w._shift_power().contains("Power lost"),"Re-arm on demand")
		w.actor.position=here
		w._age_remote_cuts()
		verify(w.shift_warnings().is_empty() and w._shift_power().contains("Power lost"),"Returning to the station restores alarms")
	station.powered=external
	regulator.power=local
	regulator.charge=real_charge
	w.fast=0

func simultaneous_cuts()->void:
	var old:Dictionary=w._advance_power
	w._advance_power={901:false,902:false,903:false}
	w.reset_warnings()
	for id:int in w._advance_power:
		verify(w.net.add(id,"press",w.actor.position+Vector3.RIGHT*(300.+id%10*12.),0.),"Add a remote test load")
		w.net.machines[id].bus=902 if id==903 else 901
		w.net.machines[id].powered=false
	var first:String=w._shift_power()
	verify("Power lost at 901 +1" in first and w.shift_warnings()=="901, 902","Group the first circuit losing two machines in one tick")
	verify("Power lost at 903" in w._shift_power(),"Do not acknowledge a second circuit on the first warning")
	verify(w._shift_power().is_empty(),"Flicker on an acknowledged circuit stays grouped")
	w.net.machines[902].pos=w.actor.position
	w._age_remote_cuts()
	verify("Power lost at 902" in w._shift_power(),"Approaching one load brings its alert back")
	w.reset_warnings()
	verify("Power lost at 902" in w._shift_power() and w.shift_warnings().is_empty(),"Local loss wins without silencing an unreported distant alarm")
	for id:int in w._advance_power:w.net.remove(id)
	w._advance_power=old
	w.reset_warnings()

func prove()->bool:
	w.actor.warp(Vector3(0.,.1,-24.),0.,0.)
	await wait(30)
	kit=w.works.cards.hearth.cost.duplicate()
	w.pilot.cargo=kit.duplicate()
	if not await erect():return false
	verify(w.pilot.cargo.is_empty(),"One complete bill charged on placement")
	await tap(KEY_E)
	await wait(18)
	if not await reload():return false
	verify(w.hab.seal_stage(home)==1 and w.hab.state[home].fit_left>0.,"Resume liner seating")
	if not await recover_home():return false
	verify(w.pilot.cargo==kit and w.commission.flight_kj==10800.,"Unstarted kit and charge refunded exactly")
	if not await erect() or not await mount():return false
	verify(w.hab.state[home].charge==10800. and w.commission.flight_kj==0.,"Transfer launch reserve to regulator")
	if not await recover_home():return false
	verify(w.pilot.cargo==kit and w.commission.flight_kj==10800.,"Recover mounted parts without duplicating them")
	if not await erect() or not await mount():return false
	await tap(KEY_E)
	await wait(150)
	var filled:float=w.hab.zones[home].air
	verify(filled>30. and filled<120. and not w.works.bills[home].has("cartridge"),"Cartridge becomes real gas")
	var plan:Dictionary=w.works.salvage_plan([home])
	verify(plan.stock.get("cartridge",0)==1 and not plan.cost.has("cartridge"),"Full gas pack counted once for recovery")
	if not await reload():return false
	verify(w.hab.zones[home].air>=filled and w.hab.zones[home].air<filled+12.,"Resume pumping from physical fill")
	verify(w.commission.flight_kj==0. and w.hab.state[home].charge<10800.,"No fresh battery on reload")
	await wait(250)
	verify(w.hab.state[home].test_hold>0. and not w.hab.inspect(home).safe,"Hold only after filling")
	w.hab.state[home].charge=0.
	await wait(120)
	verify(w.hab.state[home].test_hold==0. and not w.hab.inspect(home).powered and not w.hab.breathable(H01.pos),"Outage resets hold and blocks entry")
	await tap(KEY_E)
	verify(w.hab.seal_stage(home)==3 and not w.commission.hint(home).enabled,"No free emergency charge")
	w.pilot.retain("cell",2)
	await tap(KEY_E)
	await tap(KEY_E)
	await wait(115)
	verify(w.pilot.cargo.get("cell",0)==1 and w.hab.state[home].charge>3550.,"Single emergency cell, no duplicate on repeated input")
	if not await reload():return false
	verify(w.hab.state[home].test_hold>1. and w.hab.seal_stage(home)==3,"Resume uninterrupted hold")
	await wait(185)
	verify(w.hab.inspect(home).commissioned and w.hab.breathable(H01.pos),"Can recover from power failure")
	backup_shift()
	simultaneous_cuts()
	var stored:float=w.hab.state[home].charge
	if not await recover_home():return false
	verify(w.commission.flight_kj==stored and stored<3600.,"Only remaining charge follows the recovered regulator")
	verify(w.pilot.cargo.get("cartridge",0)==1 and absf(w.hab.vented)<.001,"One sealed cartridge recovered without venting")
	if not await erect() or not await mount():return false
	verify(w.hab.state[home].charge==stored and w.commission.flight_kj==0.,"Repeated build cannot top up spent battery")
	w.hab.state[home].charge=0.
	w.pilot.take("cell",1)
	await tap(KEY_E)
	verify(w.hab.seal_stage(home)==2 and w.works.bills[home].has("cartridge"),"No battery or grid leaves cartridge ready")
	w.pilot.retain("cell",1)
	await tap(KEY_E)
	await wait(95)
	verify(w.hab.seal_stage(home)==3 and w.pilot.cargo.is_empty(),"Later home needs power to start")
	w.hab.state[home].reserve-=1.
	verify(not w.works.salvage_plan([home]).stock.has("cartridge"),"Cannot bottle a partial pack")
	w.actor.warp(Vector3(0.,1.,20.),0.,0.)
	if not await recover_home():return false
	verify(w.commission.flight_kj==0. and w.pilot.cargo.is_empty() and w.caches.values().any(func(c):return not c.get("rescue_cache",false)),"Remote salvage leaves supplies at the site")
	verify(is_equal_approx(w.hab.vented,299.),"Partial pack vented once")
	var damaged:Dictionary=w.snapshot()
	verify(Manifest.valid(damaged),"Valid snapshot")
	for value in [-1.,10800.5,INF,NAN,"invalid"]:
		damaged.flight_kj=value
		verify(not Manifest.valid(damaged),"Reject invalid battery")
	return await remote_recovery()

func remote_recovery()->bool:
	# The earlier partial pack vented. This time the full contents of
	# the pressure loop return to a field case instead of the backpack.
	for id in w.caches.keys():w.remove_cache(id)
	w.actor.warp(Vector3(0.,.1,-24.),0.,0.)
	await wait(30)
	w.pilot.cargo=kit.duplicate()
	w.commission.flight_kj=10800.
	if not await erect() or not await mount():return false
	await tap(KEY_E)
	for step in 18:
		await wait(60)
		if w.hab.seal_stage(home)==4:break
	if not verify(w.hab.inspect(home).commissioned and w.commission.air_recovery(home).pack,"Sealed shell can return one cartridge"):return false
	w.actor.warp(Vector3(0.,1.,20.),0.,0.)
	await wait(24)
	w.book.open("tools")
	w.book.tab=2
	w.book.rebuild()
	if not await pick("undo"):return false
	if not verify(w.book.page=="change" and w.book.context.operation=="undo","Review remote Undo before recovering the gas"):return false
	if not await pick("confirm"):return false
	await close_pages()
	if not verify(w.caches.size()==1 and not w.works.sites.has(home) and w.pilot.cargo.is_empty(),"One remote case, no duplicate in the suit"):return false
	var id:int=w.caches.keys()[0]
	verify(w.caches[id].stock==kit and w.commission.flight_kj==0.,"Every part and exactly one cartridge stay at the site")
	var valid:=Manifest.valid(w.snapshot())
	verify(valid,"The refund can be saved before the player returns")
	# Machinery can also supply StringName keys from its running counters.
	w.refund({&"water":2,&"spent_kit":1},H01.pos)
	if not verify(Manifest.valid(w.snapshot()),"Process leftovers fit the same field case format") or not valid:return false
	var expected:Dictionary=w.caches.duplicate(true)
	if not await reload():return false
	return verify(w.caches==expected and w.caches[id].stock==kit and w.pilot.cargo.is_empty(),"Remote salvage survives save and reload intact")

func exercise():
	await cold()
	seed(48211)
	if await fresh():
		w=shell.world
		if not await prove() and not failures:verify(false,"Test interrupted")
	finish()
