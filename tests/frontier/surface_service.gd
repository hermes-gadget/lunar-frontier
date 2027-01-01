extends "res://tests/frontier/survey_prints.gd"
## Controlled handover fixture. The paid campaign replay independently
## manufactures the first two orders. This trial supplies each stack directly.
const CareerState:=preload("res://scripts/frontier/sim/career.gd")

func existing()->void:
	for counter in [0,1,2,3,7,14,80]:
		var entry:Dictionary=CareerState.SURFACE[counter%3]
		var part:String=entry.cargo.keys()[0]
		var older:={"era":9,"contract":counter,"deliveries":{part:1}}
		var restored:=CareerState.new()
		restored.restore(older)
		verify(restored.demand()==entry.cargo and restored.outstanding().get(part,0)==entry.cargo[part]-1,"Preserve older partial order "+str(counter))
		var copy:=CareerState.new()
		copy.restore(restored.snapshot())
		verify(copy.outstanding()==restored.outstanding() and copy.surface_slot==counter%3,"Keep current order across the next reload")
	var names:={}
	var used:={}
	for job in CareerState.SURFACE:
		verify(not names.has(job.name) and job.brief.length()>40,"Each order has a unique customer brief")
		names[job.name]=true
		for key:String in job.cargo:used[key]=true
	for key in ["suit_pack","toolkit","seal_kit","air_loop"]:
		verify(used.has(key),"A customer for "+key)

func _request(slot:int)->bool:
	var job:Dictionary=CareerState.SURFACE[slot]
	var due:Dictionary=w.career.outstanding()
	if not verify(due==job.cargo and w.career.surface_slot==slot,"Expected cargo for "+job.name):return false
	var data:Dictionary=w.net.plan_bundle(due,9,{})
	verify(not data.runs.is_empty(),"Plan the complete order "+job.name)
	var first:String=due.keys()[0]
	w.pilot.cargo={first:1}
	var b=w.book
	b.open("orders")
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(b.current().id=="surface" and b.current().description.contains(job.brief),"Customer brief on the surface objective"):return false
	verify(b.current().readout=="OPTIONAL","Prior deliveries never complete the open order")
	if slot==3:await capture("print-01-traverse")
	await pad(JOY_BUTTON_A)
	if not verify(b.tab==1 and b.current().id=="deliver","Reach the handover desk"):return false
	if not verify(b.current().details.quote.giving=={first:1},"Charge only the carried stack"):return false
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="handover" and w.pilot.cargo=={first:1},"Review without spending"):return false
	if slot==0:
		await pad(JOY_BUTTON_DPAD_DOWN)
		await pad(JOY_BUTTON_DPAD_LEFT)
		verify(b.current().id=="units/"+first and b.context.offer.receipt.paid.is_empty(),"Set a zero quantity without confirming")
		await pad(JOY_BUTTON_DPAD_RIGHT)
		verify(b.context.offer.receipt.paid=={first:1},"Raise quantity through the selected row")
		for _n in due.size():await pad(JOY_BUTTON_DPAD_DOWN)
		if not verify(b.current().id=="use/1","Reach field pack source"):return false
		await pad(JOY_BUTTON_A)
		verify(b.context.offer.receipt.paid.is_empty() and b.context.offer.exclude==[1],"Exclude the source without losing focus")
		await pad(JOY_BUTTON_A)
		verify(b.context.offer.receipt.paid=={first:1} and w.pilot.cargo=={first:1},"Re-include the source without spending")
		for _n in due.size()+1:await pad(JOY_BUTTON_DPAD_UP)
		if not verify(b.current().id=="send","Return to delivery confirmation"):return false
	await capture("shipment-"+str(slot))
	await pad(JOY_BUTTON_A)
	if not verify(w.career.contract==slot and w.career.deliveries=={first:1} and w.pilot.cargo.is_empty(),"Partial delivery recorded"):return false
	if slot in [3,4,5]:await capture("print-02-shipment-"+str(slot))
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if b.current().id!="surface":await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(b.current().id=="surface" and b.current().readout=="PARTIAL","Distinguish the current partial load from completed orders"):return false
	if slot==4:await capture("print-02-partial")
	b.close()
	if slot==3:
		if not await reload():return false
		if not verify(w.career.contract==slot and w.career.surface_slot==slot and w.career.deliveries=={first:1},"Partial handover after a real load"):return false
	if not verify((Plates.YARD in Plates.available(w))==(slot>=6),"Six completed deliveries required before partial handover "+str(slot+1)):return false
	w.pilot.checklist={"shipment":9,"n":1}
	for key:String in w.career.outstanding():
		w.pilot.cargo={key:w.career.outstanding()[key],"plate":1}
		w.book.open("orders")
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
		await pad(JOY_BUTTON_A)
		if not verify(w.book.page=="handover","Review remaining order"):return false
		await pad(JOY_BUTTON_A)
		w.book.close()
		if not verify(w.pilot.cargo=={"plate":1},"Retain unrelated stock"):return false
	if not verify(w.career.contract==slot+1 and w.career.deliveries.is_empty() and w.pilot.checklist.is_empty(),"Close and unpin "+job.name):return false
	return verify(w.career.surface_slot==(slot+1)%CareerState.SURFACE.size(),"Advance by exactly one request")

