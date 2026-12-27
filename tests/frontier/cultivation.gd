extends "res://tests/frontier/roster.gd"
## Convert the freight service's ice into growth media and assemble a lab.

func price_lab()->Dictionary:
	var materials:Dictionary=w.works.target_items(w.pilot.checklist)
	var stock:Dictionary=w.works.workshop_stock(w.actor.position)
	var estimate:Dictionary=w.net.plan_bundle(materials,w.era(),stock.total)
	for k in estimate.runs:
		var recipe:Dictionary=w.net.recipes[k]
		print("LAB ",recipe.maker,"  ",k," × ",estimate.runs[k],"   ",recipe.inputs,"  →  ",recipe.outputs)
	print("LAB REQUIRED ",estimate.required,"   missing ",estimate.missing," at ",w.actor.position)
	return estimate

func get_media()->bool:
	if not verify(w.pilot.checklist.get("suite")=="biosystems","Reopen the laboratory order"):return false
	var house:Dictionary=w.hab.inspect(home)
	print("HOME SUPPLY ",house.cartridges,"  + reserve ",house.with_reserve)
	if not await cargo(store,"ore",4) or not await craft("plate",2):return false
	if not await stroll(-9,-11) or not await stroll(-9,-24):return false
	if not await harvest("basalt",5) or not await craft("tiles",2):return false
	if not await harvest("silica",5) or not await craft("seal",3):return false
	if not await craft("cartridge",1):return false
	print("FIELD BULK ",w.pilot.cargo,"   ",w.pilot.load_kg())
	if not await pit_stop(true,true):return false
	if not await cargo(store,"silica",2,false):return false
	account("PACKED")
	var estimate:=price_lab()
	if not verify(estimate.missing.is_empty(),"Raw materials and clean water by the original yard"):return false
	return await reload()

func process_media()->bool:
	wash=w.works.nearest("purifier",origin)
	stack_id=w.works.nearest("electrolyser",origin)
	if not await stroll(5,-10) or not await queue_at(furnace,"161-silicon"):return false
	if not await stroll(5,-6) or not await queue_at(press_id,"162-tubing"):return false
	if not await stroll(6,-10) or not await stroll(18,-10) or not await stroll(18,-21):return false
	if not await queue_at(wash,"163-cultivation"):return false
	if not await stroll(24,-21.5) or not await queue_at(mill,"164-electronics"):return false
	if not await reload():return false
	for i in 6:
		if not await rest("5"):return false
		account("BIOSYSTEMS")
		trace_process()
		var available:Dictionary=w.ops.stock(store)
		if available.get("grow_bed",0) and available.get("processor",0) and available.get("nutrient",0):break
		if w.pilot.reserve<=660.:break
	var parts:Dictionary=w.ops.stock(store)
	return verify(parts.get("grow_bed",0)==1 and parts.get("processor",0)==1 and parts.get("nutrient",0)==1,"Processor, growth bed and media delivered by belt")

func exercise():
	if not await join_campaign():finish();return
	rig()
	if "--process" not in OS.get_cmdline_user_args() and not await get_media():await close_leg(false);return
	if "--field" in OS.get_cmdline_user_args():await close_leg(true);return
	await close_leg(await process_media())
