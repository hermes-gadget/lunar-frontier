extends "res://tests/frontier/spaceway.gd"
## Continuous sim, two camera modes, a seated resume in flight, actual
## zero-g movement and recovery to a landing apron. Uses paid departures.
const SHOTS:={"10-rise":.106,"11-roll":.238,"12-limb":.376,"13-track":.598,"14-align":.81,"15-oriole":.939,"16-contact":.993}
var go_home:=false

func capture(label:String):
	var args:=OS.get_cmdline_user_args()
	if "--single-cabin" in args and label!="20-cabin":return
	if "--single-flight" in args and label!="13-track":return
	if label in ["00-core","00-install","01-apron","03-core"]:return
	await super.capture(label)

func view_flight(leg_name:String,shots:Dictionary)->void:
	if images:
		if not verify(is_instance_valid(carrier.rig.film),"Cabin link   "+leg_name):return
		var view=carrier.rig.film
		var at:float=order().elapsed
		var mode:bool=carrier.where=="up"
		var period:=26. if mode else 22.
		# Visit authored frames without stepping the colony through each
		# leg twice. Frame checks do not mutate or deposit the manifest.
		var original:float=carrier.escape
		for label in shots:
			var arg:PackedStringArray=OS.get_cmdline_user_args()
			if "--single-cabin" in arg:continue
			if "--single-flight" in arg and label!="13-track":continue
			if leg_name=="escape":carrier.escape=period*shots[label]
			else:order().elapsed=period*shots[label]
			carrier.rig.camera(shots[label])
			if not verify(view.eye.is_current() and view.eye.global_transform.is_finite() and view.craft.global_transform.is_finite(),"Camera and hull   "+label):return
			verify(view.eye.fov>16. and view.eye.fov<135. and view.eye.near>0.,"Valid lens   "+label)
			print("SHOT ",label,"   ",view.shot,"   ",view.eye.fov)
			await capture(label)
			if label in ["10-rise","13-track","15-oriole"] and not "--single-flight" in arg:
				carrier.rig.cycle()
				await capture(label+"-seat")
				carrier.rig.cycle()
		if leg_name=="escape":carrier.escape=original
		else:order().elapsed=at
		carrier.rig.camera(carrier.progress())

func skip_ride(dest:String)->bool:
	var start:float=w.elapsed
	var flight_time:float=(26. if carrier.where=="up" else 22.)*(1.-carrier.progress())
	await tap(KEY_E)
	for i in 45:
		if not carrier.flying():break
		await wait()
	verify(absf(w.elapsed-start-flight_time)<.31,"Skipped time contributes once   %.2f / %.2f"%[w.elapsed-start,flight_time])
	return verify(carrier.where==dest,"Reach "+dest+"   /   "+carrier.where+"   "+str(line.alerts))

func board()->bool:
	var r:=order()
	var t:Dictionary=line.stocks(uid)
	var actor_place:Vector3=w.actor.position
	var floor_m:Vector3=w.port.stations[uid].pos
	w.actor.warp(floor_m+Vector3(0.,0.,55.))
	var trial:=r.duplicate(true)
	trial.request="up"
	verify(carrier.passage_hold(trial).contains("38 m"),"Cannot book while away")
	w.actor.warp(actor_place)
	var deposited:int=w.pilot.retain("ore",15)
	verify(deposited>0 and carrier.passage_hold(trial).contains("45 kg"),"Weigh personal equipment")
	verify(carrier.stow(uid).contains("unloaded"),"Move real baggage into hold")
	verify(w.pilot.cargo.is_empty(),"No phantom spare pack")
	verify(w.pilot.retain("frame",1)==1,"One frame as hand luggage")
	verify(w.net.enqueue(factory,"press",2,9)=="","Working shift")
	verify(w.net.deposit(factory,"ore",4)==4,"Operating reserve")
	w.book.open("orbit",{"id":uid})
	if not choose("seat") or not choose("commit"):return false
	if not verify(r.request=="up","Seat reserved, passenger remains in the field"):return false
	w.book.close()
	if not leg("climb"):return false
	if not verify(carrier.where=="up" and w.actor.collision_layer==0,"Secure passenger before camera handoff"):return false
	if not verify(line.stocks(uid).get("oxygen_liquid")==int(t.oxygen_liquid)-r.ticket.fuel and r.ticket.fuel>8,"Pay passenger and cargo mass"):return false
	run_clock(2.2)
	if not images and not await reload_crossing("outbound seat"):return false
	await view_flight("up",SHOTS)
	if "--single-flight" in OS.get_cmdline_user_args():return false
	var air:float=w.pilot.reserve
	if not await skip_ride("orbit"):return false
	if not verify(w.pilot.reserve==air and carrier.trips==1,"Cabin protects the pilot, no surface oxygen drain"):return false
	if not verify(w.pilot.cargo.get("frame")==1 and w.net.produced.get("frame",0)>=1,"Hand luggage and continuing production"):return false
	if not verify(carrier.room.person.is_inside_tree() and carrier.room.eye.is_current(),"Station stage and native camera"):return false
	await wait(8)
	await capture("20-cabin")
	if "--single-cabin" in OS.get_cmdline_user_args():return false
	return account("in the core")

