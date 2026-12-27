extends "res://tests/frontier/switchyard_order.gd"
## A full train order has a larger picking list than one empty EVA suit.
func switch_shift()->bool:
	rig()
	if not await back_to_air() or not await work_shift("RAIL",35,true):return false
	if not await out_to_work():return false
	var order:Dictionary=w.works.target_items(w.pilot.checklist)
	print("RAIL KIT ",order," ",w.pilot.mass(order)," kg")
	if not verify(w.pilot.mass(order)>w.pilot.load_limit,"Multiple loads needed"):return false
	if not await inspect_station(store):return false
	await capture("121-arrivals")
	await close_pages()
	account("RAIL")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await switch_shift())
