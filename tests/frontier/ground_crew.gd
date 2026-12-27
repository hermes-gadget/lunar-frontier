extends "res://tests/frontier/tanker_shift.gd"
## Replenish the flight tanks from the moon ice arriving at the original
## depot. No pass-through pipe can put gas directly into a pad manifest.
func return_from_chiller()->bool:
	if not await stroll(32,-28) or not await stroll(30,-21):return false
	if not await pipe_walk(24,-21.5) or not await pipe_walk(18,-21):return false
	return await back_to_air()

func stage_chiller(pairs:int,balance:=true)->bool:
	rig()
	var wash:int=w.works.nearest("purifier",origin)
	stack_id=w.works.nearest("electrolyser",origin)
	var chiller:int=w.works.nearest("cold",origin)
	if not await stroll(13,-12) or not await stroll(18,-12) or not await stroll(18,-21):return false
	if not await order_batch(wash,"purifier",ceili(pairs/2.)):return false
	if not await pipe_walk(24,-21.5) or not await order_batch(stack_id,"electrolyser",pairs):return false
	if not await pipe_walk(30,-21) or not await stroll(32,-28) or not await stroll(34,-31):return false
	# Refining the tanker hardware consumes hydrogen. On later launches
	# the oxygen left over from those runs can fill the electrolyser before
	# all 24 hydrogen units are made. Chill the overstocked gas first.
	var order:=["hydrogen_liquid","oxygen_liquid"]
	if balance and w.ops.stock(stack_id).get("oxygen",0)>=pairs:order.reverse()
	print("CHILL ORDER  ",order,"    ",w.ops.stock(stack_id))
	if not await order_batch(chiller,order.front(),pairs):return false
	if not await order_batch(chiller,order.back(),pairs,"113-dewar"):return false
	cryo_state(chiller)
	return true

func liquid_order(pairs:int,watch_inside:=false)->bool:
	return await stage_chiller(pairs) and await check_fill(watch_inside)

func check_fill(watch_inside:bool)->bool:
	var chiller:int=w.works.nearest("cold",origin)
	var flight:int=w.works.nearest("pad",origin)
	var m:Dictionary=w.port.manifests[flight]
	if not m.automatic and not m.loading:
		await tap(KEY_TAB)
		if not await pick("port") or not await pick("load"):return false
		await capture("114-count")
		await close_pages()
		if not verify(m.loading,"Local ground crew accepts order"):return false
	# An entire second fill takes longer than a safe single EVA. Let
	# ground operations work while the engineer is back in Hearth.
	if watch_inside and not await return_from_chiller():return false
	for i in 14:
		if not watch_inside and w.pilot.reserve<745.:break
		if not await rest("1" if w.pilot.reserve<1000. else "5"):return false
		cryo_state(chiller)
		print("FILL ",m.stock,"    ",w.port._launch_hold(flight))
		if w.port.loaded(flight):break
	if not verify(w.port.loaded(flight) and m.stock==m.paid and m.stock==w.port.PARTS,"Supply tanker and 48 liquid parcels to the site"):return false
	await tap(KEY_TAB)
	if not await pick("port"):return false
	await capture("115-manifest")
	await close_pages()
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await liquid_order(20))
