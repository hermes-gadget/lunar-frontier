extends "res://tests/frontier/gallery_ore.gd"
## Optional field test. Copy a standard campaign drive_test checkpoint into
## a private profile. Leave the borer at 90% without adding another bank.
func use_guard()->bool:
	var id:int=w.works.nearest("bore",w.actor.position)
	if not verify(id>0,"Campaign bore present"):return false
	var m:Dictionary=w.net.machines[id]
	if not verify(m.pace==90 and m.ore=="nickel" and m.stock.is_empty(),"Unmodified drive test"):return false
	if not await order_batch(id,"nickel",8,"10-uncooled"):return false
	await wait(48)
	if not await inspect_station(id):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("rules") or not await pick("forecast"):return false
	await wait(8)
	var b=w.book
	if not verify(b.page=="grid" and w.net.machines[int(b.current().id)].bus==m.bus,"Select the borer's remote circuit"):return false
	await capture("11-projection")
	var series=preload("res://scripts/frontier/industry/outlook.gd")
	var risk:=series.sample(w.net,id,w.sunlight)
	print("RISK  ",risk.trip,"  heat ",risk.peak_heat,"  ",m.kw," kW   ",m.status)
	verify(risk.trip_id==id and risk.trip>0.,"Uncooled bore can trip")
	await pad(JOY_BUTTON_B)
	if not await pick("heat") or not verify(m.heat_watch,"Enable heat guard"):return false
	await capture("12-armed")
	if not await pick("forecast"):return false
	await wait(12)
	var guarded:=series.sample(w.net,id,w.sunlight)
	print("PROTECTED ",guarded.hold,"  heat ",guarded.peak_heat)
	verify(guarded.hold>0. and guarded.trip<0.,"Rest instead of tripping")
	await capture("13-projected-rest")
	await close_pages()
	var start:float=w.elapsed
	if not await rest("1"):return false
	var rests:=0
	while w.elapsed-start<180. and m.get("hold_reason","")!="heat" and not m.tripped:
		await wait(24)
	print("REACHED  ",w.elapsed-start," s   ",m.heat," °C  ",m.status,"   ",m.progress)
	if not verify(not m.tripped and m.hold_reason=="heat","Actual controlled stop"):return false
	var progress:float=m.progress
	var stored:float=w.net.grid.networks[m.bus].charge
	if not await inspect_station(id):return false
	await capture("14-resting")
	if not await pick("rules") or not await pick("forecast"):return false
	await capture("15-cooling")
	await close_pages()
	if not await reload():return false
	m=w.net.machines[id]
	verify(m.hold_reason=="heat" and m.progress==progress,"Resume same cut after save without losing progress")
	# The save boundary precedes the first rebuilt electrical dispatch.
	await wait(41)
	if not verify(m.bus in w.net.grid.networks,"Restored circuit after the first grid tick"):return false
	verify(is_equal_approx(w.net.grid.networks[m.bus].charge,stored),"No energy draw at rest")
	var previously:=false
	for i in 14:
		if m.jobs.is_empty():break
		if w.pilot.reserve<690.:
			await tap(KEY_I)
			await tap(KEY_E)
			if not await pick("gas"):return false
			await close_pages()
		if not await rest("1"):return false
		if m.hold_reason=="heat" and not previously:rests+=1
		previously=m.hold_reason=="heat"
		if not verify(not m.tripped and m.heat<77.,"Automatic duty cycle"):return false
	print("OUTPUT  ",m.stock,"  time ",w.elapsed-start,"  observed stops after reload ",rests)
	if not verify(m.jobs.is_empty() and m.stock=={"nickel":8},"Recover the requested ore in full"):return false
	if not await cargo(id,"nickel",8):return false
	await capture("16-collection")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await use_guard())
