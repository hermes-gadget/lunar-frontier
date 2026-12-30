extends "res://tests/frontier/district_watch.gd"
## Controlled menu cases. Freeze simulated time between real grid dispatches
## so a button cannot change state in the middle of a click or a screenshot.
## This is separate from campaign, progression and real-material coverage.

var panel:=0
var bank:=0
var hose:=0

func show_row(key:String)->bool:
	var b=w.book
	for i in b.rows.size():
		if b.rows[i].id==key:
			b.choose(i)
			b._reveal()
			return true
	return verify(false,"Missing "+key+" on "+b.page+" "+str(b.rows.map(func(e):return e.id)))

func view(label:String)->void:
	var b=w.book
	b.queue_redraw()
	await wait(5)
	await capture(label)
	var r:=Rect2(Vector2.ZERO,b.span).grow(2.)
	var words:PackedStringArray=[]
	for a in b.areas:
		if a.id in ["apply","aux"]:
			verify(r.encloses(a.rect) and b.hit(a.rect.get_center()).get("id")==a.id,label+" visible target "+a.id)
	for t:Dictionary in b.cap_texts:
		words.append(t.s)
		if not r.encloses(Rect2(t.x,t.y-b.strong.get_ascent(t.px),t.w,b.strong.get_height(t.px))):
			verify(false,label+" off-screen: "+t.s)
	print("GLYPHS ",label," "," | ".join(words))
	print("CARD ",label," ",b.page," ",b.current().get("id")," ",b.current().get("verb")," / ",b.current().get("aux"))

func pointer(id:String)->bool:
	var b=w.book
	b.queue_redraw()
	await wait(5)
	for a in b.areas:
		if a.id==id:
			b._pointer_action(b.hit(a.rect.get_center()))
			await wait(3)
			return true
	return verify(false,"Missing hit target "+id)

