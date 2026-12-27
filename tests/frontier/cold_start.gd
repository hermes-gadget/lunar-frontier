extends "res://tests/frontier/liquefier.gd"
## Produce both propellants in the yard. Leave liquid in the assigned
## tanks. The flight pad does not exist at this stage.
func cryo_state(cooler:int)->void:
	var net=w.net
	print("FIRM ",net.cold_reading(net.machines[cooler]).note,"   ",w.pilot.reserve)
	for key in ["purifier","electrolyser","cold","oxidant","fuel"]:
		var pos:=origin+OX_SITE if key=="oxidant" else origin+FUEL_SITE
		var id:int=w.works.nearest("tank",pos) if key in ["oxidant","fuel"] else w.works.nearest(key,origin)
		var m:Dictionary=net.machines[id]
		print("CHILL  ",key,"  ",m.recipe,"   ",m.status,"  ",m.stock,"  ",m.batch,"  ",m.jobs.size())

func gas_orders()->bool:
	rig()
	stack_id=w.works.nearest("electrolyser",origin)
	var plant:int=w.works.nearest("cold",origin)
	var wash_id:int=w.works.nearest("purifier",origin)
	cryo_state(plant)
	if not await order_batch(plant,"hydrogen_liquid",8,"68-liquid-hydrogen"):return false
	if not await order_batch(plant,"oxygen_liquid",8,"69-liquid-oxygen"):return false
	if not await stroll(32,-28) or not await stroll(30,-21):return false
	if not await pipe_walk(24,-21.5) or not await order_batch(stack_id,"electrolyser",8):return false
	if not await pipe_walk(18,-21) or not await order_batch(wash_id,"purifier",4):return false
	for i in 5:
		if not await rest("1"):return false
		cryo_state(plant)
		if w.net.cold_reading(w.net.machines[plant]).seconds>=60.:break
	if not verify(w.net.cold_reading(w.net.machines[plant]).seconds>=60.,"Hold 75 kW on the working cryoplant grid"):return false
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await capture("70-trial")
	await close_pages()
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await gas_orders())
