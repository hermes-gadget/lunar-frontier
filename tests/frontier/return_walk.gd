extends "res://tests/frontier/commission.gd"
## Seeded rescue drills with fault injection. Gas exhaustion uses the real
## simulation tick, inventory route and colony save system.

func reserve_advice()->void:
	var p=w.pilot
	var route=w.return_walk
	var start:Vector3=w.actor.position
	var old:float=p.reserve
	var armed:bool=p.emergency
	var exposed=w.visor.exposure
	p.reserve=850.
	p.emergency=true
	w.actor.position=route.point+Vector3.RIGHT*2250.
	route.update(w,true)
	verify(route.safe and route.urgent and route.seconds>900,"A direct walk exceeds the current tank")
	verify("return" in exposed._suit(w).get("action","").to_lower() and "release" not in route.detail(w).to_lower(),"Turn back before spending a reserve that will not fit")
	w.book.open("equipment")
	w.book.change_tab(1-w.book.tab)
	var gas:Array=w.book.rows.filter(func(e):return e.id=="gas")
	verify(gas.size()==1 and "50 s" in gas[0].description and "250 s" in gas[0].description,"Show the usable and lost share before early release")
	w.book.close()
	p.reserve=601.
	verify("release" not in exposed._suit(w).get("action","").to_lower(),"Do not recommend wasting one second of the cartridge")
	p.reserve=600.
	verify("Release reserve" in exposed._suit(w).get("action","") and "release" in route.detail(w).to_lower(),"Offer release once there is room")
	verify(p.emergency and p.reserve==600.,"Urgent advice leaves manual control intact")
	p.reserve=old
	p.emergency=armed
	w.actor.position=start
	route.update(w,true)

func equipment()->bool:
	await tap(KEY_I)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.book.visible and w.book.page in ["inventory","equipment"] and w.book.tab==1,"Reach equipment tab"):return false
	for i in w.book.rows.size():
		if w.book.current().id=="walk":break
		await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="walk","Select walking estimate"):return false
	await capture("return-" + ("home" if w.return_walk.safe else "pod"))
	await pad(JOY_BUTTON_A)
	return verify(not w.book.visible and w.pilot.pin.get("return",false),"Mark return point with controller")

func deplete()->bool:
	var recoveries:int=w.pilot.rescued
	var before:float=w.elapsed
	w.pilot.reserve=.04
	w.pilot.health=.05
	await wait(21)
	verify(shell.menu.page=="incident" and not shell.menu.incident.fatal and paused,"Review protected recovery before resuming")
	await capture("return-incident")
	await tap(KEY_ENTER)
	verify(w.pilot.rescued==recoveries+1 and w.elapsed>=before and w.elapsed<before+1.,"One immediate recovery without elapsed shifts")
	return verify(w.pilot.reserve>898. and w.pilot.health==50. and w.pilot.charge>.99 and not w.pilot.lamp,"Suit reserve restored and lamp off")