func watch_cases()->bool:
	var b=w.book
	var d=w.districts
	var m:Dictionary=w.net.machines[home]
	w.unlimited=false
	w.sandbox=false
	w.career.era=3
	w.actor.warp(w.hab.inside(home))
	d._entry(home).refuge=true
	d.refresh()
	m.stock.erase("life_kit")
	w.pilot.cargo.erase("life_kit")
	if not verify(d.console(home) and d.members(home).size()==1 and d.refuge(home),"Occupied local emergency watch"):return false
	b.open("district",{"id":home})
	if not show_row("restart"):return false
	if not verify(b.current().verb=="Relief" and b.current().note=="Rack   ·   0 of 1 sealed" and b.current().aux=="Kit plan" and b.current().details.n==1 and b.current().details.route=="relief","Empty rack shows the exact sealed count and required total before Relief"):return false
	await view("watch-empty")
	await pad(JOY_BUTTON_A)
	verify(b.page=="district" and b.tab==2 and d.refuge(home),"Controller opens Relief without attempting restart")
	if not show_row("relief/"+str(plant)):return false
	await tap(KEY_ENTER)
	b.rebuild()
	verify(d.homes[home].chain==plant and b.current().verb=="Mark site" and b.current().aux=="Isolate","Relief separates wayfinding from the breaker")
	await view("watch-relief")
	await pad(JOY_BUTTON_A)
	verify(not b.visible and w.pilot.pin.get("site")==plant and d.homes[home].chain==plant and d.refuge(home),"Marking the running cell keeps Relief enabled")
	b.open("district",{"id":home})
	if not show_row("restart"):return false
	await pad(JOY_BUTTON_A)
	if not verify(b.tab==2 and b.current().id=="relief/"+str(plant) and b.current().aux=="Isolate","Relief returns to the running cell"):return false
	await pad(JOY_BUTTON_X)
	verify(d.homes[home].chain==0 and d.refuge(home) and w.pilot.pin.get("site")==plant,"Isolating Relief leaves the district in refuge and keeps the marker")
	b.close()
	w.pilot.cargo.life_kit=1
	b.open("district",{"id":home})
	if not show_row("restart"):return false
	if not verify(b.current().verb=="Transfer","Backpack kit offers transfer"):return false
	await view("watch-transfer")
	if not await pointer("apply"):return false
	verify(b.page=="transfer" and b.subject()==home and d.refuge(home),"Transfer targets the affected rack")
	verify(b.tab==1 and b.current().id=="stack/life_kit" and w.pilot.cargo.get("life_kit")==1,"Offer the carried kit on Store without spending it")
	await tap(KEY_ESCAPE)
	verify(b.page=="district" and b.current().id=="restart","Back from Transfer restores the selected watch")
	b.close()
	b.open("transfer",{"id":home})
	verify(b.tab==0,"General cargo still opens Take")
	b.close()
	b.open("life",{"id":home})
	if not show_row("cargo"):return false
	await tap(KEY_ENTER)
	verify(b.page=="transfer" and b.tab==1 and b.current().id=="stack/life_kit","Supply rack opens on the carried kit")
	b.close()
	b.open("district",{"id":home})
	if not show_row("rack"):return false
	await tap(KEY_ENTER)
	verify(b.page=="transfer" and b.tab==1 and b.current().id=="stack/life_kit","Local rack selects kit ahead of unrelated stock")
	if b.tab==1:
		await tap(KEY_ENTER)
		verify(not w.pilot.cargo.has("life_kit") and d.sealed(home)==1 and d.refuge(home),"Confirm exactly one kit and leave restart manual")
	b.close()
	w.pilot.cargo.erase("life_kit")
	m.stock.life_kit=2
	var live:bool=m.powered
	m.powered=false
	b.open("district",{"id":home})
	if not show_row("restart"):return false
	verify(b.current().verb=="Life support","Stock cannot authorize restart with failed service")
	await tap(KEY_ENTER)
	verify(b.page=="life" and b.subject()==home and d.sealed(home)==2 and b.current().verb=="View power input","Diagnose the unpowered home without using kits")
	b.close()
	m.powered=live
	w.actor.warp(centre+Vector3.RIGHT*25.)
	b.open("district",{"id":home})
	if not show_row("restart"):return false
	verify(b.current().verb=="Mark entrance","Off-site restart stays unavailable")
	await tap(KEY_ENTER)
	verify(w.pilot.pin.get('site')==home and d.refuge(home) and d.sealed(home)==2,"Off-site marker retains the rack")
	w.actor.warp(w.hab.inside(home))
	b.open("district",{"id":home})
	if not show_row("restart"):return false
	if not verify(b.current().verb=="Restart · spend 1 kit","Local paid restart displays the exact debit"):return false
	await view("watch-stocked")
	m.stock.erase("life_kit")
	b.accept("apply")
	verify(d.refuge(home) and d.sealed(home)==0,"Stale paid action cannot spend an absent kit")
	m.stock.life_kit=2
	b.rebuild()
	await tap(KEY_ENTER)
	verify(not d.refuge(home) and d.sealed(home)==1,"The displayed paid action withdraws exactly one kit")
	b.rebuild()
	if not show_row("rack"):return false
	await view("watch-operating")
	b.close()
	return true

func setup_service()->bool:
	var n=w.net
	w.career.era=0
	w.career.counts.cabin_entered=1
	w.hab.set_stage(home,4)
	var cabin:Dictionary=n.machines[home]
	# The watch fixture starts with two proven homes. This next set of
	# controlled readings models an opening before either home qualifies.
	w.survival.protected_home=false
	n.machines[second].life.seconds=0.
	cabin.life.seconds=0.
	cabin.life.note="Power water supply · %03d"%station
	for m:Dictionary in n.machines.values():m.kw=0.
	cabin.kw=3.07
	n.machines[station].kw=.35
	var unplug:=0
	for link:Dictionary in n.links.values():
		if link.a==station and link.b==home and link.kind=="pipe":hose=link.id
		if link.kind=="power" and link.b==station:
			unplug=link.id
			bank=link.a
	if not verify(unplug and hose,"Dedicated water outlet and station breaker"):return false
	n.unwire(unplug)
	n.grid.reserve_tests.clear()
	n.machines[bank].charge=.8
	n.clock=44.
	n.grid.evaluate(n,.5,1.)
	w.actor.warp(n.machines[station].pos+Vector3.FORWARD*3.)
	w.actor.comfortable=false
	w.camera.position=w.actor.position+Vector3.UP*1.7
	return verify(cabin.powered and not n.machines[station].powered,"Only the station has lost supply")