func move()->bool:
	var cabin=carrier.room
	var start:Vector3=cabin.at
	await tap(KEY_V)
	verify(not cabin.assisted,"Switch off damping")
	key(KEY_W,true)
	await wait(53)
	key(KEY_W,false)
	var point:Vector3=cabin.at
	await wait(26)
	verify(start.z>point.z and point.z-cabin.at.z>.34,"Coast through pressure spine")
	await tap(KEY_V)
	await wait(56)
	verify(cabin.assisted and cabin.velocity.length()<.01,"Assist checks drift")
	await tap(KEY_TAB)
	if not verify(w.book.visible and w.book.page=="orbit","Orders opens station controls"):return false
	if not choose("station"):return false
	await capture("21-control")
	w.book.close()
	if not leg("stand",46.):return false
	if not images and not await reload_crossing("Cairn interior"):return false
	cabin=carrier.room
	cabin.yaw=PI
	key(KEY_W,true)
	await wait(157)
	key(KEY_W,false)
	await wait(48)
	verify(cabin.at.z<5.62 and cabin.at.z>4.5,"Dock seal resists the player at speed   "+str(cabin.at))
	await capture("22-gate")
	return verify(cabin.at_gate(),"Can board again")

# The locker holds the equivalent of six earlier 12-ore evacuations.
# Collect one personal find and some commercial ore while carrying the
# original frame. Neither return vehicle can take this mixed pack.
func private_stow()->bool:
	var rack:Dictionary=carrier.dry()
	var before:=rack.duplicate()
	var locked:={"ore":72}
	M.add(carrier.locker,{"ore":72,"crystal":1})
	if not verify(w.geo.take("crystal_002")==1,"Register one real crystal"):return false
	carrier.specimens["crystal_002"]="crystal"
	if not account("Full personal locker"):return false
	carrier.pickup("crystal",true,1)
	verify(w.ops.fragments.get("crystal_002")=="crystal" and carrier.specimens.is_empty(),"Restore serial to passenger")
	var duplicate:Dictionary=w.snapshot().duplicate(true)
	duplicate.orbit.specimens["crystal_002"]="crystal"
	duplicate.orbit.locker.crystal=1
	verify(not Ledger.valid(duplicate),"A returned specimen cannot remain in the locker")
	carrier.pickup("ore",false,6)
	var mixed_bag:={"frame":1,"crystal":1,"ore":6}
	if not verify(w.pilot.cargo==mixed_bag and carrier.locker==locked,
			"Collect private find and six ore beside the paid return gate"):return false
	var trial:=order().duplicate(true)
	trial.request="back"
	if not verify(carrier.passage_hold(trial).contains("45 kg") and carrier.evacuate()!=""
			and carrier.where=="orbit","Pack exceeds seat and remaining capsule allowance"):return false
	# Leave enough room for the frame alone. A failed transfer must not
	# commit that first eligible item or disturb either personal store.
	var free_kg:float=carrier.limit()-M.Holds.mass(w.net.items,rack)
	var ballast:={"ore":floori(free_kg/8.)-1}
	M.add(rack,ballast)
	var full:=rack.duplicate()
	carrier.stow(uid)
	if not verify(rack==full and carrier.dry()==full and w.pilot.cargo==mixed_bag
			and carrier.locker==locked,"Reject the whole commercial batch atomically"):return false
	if not verify(M.take(carrier.dry(),ballast),"Remove only the temporary rack ballast"):return false
	var feedback:String=carrier.stow(uid)
	var expected:=before.duplicate()
	M.add(expected,{"frame":1})
	if not verify(carrier.dry()==expected and carrier.locker==locked
			and w.pilot.cargo=={"crystal":1},"Stow only the commercial goods"):return false
	verify(feedback.contains(w.item("crystal")),"Name the retained find   "+feedback)
	carrier.stow(uid)
	verify(w.pilot.cargo=={"crystal":1} and carrier.dry()==expected and carrier.locker==locked,
			"Stowing again with only a private find moves nothing")
	carrier.pickup("frame",false,1)
	return verify(carrier.dry()==before and w.pilot.cargo=={"crystal":1,"frame":1}
			and carrier.passage_hold(trial)=="","Paid return is possible with the find")

