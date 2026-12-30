extends "res://tests/frontier/waterworks.gd"
## Time the salt and resin run for the long ridge shadow. Observe actual
## generation and battery charge, including a reload in darkness.

func current_grid()->Dictionary:
	var grid:Dictionary=w.net.forecast(store,0.,w.sunlight)
	var span_now:Dictionary=w.daylight.forecast(w,store)
	var room:Dictionary=w.hab.inspect(home)
	if grid.is_empty() or span_now.is_empty():return {}
	print("READING %d/%d panels  %.2f kW  %.3f/%.1f kWh  %.0f s to shadow  %.0f s to steady  %.2f nominal  H01 %.2f kWh"%[
		span_now.lit,span_now.panels,grid.generation,grid.charge,grid.capacity,
		span_now.shade,span_now.stable,room.pressure,room.charge])
	return grid

func enter_shadow()->bool:
	wash=w.works.nearest("purifier",origin)
	stack_id=w.works.nearest("electrolyser",origin)
	await wait(36)
	if not await stroll(18,-21):return false
	for i in 12:
		var before:=current_grid()
		if before.is_empty():return verify(false,"Grid and sunlight available")
		var sky:Dictionary=w.daylight.forecast(w,store)
		if sky.lit==0 and sky.stable>320.:break
		if not await rest("5" if sky.shade>280. else "1"):return false
	var dark:=current_grid()
	if not verify(dark.generation<.01 and dark.charge>2.4,"Enter darkness with the two charged banks"):return false
	await face(w.works.sites[wash].pos+Vector3.UP*2.)
	await capture("139-shadow")
	for job in [["brine",2],["salts",2],["carbon",2],["resin",1],["clean_water",1]]:
		if not await order_batch(wash,job[0],job[1]):return false
	if not await rest("1"):return false
	trace_process()
	var grid:=current_grid()
	if not verify(grid.generation<.01 and grid.charge<dark.charge-.025 and w.net.produced.get("brine",0)>0,"Melt ice on stored power"):return false
	if not await inspect_station(wash):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await pick("forecast"):return false
	await capture("140-discharge")
	await close_pages()
	return await reload()

func dawn()->bool:
	wash=w.works.nearest("purifier",origin)
	stack_id=w.works.nearest("electrolyser",origin)
	await wait(50)
	if not verify(current_grid().generation<.01 and w.hab.inspect(home).safe,"Restore shade and habitable home"):return false
	for i in 5:
		if not await rest("1"):return false
		if w.net.machines[wash].jobs.is_empty():break
	trace_process()
	var before:=current_grid()
	var goods:Dictionary=w.ops.stock(store)
	print("PROVISIONS  ",goods)
	if not verify(w.net.machines[wash].jobs.is_empty() and before.generation<.01,"Finish separation before dawn"):return false
	if not verify(goods.get("resin",0)>=4 and goods.get("salts",0)>=8 and goods.get("carbon",0)>=2,"Pack battery and electronics stock"):return false
	if not await stroll(18,-10) or not await stroll(6,-10) or not await stroll(-9,-10) or not await stroll(-22,-8):return false
	if not await walk(surface(w.works.sites[home].pos+Vector3(27,0,16)),.65):return false
	if not await pit_stop(true,true) or not await stroll(18,-10) or not await stroll(18,-21):return false
	for i in 8:
		var span_now:Dictionary=w.daylight.forecast(w,store)
		if not verify(w.hab.inspect(home).safe,"Safe occupied home throughout shift"):return false
		if span_now.lit*2>=span_now.panels and span_now.shade>60.:break
		if not await rest("sunrise" if span_now.lit*2<span_now.panels else "1"):return false
	var first:=current_grid()
	if not await rest("1"):return false
	var charged:=current_grid()
	if not verify(charged.generation>4. and charged.charge>first.charge,"Sun restored and batteries charging"):return false
	await face(w.works.sites[wash].pos+Vector3.UP*2.)
	await capture("141-first-light")
	return true

func exercise():
	if not await join_campaign():finish();return
	# Joining a fresh campaign can reach Hearth, but it cannot supply the
	# commissioned yard that this continuation must actually discharge.
	for kind in ["digger","press","depot","purifier","electrolyser","battery"]:
		if not verify(w.works.nearest(kind,w.actor.position)>0,"Supply the Waterworks checkpoint, seed 115810 · missing "+kind):finish();return
	rig()
	if "--resume-dawn" not in OS.get_cmdline_user_args() and not await enter_shadow():
		await close_leg(false);return
	await close_leg(await dawn())
