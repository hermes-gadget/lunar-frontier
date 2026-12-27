extends "res://tests/frontier/first_service.gd"
## Travel home alongside a working freight rotation. The lab order uses
## the player's workshop stock once the rover is parked in the yard.
func sign_back_in()->bool:
	var d=w.freight.transit
	cold_site=w.works.sites[w.works.nearest("digger",d.stops[far_stop].pos)].pos
	if not verify(d.trips==1 and d.delivered.get("ice")==48 and w.pilot.checklist.is_empty(),"Tern receipt after cold load"):return false
	# One lane over this ridge. Let the returning Tern get back to the
	# socket before taking Kestrel down the same centreline in opposition.
	var v:Dictionary=d.fleet.values()[0]
	for i in 6:
		if v.mode=="home":break
		if not await rest("1"):return false
	if not verify(v.mode=="home","Wait for the returning lane to clear"):return false
	if not await walk(w.freight.rover.position,4.,false):return false
	if not await inspect_station(w.freight.vehicle):return false
	if w.pilot.pin.has("trace") and not await pick("follow"):return false
	if not await pick("follow") or not await pick("board"):return false
	await wait(55)
	if not verify(w.freight.driving and w.pilot.pin.get("trace")==-1,"Old trail still usable with a Tern attached"):return false
	return await reload()

func back_to_work()->bool:
	rig()
	var d=w.freight.transit
	var mass:int=d.stock(local_stop,"ice")
	var route:Dictionary=d.lines.values()[0]
	print("HOMEWARD ",w.actor.position," ice ",mass," freight ",d.vehicles(route.id))
	if not verify(mass>=52 and w.hab.inspect(home).safe,"Freight at the depot and air at Hearth"):return false
	if not await stroll(-19,-11) or not await stroll(-10,-13) or not await stroll(6,-11):return false
	account("HOME")
	await tap(KEY_TAB)
	if not await pick("orders") or not await pick("crew/1"):return false
	if not verify(w.book.current().id=="design/workshop","Staff a laboratory opens on W03"):return false
	await capture("159-lab")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.book.context.get("suite")=="biosystems","Controller opens a custom lab"):return false
	var kit:={}
	for kind in ["room","lab","greenhouse"]:
		var card:Dictionary=w.works.cards[kind]
		for k in card.cost:kit[k]=int(kit.get(k,0))+card.cost[k]
	if not verify(w.works.target_items(w.book.context)==kit,"All three bills including electronics, growth media and glazing"):return false
	if not await pick("bill"):return false
	await capture("160-lab-order")
	await close_pages()
	if not await reload():return false
	if not verify(w.works.target_items(w.pilot.checklist)==kit and w.works.target_name(w.pilot.checklist)=="Biosystems laboratory","Lab parts survive cold world reload"):return false
	var stock:Dictionary=w.works.workshop_stock(w.actor.position)
	var plan:Dictionary=w.net.plan_bundle(kit,w.era(),stock.total)
	print("WING ",kit,"   missing ",plan.missing,"   orders ",plan.runs)
	return true

func exercise():
	if not await join_campaign() or not stations():finish();return
	if w.freight.rover.position.distance_to(w.works.sites[far_stop].pos)<50.:
		if not w.freight.driving and not await sign_back_in():await close_leg(false);return
		if not await turn_round() or not await follow_route(true,110.,155):await close_leg(false);return
		if not await reload():await close_leg(false);return
	await close_leg(await back_to_work())