func return_to_pad()->bool:
	var r:=order()
	if not verify(line.queue(r,"once",false,"back")=="","Call a lunar ship from orbit"):return false
	if not leg("berth"):return false
	if not leg("fall",17.):return false
	if not verify(carrier.where=="back" and not carrier.room.scene,"Abandon cabin camera at departure"):return false
	if not images and not await reload_crossing("return seat"):return false
	await view_flight("back",{"30-depart":.134,"31-return":.603,"32-land":.914})
	if not await skip_ride("moon"):return false
	await wait(8)
	verify(w.camera.is_current() and w.actor.collision_layer==2 and w.actor.collision_mask==5 and w.camera.cull_mask!=0,"Pilot, surface and collision restored")
	verify(w.actor.position.distance_to(w.port.stations[uid].pos)<32.,"Reach an actual pad")
	verify(w.pilot.cargo.get("frame")==1 and carrier.trips==2,"No baggage loss during paid transfer")
	await capture("33-home")
	return account("back home")

func capsule()->bool:
	if not leg("stand",5.):return false
	if not verify(line.queue(order(),"once",false,"up")=="","Next seat"):return false
	if not leg("climb"):return false
	if not await skip_ride("orbit"):return false
	w.book.open("orbit",{"id":uid,"mode":"escape"})
	if not choose("evacuate"):return false
	if not verify(carrier.where=="escape" and w.pilot.cargo.is_empty() and carrier.locker.get("frame")==1,"Leave bag behind"):return false
	if not images and not await reload_crossing("escape pod"):return false
	await view_flight("escape",{"40-capsule":.08,"41-coast":.38,"42-reentry":.799})
	if not await skip_ride("moon"):return false
	verify(w.pilot.cargo.is_empty() and carrier.locker.get("frame")==1 and carrier.trips==4,"Capsule cannot move freight")
	verify(carrier.pickup("frame",true,1).contains("cabin") and carrier.locker.get("frame")==1,"Cannot raid orbital locker from surface")
	return account("evacuated")

func exercise()->void:
	await cold()
	configure_quality()
	seed(48211)
	if await fresh(1):
		attach_world()
		if await build_site() and await deploy_core() and await board() and await move():
			if private_stow() and await return_to_pad():
				verify(w.pilot.cargo=={"crystal":1,"frame":1},"Bring the personal find home")
				if await capsule():
					verify(carrier.specimens=={"crystal_002":"crystal"} and not w.ops.fragments,"Locker holds the serial after cold recovery")
					var damaged:Dictionary=w.snapshot().duplicate(true)
					damaged.orbit.specimens.clear()
					verify(not Ledger.valid(damaged),"A crystal in storage still needs its serial")
					verify(carrier.locker=={"ore":72,"frame":1,"crystal":1},
							"Later capsule deposits both items into the same locker once")
	finish()
