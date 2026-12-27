extends "res://tests/frontier/settler.gd"
## Repeat the Northglass field expedition on an isolated Manual 05 copy.
## The seam stays marked while the rig and power feeds come down.

func supplies()->Dictionary:
	var stock:Dictionary=w.pilot.cargo.duplicate()
	for cache in w.caches.values():
		for k in cache.stock:stock[k]=stock.get(k,0)+cache.stock[k]
	return stock

func extract(id:int)->bool:
	var m:Dictionary=w.net.machines[id]
	if not await inspect_station(id):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("pace"):return false
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	if not verify(m.pace==50,"Cut nickel at half speed"):return false
	await close_pages()
	for i in 12:
		if m.stock.get("nickel",0)>=8:break
		if w.pilot.reserve<800.:
			await tap(KEY_I)
			await tap(KEY_E)
			if not await pick("gas"):return false
			await close_pages()
		await tap(KEY_TAB)
		if not await pick("shift") or not await pick("5" if m.stock.get("nickel",0)<4 else "1"):return false
		for tick in 400:
			await wait(10)
			if not w.fast:break
		await wait(22)
		print("CLOCK ",w.elapsed,"  ",w.pilot.reserve,"  ",w.visor.sub)
	if not verify(m.stock.get("nickel",0)>=8,"Extract transfer load"):return false
	print("CUT  ",m.stock,"  powered ",m.powered,"  ",m.progress)
	return await cargo(id,"nickel",8)

func take_down()->bool:
	await wait(70)
	var id:int=w.works.nearest("bore",w.actor.position)
	if not verify(id>0,"Find the installed borer"):return false
	var pin:Dictionary=w.pilot.pin.duplicate(true)
	print("PIN ",pin.get("id")," ",pin.get("name"),"  ",w.pilot.cargo," payload ",w.pilot.load_kg())
	if not verify(pin.get("id") is String,"Mineral pin is set"):return false
	if w.pilot.cargo.get("nickel",0)<8 and not await extract(id):return false
	if not await inspect_station(id):return false
	await tap(KEY_Q)
	if not await pick("remove"):return false
	await capture("01-dismantle")
	var plan:Dictionary=w.works.salvage_plan([id])
	var expected:=supplies()
	for parts in [plan.cost,plan.stock]:
		for k in parts:expected[k]=expected.get(k,0)+parts[k]
	print("PROMISED  ",plan,"   pack ",w.pilot.load_kg(),"  ",w.pilot.cargo)
	await tap(KEY_ENTER)
	await wait(16)
	print("REFUND ",w.pilot.cargo,"  ",w.caches,"  ",w.visor.headline,"  ",w.visor.sub)
	await capture("02-salvage")
	if not verify(id not in w.works.sites and supplies()==expected,"All construction parts, cargo and feeds recovered once"):return false
	if not verify(w.pilot.pin==pin,"Keep the seam marked"):return false
	print("PAYLOAD ",w.pilot.load_kg())
	if not await reload():return false
	return verify(supplies()==expected,"Dismantled materials persist")

func exercise()->void:
	await cold()
	await tap(KEY_ENTER)
	if await settle():
		w=shell.world
		verify(await take_down(),"Gallery borer dismantle")
	finish()
