extends "res://tests/frontier/commission.gd"
## Seeded rescue drills with fault injection. Gas exhaustion uses the real
## simulation tick, inventory route and colony save system.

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
	await wait(21)
	verify(w.pilot.rescued==recoveries+1 and w.elapsed>=before+300. and w.elapsed<before+302.,"One five-minute recovery")
	return verify(w.pilot.reserve>2398. and w.pilot.charge>.99 and not w.pilot.lamp,"Suit reserve restored and lamp off")

func prove()->bool:
	var route=w.return_walk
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
	verify(w.pilot.cargo=={"regulator":1,"cartridge":1,"cell":2},"No farmable survival spares")
	verify(w.pilot.reserved_kg==0. and w.ops.forge.is_empty() and w.caches.size()==2,"Cancel work and cache ordinary contents")
	var drop:int=w.caches.keys().front()
	var incident:int=w.caches.keys().back()
	verify(w.caches[incident].rescue and w.caches[incident].pos.distance_to(where)<1. and w.caches[incident].stock=={"ore":4},"Cache remains where the reserve ran out")
	w.ops.transfer(incident,1,"ore",4)
	verify(not w.pilot.cargo.has("ore"),"Recovery does not teleport goods")
	if not await reload():return false
	verify(w.caches[drop].stock=={"liner":1} and w.caches[incident].stock=={"ore":4},"Discarded critical and recovery caches survive reload")
	w.actor.warp(where+Vector3.RIGHT*2.,0.,0.)
	w.ops.transfer(drop,1,"liner",1)
	w.ops.transfer(incident,1,"ore",4)
	verify(w.caches.is_empty() and w.pilot.cargo.get("liner")==1 and w.pilot.cargo.get("ore")==4,"Collect all recovered items locally")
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
	w.actor.warp(Vector3(132.,.75,-24.),0.,0.)
	await wait(80)
	verify(route.safe and not route.manual and route.id==home and route.point==w.hab.entry(home),"Direct walk to a usable lock")
	verify(route.seconds==ceili(route.distance/w.actor.WALK)+12 and route.seconds>=65,"Includes cycling allowance")
	if not await equipment():return false
	verify(w.pilot.pin.id==home and w.pilot.pin.pos==route.point,"Exterior pin at entrance")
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
	return verify(w.caches.size()==1 and w.caches.values()[0].stock=={"silica":1},"New cargo stays behind after home recovery")