func _catalogue()->void:
	# Work backwards from real customers. Two recipes consuming one
	# another are insufficient evidence of a use outside their loop.
	# The suit dock fits tanks directly and the Hearth rack accepts
	# life-support kits. Neither use is a factory recipe or a shipment.
	var sinks:={"cell":1,"traction":1,"tank_mk2":1,"tank_mk3":1,"life_kit":1,
		"produce":2,"meal":1} # Hearth galley, recovery and the orbital watch
	verify(w.net.accepts({"site_kind":"hearth"},"life_kit"),"Crew supply rack receives manufactured kits")
	for bill in w.freight.transit.VEHICLE.values():sinks.merge(bill)
	for bill in CareerState.SHIPMENTS:sinks.merge(bill)
	for tech in CareerState.TECH.values():sinks.merge(tech[3])
	for job in CareerState.SURFACE:sinks.merge(job.cargo)
	sinks.merge(Plates.Trials.PARTS)
	# Pay for landing hardware and orbital products through the same graph.
	# Private drill cores are field samples. Their calibration is a sink,
	# never a prerequisite for ordinary extraction.
	const Rig:=preload("res://scripts/frontier/range/reliefs.gd")
	const Assay:=preload("res://scripts/frontier/sim/cores.gd")
	const Trade:=preload("res://scripts/frontier/orbit/trade.gd")
	const Plans:=preload("res://scripts/frontier/orbit/plans.gd")
	const Ship:=preload("res://scripts/frontier/orbit/voyage_record.gd")
	for key in Rig.EQUIPMENT+Rig.HARDPOINTS:sinks[key]=1
	sinks[Trade.M.SHIP]=1
	sinks[Trade.M.CORE]=1
	for bill in Plans.COST.values():sinks.merge(bill)
	for section in Ship.S+Ship.YARDS:
		sinks.merge(section.stock)
		sinks.merge(section.bulk)
	var earliest:={}
	for sample:String in Assay.Assays.ASSAYS:
		var key:="core_"+sample
		verify(sample in w.net.Catalog.RAW and key in w.net.items and "assay_"+sample in w.net.recipes,"Mine and study "+sample)
		earliest[key]=w.net.Catalog.PULSE_ERA[sample]
		sinks[key]=1
	# The miner unlocks after a player can already hand-cut the three
	# starting minerals. Follow standard recipes in prerequisite order.
	for key in w.net.items:
		if w.net.hand_mineable(key):earliest[key]=0
	for era in 9:
		if era==3:
			# Side streams from an occupied rack, heat jacket and sieve.
			earliest.merge({"spent_kit":3,"warm_water":3,"mineral_fines":3})
		var before:=-1
		while before!=earliest.size():
			before=earliest.size()
			for r in w.net.recipes.values():
				if r.alternate or r.era>era or not earliest.has_all(r.inputs.keys()):continue
				if r.maker!="field" and w.net.cards[r.maker].era>era:continue
				for product in r.outputs:
					if product not in earliest:earliest[product]=era
			if era>=6 and earliest.has(Trade.M.CORE) and earliest.has(Trade.M.SHIP):
				for line in Trade.LINES.values():
					if not earliest.has_all(Plans.COST[line.kind].keys()):continue
					if not earliest.has_all(line.stock.keys()) or not earliest.has_all(line.bulk.keys()):continue
					for product in line.goods.keys()+line.fluid.keys():
						if product not in earliest:earliest[product]=era
	for module in Plans.COST:
		verify(earliest.has_all(Plans.COST[module].keys()),"Build station module "+module)
	for key in Rig.KIT:
		verify(earliest.get(key,99)<=Rig.KIT[key][1],"Manufacture field gear on time   "+key)
	var equipment:={"tank_mk2":2,"tank_mk3":4,"life_kit":3}
	for part in equipment:
		var unlock:int=equipment[part]
		verify(earliest.get(part,99)<=unlock,"Manufacturable when advertised   "+part+" at "+str(earliest.get(part)))
	for card in w.works.cards.values():
		sinks.merge(card.cost)
		for part in card.cost:
			verify(earliest.get(part,99)<=card.era,"Available when listed   "+card.name+"   "+part)
	var previous:=-1
	while previous!=sinks.size():
		previous=sinks.size()
		for line in Trade.LINES.values():
			for product in line.goods.keys()+line.fluid.keys():
				if product in sinks:
					sinks.merge(line.stock)
					sinks.merge(line.bulk)
		for r in w.net.recipes.values():
			for product in r.outputs:
				if product in sinks:sinks.merge(r.inputs)
	for product in earliest:
		verify(product in sinks,"No customer for "+product)
	var non_factory:=["ration","produce","meal","frost","morrow_probe","sable_probe"]
	for item in w.net.items:
		if item in non_factory or item in w.ops.collection.CATEGORIES:continue
		verify(earliest.has(item),"Reachable without recovered recipes · "+item)
	print("Production audit   ",earliest.size()," products   ",w.works.cards.size()," designs   ",CareerState.SURFACE.size()," surface contracts")

