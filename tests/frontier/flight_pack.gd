extends "res://tests/frontier/field_run.gd"
## Exercise the flight control through Inventory and movement keys. The
## numerical sweep separately tests the braking law on a level surface.
const Jet:=preload("res://scripts/frontier/play/flight_pack.gd")
var apex:=0.
var engine_out:=0.
var worst_air:=0.
var touchdown_speed:=0.
var landed:=false
var hold_at:=0.

func sweep()->void:
	var worst:=0.
	var smallest:=INF
	var cases:=0
	for hz:int in [30,60,120]:
		var dt:=1./hz
		for cargo in [0.,5.,45.,90.]:
			var a:=Jet.acceleration(cargo)
			for up in [-6.,0.,6.]:
				for side in [0.,6.,12.]:
					for altitude in [2.,12.,37.,110.,250.,853.]:
						var v:=Vector3(side,up,0.)
						var h:float=altitude
						var fuel:=Jet.landing_reserve(h,v,a)
						var start:=fuel
						var bounded:=true
						for tick in 85*hz:
							var coast:=v-Vector3.UP*Jet.GRAVITY*dt
							var impulse:=minf(a*dt,fuel*Jet.GRAVITY)
							v=Jet.guide(coast,h,a,dt,impulse)
							var used:=coast.distance_to(v)
							bounded=bounded and used<=impulse+.00002
							fuel=maxf(0.,fuel-used/Jet.GRAVITY)
							h+=v.y*dt
							if h<=0.:break
						verify(bounded and fuel>.03 and fuel<=start,"No free impulse, including an almost empty pack")
						verify(h<=0. and -v.y<7.,"No hard landings under reachable braking")
						worst=maxf(worst,-v.y)
						smallest=minf(smallest,fuel)
						cases+=1
	print("Guidance sweep  %d descents   max ground speed %.2f m/s   min reserve %.3f s"%[cases,worst,smallest])

func radar():
	# Flight radar must see a real deck above terrain and below an
	# overhang, then see through the gap when the deck is removed.
	var probe:=CharacterBody3D.new()
	probe.collision_mask=w.actor.collision_mask
	probe.collision_layer=0
	root.add_child(probe)
	probe.position=w.actor.position+Vector3(0,33,0)
	var deck:=StaticBody3D.new()
	deck.collision_layer=4
	root.add_child(deck)
	deck.position=probe.position+Vector3.DOWN*9.5
	var ceiling:=StaticBody3D.new()
	root.add_child(ceiling)
	ceiling.position=probe.position+Vector3.UP*5.
	for obstacle in [deck,ceiling]:
		var shape:=BoxShape3D.new()
		shape.size=Vector3(12.,1.,12.)
		var collider:=CollisionShape3D.new()
		collider.shape=shape
		obstacle.add_child(collider)
	await wait(3)
	var jet:=Jet.new()
	verify(absf(jet.sense(probe)-9.)<.02,"Read the elevated deck under an overhang")
	deck.queue_free()
	await wait(3)
	verify(absf(jet.sense(probe)-33.)<.15,"Read the real ground with the deck gone")
	ceiling.queue_free()
	probe.queue_free()

func manual_override():
	w.pilot.propellant=100.
	var old:float=w.actor.position.y
	w.tool_command("jet")
	key(KEY_SPACE,true)
	await wait(93)
	key(KEY_SPACE,false)
	await wait(135)
	verify(w.actor.position.y>old+4. and absf(w.actor.velocity.y)<.05,"Release to hover")
	var hold:float=w.pilot.propellant
	await wait(60)
	verify(absf(hold-w.pilot.propellant-1.)<.005,"One second of hover")
	w.pilot.propellant=11.
	await wait(3)
	verify(w.flight_pack.automatic and w.thrust,"Low reserve takes over")
	w.tool_command("jet")
	verify(not w.flight_pack.automatic and not w.thrust,"Manual cutoff still works")
	await wait(228)
	verify(w.actor.is_on_floor(),"Ballistic return from a short hover")
	w.pilot.propellant=9.
	w.tool_command("jet")
	await wait(3)
	verify(not w.thrust and w.pilot.propellant==9.,"Grounded reserve cannot be wasted on a takeoff")