func prove()->bool:
	var route=w.return_walk
	var cases:Array=w.caches.keys()
	# Simulate the protected interval for an existing colony without a home.
	w.survival.converted=true
	w.survival.grace=3600.
	verify(route.id==0 and not route.safe and route.name=="Nadir","Wreck has no air")
	if not await equipment():return false
	verify(w.pilot.pin.name.contains("no air") and w.pilot.pin.pos==w._landing,"No shelter implied at pod")
	w.actor.warp(Vector3(14.,.55,-36.),0.,0.)
	await wait(36)
	var where:Vector3=w.actor.position
	w.ops.drop("liner",1)
	w.pilot.lamp=true
	w.pilot.charge=.24
	w.pilot.retain("ore",4)
	w.ops.craft("field_frame",2)
	verify(w.pilot.reserved_kg==32.,"Cargo in portable tool")
	if not await deplete():return false
	verify(w.actor.position.distance_to(w._landing)<.5 and not w.actor.comfortable,"Return beside inert pod")
	verify(w.pilot.cargo.is_empty(),"No farmable survival spares")
	verify(w.pilot.reserved_kg==0. and w.ops.forge.is_empty() and w.caches.size()==cases.size()+2,"Cancel work and cache ordinary contents")
	var drop:int=w.caches.keys()[cases.size()]
	var incident:int=w.caches.keys().back()
	var stored:={"regulator":1,"cartridge":1,"cell":2,"ore":4,"ration":5}
	verify(w.caches[incident].rescue and w.caches[incident].pos.distance_to(where)<1. and w.caches[incident].stock==stored,"Cache remains where the reserve ran out")
	w.ops.transfer(incident,1,"ore",4)
	verify(not w.pilot.cargo.has("ore"),"Recovery does not teleport goods")
	if not await reload():return false
	verify(w.caches[drop].stock=={"liner":1} and w.caches[incident].stock==stored,"Discarded critical and recovery caches survive reload")
	w.actor.warp(where+Vector3.RIGHT*2.,0.,0.)
	w.ops.transfer(drop,1,"liner",1)
	for key in stored:w.ops.transfer(incident,1,key,stored[key])
	verify(w.caches.keys()==cases and w.pilot.cargo.get("liner")==1 and w.pilot.cargo.get("ore")==4,"Collect all recovered items locally")
	# The only replacements needed by a stranded pilot are all buildable
	# from the three permanent starter seams and field recipes.
	for item in ["cartridge","liner","regulator","cell"]:
		var todo:=[item]
		for i in 32:
			if todo.is_empty():break
			var material:String=todo.pop_back()
			if material in ["ore","basalt","silica"]:continue
			var recipe:Dictionary=w.net.recipes.get("field_"+material,{})
			if not verify(not recipe.is_empty() and recipe.era==0 and recipe.maker=="field","Reach "+material+" before Hearth"):return false
			todo.append_array(recipe.inputs.keys())
		verify(todo.is_empty(),"Finite field replacement chain")
	w.actor.warp(Vector3(0.,.1,-24.),0.,0.)
	await wait(30)
	w.pilot.cargo=w.works.cards.hearth.cost.duplicate()
	if not await erect():return false
	route=w.return_walk
	route.update(w,true)
	verify(route.id==home and not route.safe,"Pending seal excluded from air estimates")
	if not await mount():return false
	await tap(KEY_E)
	await wait(665)
	# Approaching backwards is common after working at the ramp console.
	# Keep the use key live even when the door is behind the player.
	var chamber:Vector3=w.hab.lock_center(home)
	await face(w.actor.position+(w.actor.position-chamber)+Vector3.UP)
	await wait(6)
	verify(w._dock==home and "Open outer hatch" in w.prompt and "Turn around" in w.detail,"Call out the hatch behind the player from the foot of the ramp")
	await face(chamber+Vector3.UP)
	await wait(6)
	verify("Open outer hatch" in w.prompt and "Lock pressure" in w.detail,"Restore the pressure and inspection legend when facing the hatch")
	await face(w.actor.position+(w.actor.position-chamber)+Vector3.UP)
	await tap(KEY_E)
	await wait(75)
	verify(w.hab.state[home].outer>.99 and "Turn around" in w.detail,"Use the hatch from the ramp without having to aim at the door")
	w.actor.warp(Vector3(132.,.75,-24.),0.,0.)
	await wait(80)
	verify(route.safe and not route.manual and route.id==home and route.point==w.works.site_pin(home).pos,"Direct walk to a usable lock")
	verify(route.seconds==ceili(route.distance/w.actor.WALK)+12 and route.seconds>=65,"Includes cycling allowance")
	if not await equipment():return false
	verify(w.pilot.pin.id==home and w.pilot.pin.pos==route.point,"Exterior pin at entrance")
	reserve_advice()
	w.pilot.reserve=100.
	route.update(w,true)
	verify(route.urgent,"Warn when little margin for a detour")
	w.career.tech.life=true
	route.update(w,true)
	verify(not route.urgent and route.reserve_seconds(w)==134,"Scrubber extends actual walking reserve")
	w.hab.state[home].charge=0.
	await wait(75)
	route.update(w,true)
	verify(route.safe and route.manual and route.seconds==ceili(route.distance/w.actor.WALK)+24,"Manual airlock takes longer")
	w.hab.state[home].reserve=4.
	route.update(w,true)
	verify(not route.safe,"Insufficient lock gas removes breathing claim")
	w.hab.state[home].reserve=100.
	w.hab.state[home].charge=1500.
	w.pilot.retain("silica",1)
	if not await deplete():return false
	verify(w.actor.comfortable and w.hab.zone_at(w.actor.position)==home,"Recovery uses nearest safe commissioned home")
	return verify(w.caches.size()==cases.size()+1 and w.caches.values().back().stock=={"silica":1},"New cargo stays behind after home recovery")