func deliveries()->bool:
	_catalogue()
	# Reuse a staffed physical home. Give the fixture the Free play desk.
	w.sandbox=false
	w.unlimited=false
	w.career.era=9
	w.career.refresh(w)
	var record:Dictionary=w.snapshot()
	if not verify(Manifest.valid(record),"Baseline fixture can be saved"):return false
	for invalid in [-1,"2",CareerState.SURFACE.size()]:
		record.career.surface_slot=invalid
		verify(not Manifest.valid(record),"Reject out-of-range and non-numeric slots")
	for i in CareerState.SURFACE.size():
		if not await _request(i):return false
		verify((Plates.YARD in Plates.available(w))==(i>=5),"Yard print still unlocks on the sixth receipt")
	if not verify(Plates.YARD in Plates.available(w) and w.career.demand()==CareerState.SURFACE[0].cargo,"After a full rotation, retain the print"):return false
	if not await open_prints():return false
	await pad(JOY_BUTTON_X)
	if not await hanging(Plates.YARD):return false
	await capture("print-03-freight")
	w.book.close()
	if not await reload():return false
	if not verify(w.career.surface_slot==0 and w.career.contract==CareerState.SURFACE.size() and Plates.YARD in Plates.available(w),"Continuous service persists"):return false
	if not await hanging(Plates.YARD):return false
	await face(w.hab_view.models[room].get_node("WallPrint").global_position)
	await wait(12)
	await capture("print-04-wall")
	return true

func exercise():
	RenderingServer.render_loop_enabled=false
	existing()
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		if await build_house():await deliveries()
	finish()