func fuel_test():
	var p:Vector3=w.actor.position
	for id in [801,802,803]:verify(w.net.add(id,"tank",p+Vector3.RIGHT*float({801:1.,802:12.,803:13.}[id]),0.),"Reservoir")
	for id in [801,802,803]:w.net.deposit(id,"oxygen" if id==801 else "hydrogen",5)
	w.pilot.propellant=0.
	verify(w.ops.fuel(801).contains("hydrogen") and w.pilot.propellant==0.,"Reservoir actions stay local to that tank")
	verify(w.ops.fuel(803).contains("12 m"),"No remote refuelling")
	verify(w.ops.fuel().contains("150") and w.net.machines[801].stock.oxygen==5,"Pack finds the charged tank even with oxygen closer")
	verify(w.net.machines[802].stock.get("hydrogen",0)==0 and w.net.machines[803].stock.hydrogen==5,"Only the five nearby batches were used")
	for id in [801,802,803]:w.net.machines.erase(id)

func resume_burn():
	await tap(KEY_F5)
	var snap:Dictionary=shell.archive.read("quick").state
	verify(snap.thrust and snap.auto_land,"Landing controller on disk")
	await tap(KEY_F9)
	await tap(KEY_F9)
	if not await settle():return false
	w=shell.world
	w.visor.interface_scale=1.25
	return verify(w.thrust and w.flight_pack.automatic and w.pilot.propellant<=hold_at,"Continue automatic descent after loading")

func takeoff()->bool:
	w.pilot.propellant=39.
	await tap(KEY_I)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(await pick("thrust") and w.thrust,"Enable flight from Inventory"):return false
	await wait(10)
	var ground:float=w.actor.position.y
	var asked:=false
	var before:=false
	var reloaded:=false
	var armed:=false
	key(KEY_SPACE,true)
	for i in 3600:
		var h:float=w.actor.position.y-ground
		apex=maxf(apex,h)
		if apex>1. and w.actor.is_on_floor():
			landed=true
			break
		if not w.thrust:engine_out=maxf(engine_out,h)
		if w.flight_pack.automatic:
			if not asked:
				asked=true
				hold_at=w.pilot.propellant
				await capture("02-auto")
			if not reloaded and w.actor.velocity.y< -1.5:
				reloaded=true
				key(KEY_SPACE,false)
				if not await resume_burn():return false
			if not armed and w.actor.velocity.y< -9.:
				armed=true
				await capture("03-brake")
		elif h>26. and not before:
			before=true
			await capture("01-lift")
		touchdown_speed=w.actor.velocity.y
		var air:float=w.pilot.reserve
		await wait()
		worst_air=maxf(worst_air,air-w.pilot.reserve)
	key(KEY_SPACE,false)
	print("JET   %.2f kg   peak %.2f m   auto %.2f s   empty %.2f m   contact %.2f m/s   lost %.1f   %.2f s remaining"%[w.pilot.load_kg(),apex,hold_at,engine_out,touchdown_speed,worst_air,w.pilot.propellant])
	verify(landed and not w.thrust and not w.flight_pack.automatic,"Grounded and disarmed")
	verify(worst_air<1. and engine_out<.02 and apex>80. and touchdown_speed> -2.,"Land on the bench under power")
	verify(before and reloaded and armed and hold_at>12. and w.pilot.propellant>1.,"High pass reserves more fuel than the minimum")
	await wait(14)
	await capture("04-ground")
	return true

func exercise():
	RenderingServer.render_loop_enabled=false
	sweep()
	await cold()
	if not await fresh(1):finish();return
	w=shell.world
	await wait(60)
	w.visor.interface_scale=1.25
	await radar()
	fuel_test()
	var goods:Dictionary=w.pilot.cargo.duplicate()
	w.pilot.cargo={"plate":300}
	w.tool_command("jet")
	verify(not w.thrust,"Cannot launch overweight")
	w.pilot.cargo=goods
	if await takeoff():await manual_override()
	finish()