func service_cases()->bool:
	var b=w.book
	var n=w.net
	var cabin:Dictionary=n.machines[home]
	var probe:Dictionary=n.machines[station]
	var title:="Power %03d"%station
	b.open("desk")
	if not show_row("proof"):return false
	if not verify(b.current().verb==title and b.current().details.path.hose==hose,"Desk names the unpowered station on the linked hose"):return false
	await view("desk-source")
	if not await pointer("row/proof"):return false
	if not verify(b.page=="life" and b.subject()==station and b.current().id=="power" and b.current().verb=="Wire station %03d"%station,"Inspect the exact station power input"):return false
	await view("station-lead")
	await pad(JOY_BUTTON_A)
	verify(w.work.tool=="link" and w.work.kind=="power" and w.work.start==station,"Link starts at the nearby station terminal")
	w.work.cancel()
	probe.enabled=false
	b.open("life",{"id":station})
	if not show_row("power"):return false
	verify(b.current().verb=="Inspect breaker","Do not run a second cable to an isolated breaker")
	await tap(KEY_ENTER)
	verify(b.page=="station" and b.tab==2 and b.current().id=="toggle" and not probe.enabled,"The local breaker opens for review without switching")
	b.close()
	probe.enabled=true
	b.open("life",{"id":home})
	if not show_row("home"):return false
	await pad(JOY_BUTTON_X)
	verify(not b.visible and w.pilot.pin.get("site")==home,"Map marker remains available on a station fault")
	w.actor.warp(probe.pos+Vector3.FORWARD*80.)
	w.camera.position=w.actor.position+Vector3.UP*1.7
	b.open("life",{"id":home})
	if not show_row("water"):return false
	verify(b.current().verb=="Power station %03d"%station and b.rows.any(func(e):return e.id=="extend" and e.verb=="Run hose" and e.aux=="Craft harness"),"An existing hose puts extension behind the fault")
	await tap(KEY_ENTER)
	if not verify(b.page=="life" and b.subject()==station and b.current().verb=="Mark station %03d"%station,"Distant service points to the station"):return false
	await tap(KEY_ENTER)
	verify(w.work.tool=="" and w.pilot.pin.get('site')==station,"A remote operator cannot connect power by inspection")
	line(bank,station,"power")
	cabin.life.note="Restore grid power to Hearth"
	n.machines[bank].charge=0.
	n.grid.evaluate(n,.5,0.)
	b.open("desk")
	if not show_row("proof"):return false
	if not verify(b.current().verb=="Shift clock" and b.current().details.fix.panel in n.grid.networks[cabin.bus].sources,"Shade offers the local clock on this grid"):return false
	panel=b.current().details.fix.panel
	await view("desk-shadow")
	await tap(KEY_ENTER)
	verify(b.page=="shift" and b.context.get("array")==panel,"Shift clock opens on the affected grid, not a nearer array")
	b.close()
	b.open("life",{"id":home})
	if not show_row("home"):return false
	verify(b.current().verb=="View power input" and b.current().aux=="Mark entrance","Diagnosis first, map marker still available")
	await tap(KEY_ENTER)
	verify(b.current().id=="power" and b.current().verb=="Forecast" and b.current().aux=="Shift clock","Keep the forecast and add the shift shortcut")
	await pad(JOY_BUTTON_X)
	verify(b.page=="shift" and b.context.get("array")==panel,"Pad shortcut targets this circuit")
	b.close()
	n.grid.evaluate(n,.5,.08)
	cabin.life.note="Supply full load from live generation"
	b.open("life",{"id":home})
	if not show_row("home"):return false
	verify("Panel angle loss" in b.current().details.proof and b.current().verb=="View power input","Panel angle loss goes to power rather than a marker")
	await view("angle-loss")
	await tap(KEY_ENTER)
	verify(b.current().id=="power" and b.current().verb=="Forecast" and b.current().aux=="","No shade watch while the panels are generating")
	b.close()
	cabin.life.seconds=60.
	cabin.kw=6.45
	n.machines[near_press].kw=1.15 # Grid load includes an unrelated machine.
	n.machines[bank].charge=1.4
	n.grid.reserve_tests[home]={"loads":[home,station],"duration":60.}
	n.grid.evaluate(n,.5,1.)
	cabin.life.note=n.grid.reserve_tests[home].get("hold","")
	if not verify("6.80 kW needed" in cabin.life.note,"The actual load exceeds one bank: "+cabin.life.note):return false
	b.open("life",{"id":home})
	if not show_row("home"):return false
	if not verify(b.current().verb=="Plan another bank","Output limit suggests capacity, not a forecast"):return false
	await view("bank-home")
	var meter:Dictionary=n.grid.networks[cabin.bus]
	verify(is_equal_approx(meter.request,7.95),"The grid request is larger than the cabin and proof load")
	if not show_row("power"):return false
	verify(b.current().verb=="Plan another bank" and b.current().aux=="Forecast","Power input keeps its secondary forecast")
	await view("bank-power")
	if not await pointer("apply"):return false
	verify(b.page=="plan" and b.context.get("design")=="battery","Open a single reserve-bank plan without placement")
	await tap(KEY_ESCAPE)
	verify(b.page=="life" and b.current().id=="power","Back from plan restores the same power input")
	b.close()
	return true

