extends "res://tests/frontier/film_stock.gd"
## Order the flight electronics at their actual stations. Keep the same
## workshop stock and power network as the cold storage qualification.
func instrument_order()->bool:
	rig()
	if not await stroll(18,-21):return false
	if not await plan_shipment():return false
	var wash_id:int=w.works.nearest("purifier",origin)
	var sorter:int=w.works.nearest("separator",origin)
	if not await order_batch(wash_id,"clean_water",2,"76-water"):return false
	if not await stroll(18,-12):return false
	if not await order_batch(sorter,"zirconia",1,"77-ceramics"):return false
	if not await stroll(13,-12) or not await stroll(6,-10):return false
	if not await queue_at(furnace,"78-silicon"):return false
	if not await stroll(3,-12) or not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	if not await queue_at(press_id,"79-coils"):return false
	if not await stroll(3,-7) or not await pipe_walk(3,-12):return false
	if not await stroll(13,-12) or not await stroll(18,-12) or not await stroll(18,-21):return false
	if not await queue_at(mill,"80-instruments"):return false
	machine_report()
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await instrument_order())
