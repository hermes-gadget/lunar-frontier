extends "res://tests/frontier/glass_delivery.gd"
## Prepare the pad, flight hall and control building in parallel. Raw
## feedstock remains on automatic delivery with the existing local limits.
const FLIGHT_SITE:={"design/assembly_hall":1,"design/telemetry":1,"design/pad":1}

func ground_order()->bool:
	rig()
	for k in ["plate","wire"]:
		if w.pilot.cargo.has(k) and not await cargo(store,k,w.pilot.cargo[k],false):return false
	if not await yard_order(FLIGHT_SITE,"92-structures",["ore"]):return false
	if not await queue_at(furnace,"93-furnace"):return false
	if not await stroll(3,-12) or not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	if not await queue_at(press_id,"94-foundation"):return false
	if not await stroll(3,-7) or not await pipe_walk(3,-12):return false
	if not await stroll(13,-12) or not await stroll(18,-12):return false
	var sorter:int=w.works.nearest("separator",origin)
	if not await order_batch(sorter,"zirconia",1,"95-dopant"):return false
	if not await stroll(18,-21):return false
	var wash_id:int=w.works.nearest("purifier",origin)
	if not await order_batch(wash_id,"carbon",1,"96-gas"):return false
	if not await queue_at(mill,"97-integration"):return false
	account("RUN")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await ground_order())