func proof_clocks()->void:
	# The small objective is still visible with guidance on Orders only.
	# Keep the exact same state as the detailed order, including lost power.
	var life:Dictionary=w.net.machines[home].life
	w.career.refresh(w,true)
	for sample in [
		[37.9,"Testing live generation","Grid test 37/60 s"],
		[59.99,"Testing live generation","Grid test 59/60 s"],
		[60.,"Testing reserve bank","Bank test 0/60 s"],
		[94.7,"Testing reserve bank","Bank test 34/60 s"],
		[60.,"Connect and charge a reserve bank","Bank test paused"],
		[61.,"Testing reserve bank","Bank test 1/60 s"],
		[0.,"Restore grid power to Hearth","Prove your home"],
	]:
		life.seconds=sample[0]
		life.note=sample[1]
		w.career.refresh(w)
		var task:String=w.career.objective(w)
		verify(task==sample[2],"Proof at %s s on visor · %s instead of %s"%[sample[0],task,sample[2]])
		verify(w.career.showing_home_test==(sample[0]>0.),"Only a displayed test suppresses the second clock")
		if task=="Bank test paused":verify(life.note in w.career.advice(w),"Name the fault while the timer is paused")
		print("PROOF CLOCK ",sample[0]," ",task,"  ",w.career.advice(w))

func exercise()->void:
	RenderingServer.render_loop_enabled=false
	frames=OS.get_environment("LF_FRAMES")
	await cold()
	shell.options.set_preset(0)
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	if not await build_house() or not stock_checks():finish();return
	w.set_physics_process(false)
	w.actor.set_physics_process(false)
	rig()
	w.book.capturing=true
	var scale:=float(OS.get_environment("LF_UI_SCALE"))
	if scale>0.:w.book.interface_scale=scale*.01
	if await watch_cases() and setup_service() and await service_cases():proof_clocks()
	finish()
