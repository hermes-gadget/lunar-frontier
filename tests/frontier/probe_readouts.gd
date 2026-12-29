extends "res://tests/frontier/console_matrix.gd"
## A seated probe can have an empty tank and a zero average for the first
## thirty seconds. Check that the player sees the work taking place without
## looking at the internal stock or guessing whether the ground is suitable.

func _shows(copy:String)->bool:
	return w.book.cap_texts.any(func(t):return t.s.contains(copy))

func probe()->void:
	var patch:Dictionary=w.geo.nearest("frost",w.actor.position,1,"frost").front()
	var part:Dictionary=w.works.snap("oxy_station",patch.pos,0,false,0)
	w.pilot.cargo=w.works.cards.oxy_station.cost.duplicate()
	var tap:int=w.next_id
	var issue:String=w.works.place([part])
	if not verify(issue=="","Site the probe · "+issue):return
	var bank:int=w.works._install({"kind":"battery","pos":patch.pos+Vector3.LEFT*14.,"yaw":0,"color":0})
	w.works.step(20.)
	w.net.machines[bank].charge=1.
	var cable:int=w.allocate()
	if not verify(w.net.wire(cable,"power",bank,tap)=="","Back the live station with a charged bank"):return
	w.works.bills[cable]={}
	w.actor.warp(w.net_view.valve_at(tap)+Vector3.BACK*1.6)
	w.pilot.cargo={"ore":2}
	await wait(40)
	if not verify(w.net.life_reading(tap).online and w.net.machines[tap].stock.is_empty(),"Probe powered before its first water packet"):return
	var b=w.book
	for scale in scales:
		_size(scale)
		b.open("life",{"id":tap})
		await _plate("probe-melt","life")
		verify(_shows("Melting ice") and _shows("Shallow ice tapped"),"Seated probe and countdown in Life support · "+suffix)
		var power:Array=b.rows.filter(func(e):return e.id=="power")
		verify(power.size()==1 and power[0].description.contains("0.00 kW generated") and power[0].description.contains("0.35 kW requested") and power[0].description.contains("kWh"),"Show the actual deficit and reserve on this isolated bank")
		b.close()
		b.open("station",{"id":tap})
		await _plate("probe-drive","station")
		verify(_shows("Shallow ice tapped") and _shows("Melting ice"),"Equipment confirms tapping without a cargo order · "+suffix)
		verify(not b.rows.any(func(e):return e.id=="cargo"),"The water-only outlet has no dry-goods exchange")
		await self.tap(KEY_DOWN)
		if not verify(b.current().id=="life","Open live service from Operation"):return
		await self.tap(KEY_ENTER)
		verify(b.page=="life" and b.subject()==tap,"Return to this probe")
		b.close()
		# The stock finder can still inspect an empty buffer directly.
		b.open("transfer",{"id":tap})
		await _plate("probe-cargo","transfer")
		verify(_shows("Shallow ice tapped") and _shows("Melting ice"),"Empty buffer explains the automatic source · "+suffix)
		b.change_tab(1)
		await wait(7)
		verify(b.manifest.projected(b,b.current()).verb=="Output only","Storage rejects spare ore explicitly")
		b.close()
	# Keep the 1800-step walking clock test in the headless run. The
	# image pass advances the same network without redrawing idle frames.
	if images:w.net.step(30.)
	else:await wait(1800)
	verify(w.net.machines[tap].stock.get("water")==1 and w.net.produced.get("water")==1,"A powered station supplies the promised water without cargo")
	verify(w.pilot.cargo=={"ore":2},"Inspection never transfers stock")

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if await fresh():
		w=shell.world
		await probe()
	finish()
