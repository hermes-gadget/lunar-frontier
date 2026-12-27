extends "res://tests/frontier/polymer.gd"
## Pay for the resin precursor before placing orders for the avionics.
func separators()->bool:
	rig()
	var works_id:int=w.works.nearest("chemical",origin)
	var wash_id:int=w.works.nearest("purifier",origin)
	stack_id=w.works.nearest("electrolyser",origin)
	for id in [stack_id,wash_id,works_id,store]:
		var machine:Dictionary=w.net.machines[id]
		print("INPUT ",id,"   ",machine.recipe,"   ",machine.status,"  ",machine.stock)
	if not await cargo(store,"plate",w.pilot.cargo.plate,false) or not await cargo(store,"filter",w.pilot.cargo.filter,false):return false
	if not verify(w.net.machines[works_id].recipe=="polymer","Saved starting recipe"):return false
	await face(w.works.sites[works_id].pos+Vector3.UP*2.)
	await capture("75-polymer")
	for i in 5:
		if w.ops.stock(store).get("polymer",0)>=4:break
		if not await rest("1"):return false
		for id in [stack_id,wash_id,works_id]:
			var machine:Dictionary=w.net.machines[id]
			print("INPUT ",id,"   ",machine.recipe,"   ",machine.status,"  ",machine.stock)
	if not verify(w.ops.stock(store).get("polymer",0)>=4,"Polymer sent to workshop"):return false
	if not verify(w.net.machines[works_id].made.get("graphite",0)==0,"Do not spend carbon on the default process"):return false
	if not verify(w.net.machines[works_id].jobs.is_empty() and w.net.machines[works_id].stock.is_empty(),"Release the remaining carbon for the silicon furnace"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await separators())
