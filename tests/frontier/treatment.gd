extends "res://tests/frontier/homeward.gd"
## Fit out the wet process from local metal and the first ice delivery.

func commission_stock()->bool:
	if not await cargo(w.freight.vehicle,"ice",10):return false
	if not await stroll(-19,-11) or not await stroll(-10,-13) or not await stroll(6,-11):return false
	if not await cargo(store,"ice",10,false):return false
	if not await order_batch(furnace,"alloy",8):return false
	if not await stroll(5,-6.5):return false
	for task in [["press",8],["ceramic",1],["filter",3],["wire",8],["rope",6],["mesh",2],["tube",1],["seal",1]]:
		if not await order_batch(press_id,task[0],task[1]):return false
	if not await stroll(18,-10):return false
	if not await order_batch(mill,"cable",3,"129-loom"):return false
	account("WET PROCESS")
	return await reload()

func receive_stock()->bool:
	for i in 6:
		if w.pilot.reserve<=740.:
			if not await stroll(6,-10) or not await stroll(-9,-10) or not await stroll(-22,-8):return false
			if not await walk(surface(w.works.sites[home].pos+Vector3(27,0,16)),.65):return false
			if not await pit_stop(true,true):return false
		if not await rest("5"):return false
		account("DELIVERIES")
		if w.net.machines[press_id].jobs.is_empty() and w.net.machines[mill].jobs.is_empty():break
	if not verify(w.net.machines[press_id].jobs.is_empty() and w.net.machines[mill].jobs.is_empty(),"Both work queues finished"):return false
	var goods:Dictionary=w.works.available(w.actor.position)
	print("AVAILABLE ",goods)
	if not verify(goods.get("cable",0)>=3 and goods.get("filter",0)>=5 and goods.get("frame",0)>=6,"Supplies for both water stations"):return false
	if not await cargo(store,"ore",3) or not await craft("plate",3):return false
	return true

func exercise():
	if not await join_campaign():finish();return
	rig()
	var args:=OS.get_cmdline_user_args()
	if not "--queued" in args and not await commission_stock():
		await close_leg(false);return
	await close_leg("--orders" in args or await receive_stock())
